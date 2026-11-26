import 'dart:convert';

import 'package:flutter/services.dart';

import 'node.dart';

/// A WidgetKit or Live Activity button that invokes a native App Intent.
///
/// [actionId] is dispatched by the generated extension's
/// `BloomNativeWidgetActionHandler.performCustomAction` function. This node
/// contains no Dart callback because WidgetKit runs independently of Flutter.
class BloomNativeWidgetButton extends BloomNativeNode {
  BloomNativeWidgetButton({
    super.key,
    required String title,
    required String actionId,
    String? systemImage,
    Map<String, Object?> payload = const {},
  }) : super(
          type: 'widgetButton',
          props: {
            'title': title,
            'actionId': actionId,
            if (systemImage != null) 'systemImage': systemImage,
            'payload': _widgetActionPayload(payload),
          },
        ) {
    _requireWidgetActionText(title, 'title');
    _requireWidgetActionText(actionId, 'actionId');
    if (systemImage != null) {
      _requireWidgetActionText(systemImage, 'systemImage');
    }
  }

  /// Creates a button that stores a boolean in the configured App Group.
  factory BloomNativeWidgetButton.setBoolean({
    String? key,
    required String title,
    required String sharedKey,
    String? systemImage,
    required bool value,
  }) =>
      BloomNativeWidgetButton(
        key: key,
        title: title,
        systemImage: systemImage,
        actionId: BloomNativeWidgetActions.setBooleanAction,
        payload: {'key': _widgetSharedKey(sharedKey), 'value': value},
      );
}

/// A persistent shared boolean toggle in a WidgetKit or Live Activity view.
///
/// The intent writes [sharedKey] in the extension's App Group and updates
/// matching active Bloom Live Activities. [value] is the snapshot fallback.
class BloomNativeWidgetToggle extends BloomNativeNode {
  BloomNativeWidgetToggle({
    super.key,
    required String title,
    required String sharedKey,
    required bool value,
    String? systemImage,
  }) : super(
          type: 'widgetToggle',
          props: {
            'title': title,
            'sharedKey': _widgetSharedKey(sharedKey),
            'value': value,
            if (systemImage != null) 'systemImage': systemImage,
          },
        ) {
    _requireWidgetActionText(title, 'title');
    if (systemImage != null) {
      _requireWidgetActionText(systemImage, 'systemImage');
    }
  }
}

/// Shared App Group state helpers for native widget and activity actions.
abstract final class BloomNativeWidgetActions {
  static const _channel = MethodChannel('dev.bloom.native_ui/system');

  /// The built-in action ID used by [BloomNativeWidgetButton.setBoolean].
  static const setBooleanAction = 'bloom.widget.setBoolean';

  /// Reads a shared boolean from the configured App Group.
  static Future<bool> readBoolean({
    required String appGroupIdentifier,
    required String key,
  }) async {
    _requireWidgetAppGroup(appGroupIdentifier);
    _widgetSharedKey(key);
    return await _channel.invokeMethod<bool>('widget.state.readBoolean', {
          'appGroupIdentifier': appGroupIdentifier,
          'key': key,
        }) ??
        false;
  }

  /// Writes a shared boolean and reloads widget timelines and iOS 18 controls.
  static Future<void> updateBoolean({
    required String appGroupIdentifier,
    required String key,
    required bool value,
  }) async {
    _requireWidgetAppGroup(appGroupIdentifier);
    _widgetSharedKey(key);
    await _channel.invokeMethod<void>('widget.state.updateBoolean', {
      'appGroupIdentifier': appGroupIdentifier,
      'key': key,
      'value': value,
    });
  }
}

Map<String, Object?> _widgetActionPayload(Map<String, Object?> payload) {
  if (payload.length > 32) {
    throw ArgumentError.value(
        payload.length, 'payload', 'Maximum is 32 fields.');
  }
  for (final entry in payload.entries) {
    _requireWidgetActionText(entry.key, 'payload key');
    final value = entry.value;
    if (value is String) {
      if (value.length > 1024) {
        throw ArgumentError.value(
            value.length, 'payload', 'Strings are limited to 1024 characters.');
      }
    } else if (value is double) {
      if (!value.isFinite) {
        throw ArgumentError.value(value, 'payload', 'Numbers must be finite.');
      }
    } else if (value is! bool && value is! int) {
      throw ArgumentError.value(
        value,
        'payload',
        'Only strings, booleans, and finite numbers are supported.',
      );
    }
  }
  if (utf8.encode(jsonEncode(payload)).length > 8192) {
    throw ArgumentError.value(
        payload, 'payload', 'Maximum encoded size is 8192 bytes.');
  }
  return Map.unmodifiable(payload);
}

String _widgetSharedKey(String value) {
  _requireWidgetActionText(value, 'sharedKey');
  if (value.length > 256) {
    throw ArgumentError.value(
        value, 'sharedKey', 'Maximum length is 256 characters.');
  }
  return value;
}

void _requireWidgetAppGroup(String value) {
  if (!value.startsWith('group.') || value.length <= 'group.'.length) {
    throw ArgumentError.value(
      value,
      'appGroupIdentifier',
      'Must be a configured App Groups identifier beginning with group.',
    );
  }
}

void _requireWidgetActionText(String value, String name) {
  if (value.trim().isEmpty) {
    throw ArgumentError.value(value, name, 'Must not be empty.');
  }
  if (value.length > 256) {
    throw ArgumentError.value(value, name, 'Maximum length is 256 characters.');
  }
}
