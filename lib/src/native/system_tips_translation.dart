import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'components.dart';
import 'node.dart';

/// TipKit's app-wide display frequency.
enum BloomNativeTipDisplayFrequency { immediate, hourly, daily, weekly }

/// Explicit setup for the host app's shared TipKit datastore.
///
/// Call once during startup, before presenting [BloomNativeTipView]. This
/// configures TipKit's default persistent datastore and display frequency. If
/// the app needs an App Group or custom datastore URL, configure TipKit from
/// native host code instead.
abstract final class BloomNativeTips {
  static const MethodChannel _channel =
      MethodChannel('dev.bloom.native_ui/application');

  static Future<void> configure({
    BloomNativeTipDisplayFrequency frequency =
        BloomNativeTipDisplayFrequency.daily,
  }) =>
      _channel.invokeMethod<void>('tips.configure', {
        'frequency': frequency.name,
      });
}

/// One action shown by a native TipKit tip.
@immutable
class BloomNativeTipAction {
  const BloomNativeTipAction({required this.id, required this.title});

  final String id;
  final String title;
}

/// Displays a real TipKit `TipView` inside the shared SwiftUI tree.
///
/// Configure TipKit once with [BloomNativeTips.configure] before presenting
/// this node. Bloom never resets TipKit's shared datastore implicitly.
class BloomNativeTipView extends BloomNativeNode {
  BloomNativeTipView({
    super.key,
    required String id,
    required String title,
    String? message,
    String? systemImage,
    List<BloomNativeTipAction> actions = const [],
    ValueChanged<String>? onAction,
    ValueChanged<BloomNativeAvailabilityIssue>? onUnavailable,
  }) : super(
          type: 'tipView',
          props: {
            'tipId': id,
            'title': title,
            'message': message,
            'systemImage': systemImage,
            'actions': [
              for (final action in actions)
                {'id': action.id, 'title': action.title},
            ],
            'hasUnavailableHandler': onUnavailable != null,
          },
          events: {
            if (onAction != null)
              'action': (value) {
                if (value is String) onAction(value);
              },
            ..._tipAvailabilityEvents(onUnavailable),
          },
        ) {
    _validateTip(id, title, systemImage, actions);
  }
}

/// The native edge used to position [BloomNativePopoverTip].
enum BloomNativeTipArrowEdge { top, bottom, leading, trailing }

/// Attaches a native TipKit popover to [child].
///
/// TipKit controls eligibility and dismissal using its persisted app-level
/// policy. Native tip actions are returned by id through [onAction].
class BloomNativePopoverTip extends BloomNativeNode {
  BloomNativePopoverTip({
    super.key,
    required BloomNativeNode child,
    required String id,
    required String title,
    String? message,
    String? systemImage,
    List<BloomNativeTipAction> actions = const [],
    BloomNativeTipArrowEdge arrowEdge = BloomNativeTipArrowEdge.top,
    ValueChanged<String>? onAction,
    ValueChanged<BloomNativeAvailabilityIssue>? onUnavailable,
  }) : super(
          type: 'popoverTip',
          props: {
            'tipId': id,
            'title': title,
            'message': message,
            'systemImage': systemImage,
            'actions': [
              for (final action in actions)
                {'id': action.id, 'title': action.title},
            ],
            'arrowEdge': arrowEdge.name,
            'hasUnavailableHandler': onUnavailable != null,
          },
          slots: {'content': child},
          events: {
            if (onAction != null)
              'action': (value) {
                if (value is String) onAction(value);
              },
            ..._tipAvailabilityEvents(onUnavailable),
          },
        ) {
    _validateTip(id, title, systemImage, actions);
  }
}

/// Presents Apple's native translation popover for [text] from [child].
///
/// `onPresentedChanged` must update [isPresented] when the person dismisses the
/// system presentation. `onReplacement` receives Apple's translated text when
/// the person chooses to replace the source text. Omit the callback for a
/// translation-only presentation without a Replace action.
class BloomNativeTranslationPresentation extends BloomNativeNode {
  BloomNativeTranslationPresentation({
    super.key,
    required BloomNativeNode child,
    required this.text,
    required this.isPresented,
    required ValueChanged<bool> onPresentedChanged,
    ValueChanged<String>? onReplacement,
    BloomNativeAvailabilityIssueCallback? onUnavailable,
  }) : super(
          type: 'translationPresentation',
          props: {
            'text': text,
            'isPresented': isPresented,
            'hasReplacementHandler': onReplacement != null,
            'hasUnavailableHandler': onUnavailable != null,
          },
          slots: {'content': child},
          events: {
            'presentationChanged': (value) {
              if (value is bool) onPresentedChanged(value);
            },
            if (onReplacement != null)
              'replacement': (value) {
                if (value is String) onReplacement(value);
              },
            ..._tipAvailabilityEvents(onUnavailable),
          },
        ) {
    if (text.isEmpty) {
      throw ArgumentError.value(text, 'text', 'Must not be empty.');
    }
  }

  final String text;
  final bool isPresented;
}

typedef BloomNativeAvailabilityIssueCallback
    = ValueChanged<BloomNativeAvailabilityIssue>;

Map<String, ValueChanged<Object?>> _tipAvailabilityEvents(
  BloomNativeAvailabilityIssueCallback? callback,
) =>
    {
      if (callback != null)
        'unavailable': (value) {
          final issue = BloomNativeAvailabilityIssue.tryParse(value);
          if (issue != null) callback(issue);
        },
    };

void _validateTip(
  String id,
  String title,
  String? systemImage,
  List<BloomNativeTipAction> actions,
) {
  if (id.trim().isEmpty) {
    throw ArgumentError.value(id, 'id', 'Must not be empty.');
  }
  if (title.trim().isEmpty) {
    throw ArgumentError.value(title, 'title', 'Must not be empty.');
  }
  if (systemImage != null && systemImage.trim().isEmpty) {
    throw ArgumentError.value(systemImage, 'systemImage', 'Must not be empty.');
  }
  final ids = <String>{};
  for (final action in actions) {
    if (action.id.trim().isEmpty || action.title.trim().isEmpty) {
      throw ArgumentError('Tip actions require non-empty ids and titles.');
    }
    if (!ids.add(action.id)) {
      throw ArgumentError('Tip action ids must be unique.');
    }
  }
}
