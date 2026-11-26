import 'package:flutter/services.dart';

import 'node.dart';

/// Text and icon contrast for the application's native status bar.
enum BloomNativeStatusBarStyle { lightContent, darkContent }

/// A Home Screen quick action. `type` must be unique in the app.
class BloomNativeQuickAction {
  const BloomNativeQuickAction({
    required this.type,
    required this.title,
    this.subtitle,
    this.systemImageName,
    this.userInfo = const {},
  });

  final String type;
  final String title;
  final String? subtitle;
  final String? systemImageName;

  /// Scalar property-list values only: strings, booleans, or numbers.
  final Map<String, Object> userInfo;

  Map<String, Object?> toMap() => {
        'type': type,
        'title': title,
        if (subtitle != null) 'subtitle': subtitle,
        if (systemImageName != null) 'systemImageName': systemImageName,
        'userInfo': userInfo,
      };
}

/// A quick action selected from the Home Screen or iPad app switcher.
class BloomNativeShortcutEvent {
  const BloomNativeShortcutEvent({
    required this.type,
    required this.title,
    required this.source,
    required this.userInfo,
    this.subtitle,
  });

  final String type;
  final String title;
  final String? subtitle;
  final String source;
  final Map<Object?, Object?> userInfo;

  factory BloomNativeShortcutEvent.fromMap(Map<Object?, Object?> map) =>
      BloomNativeShortcutEvent(
        type: map['type'] as String? ?? '',
        title: map['title'] as String? ?? '',
        subtitle: map['subtitle'] as String?,
        source: map['source'] as String? ?? 'application',
        userInfo: map['userInfo'] is Map
            ? map['userInfo'] as Map<Object?, Object?>
            : const {},
      );
}

/// An asynchronous host application lifecycle failure.
class BloomNativeApplicationErrorEvent {
  const BloomNativeApplicationErrorEvent({
    required this.operation,
    required this.code,
    required this.message,
  });

  final String operation;
  final String code;
  final String message;
}

/// Host application quick actions and iPad scene-session lifecycle.
///
/// Call [setQuickActions] or [clearQuickActions] from app code. Listen to
/// [shortcuts] for launch-time and subsequent invocations. iPad multi-window
/// calls require a host scene manifest with `UIApplicationSupportsMultipleScenes`
/// enabled and a scene delegate that configures Flutter for each new session.
///
/// For multi-window, add a `UIApplicationSceneManifest` to the host Info.plist
/// with `UIApplicationSupportsMultipleScenes = true`, and register a
/// `UIWindowSceneSessionRoleApplication` configuration named (by default)
/// `Bloom Scene`. The host's scene delegate must create a `FlutterViewController`
/// backed by its Flutter engine and forward scene callbacks through Flutter's
/// `FlutterSceneLifeCycleDelegate` (the standard `FlutterSceneDelegate` does
/// this). In the host `application(_:configurationForConnecting:options:)`,
/// use the `dev.bloom.native_ui.configuration` value in the connecting
/// `NSUserActivity.userInfo` when choosing among multiple configurations. The
/// `dev.bloom.native_ui.identifier` and `dev.bloom.native_ui.state` values
/// identify the requested Dart scene and its initial state. Those keys are
/// available on `scene(_:willConnectTo:options:)`; do not pick a window by
/// array position.
abstract final class BloomNativeApplication {
  static const MethodChannel _channel =
      MethodChannel('dev.bloom.native_ui/application');
  static const EventChannel _events =
      EventChannel('dev.bloom.native_ui/application/events');
  static final Stream<Object?> _eventStream = _events.receiveBroadcastStream();

  /// Configures the real iOS status bar through Flutter's platform service.
  /// This is app-wide; use the native status-bar wrapper for view visibility.
  static void setStatusBarStyle(BloomNativeStatusBarStyle style) {
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarBrightness: style == BloomNativeStatusBarStyle.lightContent
          ? Brightness.dark
          : Brightness.light,
      statusBarIconBrightness: style == BloomNativeStatusBarStyle.lightContent
          ? Brightness.light
          : Brightness.dark,
    ));
  }

  /// Shortcuts selected at launch or while the app is running.
  static Stream<BloomNativeShortcutEvent> get shortcuts =>
      _eventStream.where((event) {
        return event is Map && event['event'] == 'shortcut';
      }).map((event) {
        if (event is! Map) {
          throw const FormatException('Malformed native shortcut event.');
        }
        return BloomNativeShortcutEvent.fromMap(event.cast<Object?, Object?>());
      });

  /// Errors that occur after UIKit accepted an activation request.
  static Stream<BloomNativeApplicationErrorEvent> get sceneErrors =>
      _eventStream.where((event) {
        return event is Map && event['event'] == 'sceneError';
      }).map((event) {
        if (event is! Map) {
          throw const FormatException('Malformed native scene error event.');
        }
        return BloomNativeApplicationErrorEvent(
          operation: event['operation'] as String? ?? 'scene',
          code: event['code'] as String? ?? 'scene_error',
          message: event['message'] as String? ?? 'Scene request failed.',
        );
      });

  /// Replaces all dynamic Home Screen quick actions.
  static Future<void> setQuickActions(List<BloomNativeQuickAction> actions) {
    if (actions.length > 4) {
      throw ArgumentError('iOS supports at most four dynamic quick actions.');
    }
    final types = <String>{};
    for (final action in actions) {
      if (action.type.trim().isEmpty || action.title.trim().isEmpty) {
        throw ArgumentError('Quick action type and title must not be empty.');
      }
      if (!types.add(action.type)) {
        throw ArgumentError('Quick action types must be unique.');
      }
      if (action.systemImageName != null && action.systemImageName!.isEmpty) {
        throw ArgumentError(
            'A quick action system image name must not be empty.');
      }
      for (final value in action.userInfo.values) {
        if (value is! String && value is! bool && value is! num) {
          throw ArgumentError(
            'Quick action userInfo values must be strings, booleans, or numbers.',
          );
        }
        if (value is double && !value.isFinite) {
          throw ArgumentError('Quick action numbers must be finite.');
        }
      }
    }
    return _channel.invokeMethod<void>(
      'shortcut.set',
      actions.map((action) => action.toMap()).toList(growable: false),
    );
  }

  /// Removes every dynamic Home Screen quick action.
  static Future<void> clearQuickActions() =>
      _channel.invokeMethod<void>('shortcut.clear');

  /// Requests activation of an iPad scene identified by a stable app ID.
  ///
  /// If that ID already exists, UIKit activates its session. Otherwise UIKit
  /// creates a scene and passes the ID and [state] in the connecting user
  /// activity. The host scene delegate must consume that activity and create
  /// its Flutter view controller. iPhone and hosts without multi-scene support
  /// return a `native_unsupported` platform error.
  static Future<void> activateScene({
    required String identifier,
    String configurationName = 'Bloom Scene',
    Map<String, Object?> state = const {},
  }) {
    _validateIdentifier(identifier);
    if (configurationName.trim().isEmpty) {
      throw ArgumentError.value(configurationName, 'configurationName');
    }
    return _channel.invokeMethod<void>('scene.activate', {
      'identifier': identifier,
      'configurationName': configurationName,
      'state': _validateState(state),
    });
  }

  /// Requests destruction of the scene previously registered under [identifier].
  /// The identifier is the app-provided stable ID, not a window index.
  static Future<void> destroyScene({required String identifier}) {
    _validateIdentifier(identifier);
    return _channel.invokeMethod<void>(
      'scene.destroy',
      {'identifier': identifier},
    );
  }

  static void _validateIdentifier(String identifier) {
    if (identifier.trim().isEmpty) {
      throw ArgumentError.value(identifier, 'identifier', 'Must not be empty.');
    }
  }

  static Map<String, Object?> _validateState(Map<String, Object?> state) {
    for (final entry in state.entries) {
      if (entry.key.isEmpty) {
        throw ArgumentError('Scene state keys must not be empty.');
      }
      _validateCodecValue(entry.value);
    }
    return Map.unmodifiable(state);
  }

  static void _validateCodecValue(Object? value) {
    if (value == null || value is String || value is bool || value is int) {
      return;
    }
    if (value is double) {
      if (!value.isFinite) {
        throw ArgumentError('Scene state numbers must be finite.');
      }
      return;
    }
    if (value is List) {
      for (final item in value) {
        _validateCodecValue(item);
      }
      return;
    }
    if (value is Map<String, Object?>) {
      for (final entry in value.entries) {
        if (entry.key.isEmpty) {
          throw ArgumentError('Scene state keys must not be empty.');
        }
        _validateCodecValue(entry.value);
      }
      return;
    }
    throw ArgumentError('Scene state must contain codec-safe values.');
  }
}

/// Native Apple Activity rings, populated from values supplied by the app.
///
/// This creates an `HKActivitySummary` in memory for `HKActivityRingView`; it
/// does not query HealthKit, request authorization, or access personal health
/// data. Energy values use kilocalories, exercise values use minutes, and stand
/// values use hours.
class BloomNativeActivityRings extends BloomNativeNode {
  BloomNativeActivityRings({
    required double move,
    required double moveGoal,
    required double exercise,
    required double exerciseGoal,
    required double stand,
    required double standGoal,
    double size = 160,
    bool animated = true,
    String? accessibilityLabel,
    super.key,
  }) : super(
          type: 'activityRings',
          props: {
            'move': _quantity(move, 'move'),
            'moveGoal': _goal(moveGoal, 'moveGoal'),
            'exercise': _quantity(exercise, 'exercise'),
            'exerciseGoal': _goal(exerciseGoal, 'exerciseGoal'),
            'stand': _quantity(stand, 'stand'),
            'standGoal': _goal(standGoal, 'standGoal'),
            'size': _goal(size, 'size'),
            'animated': animated,
            if (accessibilityLabel != null)
              'accessibilityLabel': accessibilityLabel,
          },
        );

  static double _quantity(double value, String name) {
    if (!value.isFinite || value < 0) {
      throw ArgumentError.value(value, name, 'Must be finite and nonnegative.');
    }
    return value;
  }

  static double _goal(double value, String name) {
    if (!value.isFinite || value <= 0) {
      throw ArgumentError.value(value, name, 'Must be finite and positive.');
    }
    return value;
  }
}
