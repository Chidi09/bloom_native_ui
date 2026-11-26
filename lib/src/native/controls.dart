import 'package:flutter/foundation.dart';

import 'node.dart';

Map<String, ValueChanged<Object?>> _change<T>(ValueChanged<T>? callback) => {
      if (callback != null)
        'change': (value) {
          if (value is T) callback(value);
        },
    };

/// SwiftUI `ButtonBorderShape` (iOS 17+); ignored on older systems.
enum BloomNativeButtonShape { automatic, capsule, roundedRectangle, circle }

/// SwiftUI `ButtonSizing` (iOS 26+): `fitted` hugs the label, `flexible`
/// fills the available width. Ignored before iOS 26.
enum BloomNativeButtonSizing { automatic, fitted, flexible }

class BloomNativeButton extends BloomNativeNode {
  BloomNativeButton({
    super.key,
    required String label,
    String? icon,
    VoidCallback? onPressed,
    BloomNativeNode? child,
    BloomNativeButtonStyle style = BloomNativeButtonStyle.glass,
    BloomNativeButtonRole role = BloomNativeButtonRole.normal,
    BloomNativeControlSize size = BloomNativeControlSize.regular,
    BloomNativeButtonShape shape = BloomNativeButtonShape.automatic,
    BloomNativeButtonSizing sizing = BloomNativeButtonSizing.automatic,
  }) : super(type: 'button', props: {
          'label': label,
          'icon': icon,
          'enabled': onPressed != null,
          'style': style.name,
          'role': role.name,
          'size': size.name,
          'shape': shape.name,
          'sizing': sizing.name,
        }, slots: {
          if (child != null) 'label': child
        }, events: {
          if (onPressed != null) 'press': (_) => onPressed()
        });
}

class BloomNativeToggle extends BloomNativeNode {
  BloomNativeToggle({
    super.key,
    required String label,
    required bool value,
    BloomNativeToggleStyle style = BloomNativeToggleStyle.automatic,
    ValueChanged<bool>? onChanged,
  }) : super(
            type: 'toggle',
            props: {
              'label': label,
              'value': value,
              'style': style.wireValue,
              'enabled': onChanged != null
            },
            events: _change(onChanged));
}

enum BloomNativeToggleStyle { automatic, switchControl, button }

extension on BloomNativeToggleStyle {
  String get wireValue =>
      this == BloomNativeToggleStyle.switchControl ? 'switch' : name;
}

@immutable
class BloomNativeSliderRange {
  const BloomNativeSliderRange({required this.min, required this.max});
  final double min;
  final double max;
}

@immutable
class BloomNativeSliderTick {
  const BloomNativeSliderTick({required this.value, required this.label});
  final double value;
  final String label;
}

class BloomNativeSlider extends BloomNativeNode {
  BloomNativeSlider({
    super.key,
    String label = '',
    required double value,
    double min = 0,
    double max = 1,
    double? step,
    double? neutralValue,
    BloomNativeSliderRange? enabledBounds,
    List<BloomNativeSliderTick> ticks = const [],
    bool showsThumb = true,
    ValueChanged<double>? onChanged,
    ValueChanged<bool>? onEditingChanged,
  }) : super(type: 'slider', props: {
          'label': label,
          'value': value,
          'min': min,
          'max': max,
          'step': step,
          'neutralValue': neutralValue,
          'enabledMin': enabledBounds?.min,
          'enabledMax': enabledBounds?.max,
          'ticks': [
            for (final tick in ticks) {'value': tick.value, 'label': tick.label}
          ],
          'showsThumb': showsThumb,
          'enabled': onChanged != null,
        }, events: {
          if (onChanged != null)
            'change': (v) {
              if (v is num) onChanged(v.toDouble());
            },
          if (onEditingChanged != null)
            'editing': (v) {
              if (v is bool) onEditingChanged(v);
            },
        }) {
    if (!min.isFinite ||
        !max.isFinite ||
        min >= max ||
        !value.isFinite ||
        (step != null && (!step.isFinite || step <= 0)) ||
        (neutralValue != null &&
            (!neutralValue.isFinite ||
                neutralValue < min ||
                neutralValue > max)) ||
        (enabledBounds != null &&
            (!enabledBounds.min.isFinite ||
                !enabledBounds.max.isFinite ||
                enabledBounds.min > enabledBounds.max ||
                enabledBounds.min < min ||
                enabledBounds.max > max)) ||
        ticks.any((tick) =>
            !tick.value.isFinite ||
            tick.value < min ||
            tick.value > max ||
            tick.label.isEmpty) ||
        ticks.map((tick) => tick.value).toSet().length != ticks.length) {
      throw ArgumentError(
          'Slider requires finite min < max, value, and positive step.');
    }
    if (step != null &&
        ticks.any((tick) {
          final distance = (tick.value - min) / step;
          return (distance - distance.round()).abs() > 0.000001;
        })) {
      throw ArgumentError('Slider ticks must align with the configured step.');
    }
  }
}

class BloomNativeStepper extends BloomNativeNode {
  BloomNativeStepper({
    super.key,
    required String label,
    required double value,
    double min = 0,
    double max = 100,
    double step = 1,
    ValueChanged<double>? onChanged,
  }) : super(type: 'stepper', props: {
          'label': label,
          'value': value,
          'min': min,
          'max': max,
          'step': step,
          'enabled': onChanged != null,
        }, events: {
          if (onChanged != null)
            'change': (v) {
              if (v is num) onChanged(v.toDouble());
            }
        }) {
    if (!min.isFinite ||
        !max.isFinite ||
        min >= max ||
        !value.isFinite ||
        !step.isFinite ||
        step <= 0) {
      throw ArgumentError('Invalid stepper range or step.');
    }
  }
}

enum BloomNativeKeyboard { text, email, url, number, decimal, phone }

enum BloomNativeTextCapitalization { none, words, sentences, characters }

enum BloomNativeTextInputContentType {
  username,
  password,
  newPassword,
  oneTimeCode,
  emailAddress,
  url,
  name,
  givenName,
  familyName,
  telephoneNumber,
}

enum BloomNativeSubmitLabel {
  done,
  go,
  send,
  join,
  route,
  search,
  returnKey,
  next,
  continueKey,
}

enum BloomNativeTextFieldAxis { horizontal, vertical }

/// Controls Apple Intelligence Writing Tools availability on native text inputs.
enum BloomNativeWritingToolsBehavior { automatic, complete, limited, disabled }

class BloomNativeTextField extends BloomNativeNode {
  BloomNativeTextField({
    super.key,
    required String placeholder,
    required String value,
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onSubmitted,
    bool secure = false,
    bool autocorrect = true,
    bool focused = false,
    BloomNativeKeyboard keyboard = BloomNativeKeyboard.text,
    BloomNativeTextCapitalization capitalization =
        BloomNativeTextCapitalization.sentences,
    BloomNativeTextInputContentType? contentType,
    BloomNativeSubmitLabel submitLabel = BloomNativeSubmitLabel.done,
    BloomNativeTextFieldAxis axis = BloomNativeTextFieldAxis.horizontal,
    BloomNativeWritingToolsBehavior writingToolsBehavior =
        BloomNativeWritingToolsBehavior.automatic,
    ValueChanged<bool>? onFocusChanged,
  }) : super(type: 'textField', props: {
          'placeholder': placeholder,
          'value': value,
          'secure': secure,
          'autocorrect': autocorrect,
          'focused': focused,
          'keyboard': keyboard.name,
          'capitalization': capitalization.name,
          'contentType': contentType?.name,
          'submitLabel': submitLabel == BloomNativeSubmitLabel.returnKey
              ? 'return'
              : submitLabel == BloomNativeSubmitLabel.continueKey
                  ? 'continue'
                  : submitLabel.name,
          'axis': axis.name,
          'writingToolsBehavior': writingToolsBehavior.name,
          'enabled': onChanged != null ||
              onSubmitted != null ||
              onFocusChanged != null,
        }, events: {
          ..._change(onChanged),
          if (onSubmitted != null)
            'submit': (v) {
              if (v is String) onSubmitted(v);
            },
          if (onFocusChanged != null)
            'focus': (v) {
              if (v is bool) onFocusChanged(v);
            },
        });
}

/// A native text editor. Without [onChanged], a focus-observing editor is
/// read-only so edits cannot be made without being reported to Dart. Set
/// [readOnly] to keep it read-only when [onChanged] is provided.
class BloomNativeTextEditor extends BloomNativeNode {
  BloomNativeTextEditor({
    super.key,
    required String value,
    bool focused = false,
    bool readOnly = false,
    bool selectable = true,
    bool autocorrect = true,
    BloomNativeKeyboard keyboard = BloomNativeKeyboard.text,
    BloomNativeTextCapitalization capitalization =
        BloomNativeTextCapitalization.sentences,
    BloomNativeTextInputContentType? contentType,
    BloomNativeWritingToolsBehavior writingToolsBehavior =
        BloomNativeWritingToolsBehavior.automatic,
    ValueChanged<String>? onChanged,
    ValueChanged<bool>? onFocusChanged,
  }) : super(type: 'textEditor', props: {
          'value': value,
          'focused': focused,
          'readOnly': readOnly || (onChanged == null && onFocusChanged != null),
          'selectable': selectable,
          'autocorrect': autocorrect,
          'keyboard': keyboard.name,
          'capitalization': capitalization.name,
          'contentType': contentType?.name,
          'writingToolsBehavior': writingToolsBehavior.name,
          'enabled': onChanged != null || readOnly || onFocusChanged != null,
        }, events: {
          ..._change(onChanged),
          if (onFocusChanged != null)
            'focus': (v) {
              if (v is bool) onFocusChanged(v);
            },
        });
}

enum BloomNativePickerStyle { menu, segmented, wheel }

class BloomNativePicker extends BloomNativeNode {
  BloomNativePicker({
    super.key,
    required String label,
    required List<String> options,
    required int selectedIndex,
    ValueChanged<int>? onSelected,
    BloomNativePickerStyle style = BloomNativePickerStyle.menu,
  }) : super(type: 'picker', props: {
          'label': label,
          'options': options,
          'value': selectedIndex,
          'style': style.name,
          'enabled': onSelected != null,
        }, events: {
          if (onSelected != null)
            'select': (v) {
              if (v is int) onSelected(v);
            }
        }) {
    if (options.isEmpty ||
        selectedIndex < 0 ||
        selectedIndex >= options.length) {
      throw ArgumentError('Picker requires options and a valid selectedIndex.');
    }
  }
}

enum BloomNativeDatePickerStyle { compact, graphical, wheel }

class BloomNativeDatePicker extends BloomNativeNode {
  BloomNativeDatePicker({
    super.key,
    required String label,
    required DateTime value,
    ValueChanged<DateTime>? onChanged,
    DateTime? min,
    DateTime? max,
    bool includeTime = false,
    BloomNativeDatePickerStyle style = BloomNativeDatePickerStyle.compact,
  }) : super(type: 'datePicker', props: {
          'label': label,
          'value': value.millisecondsSinceEpoch,
          'min': min?.millisecondsSinceEpoch,
          'max': max?.millisecondsSinceEpoch,
          'includeTime': includeTime,
          'style': style.name,
          'enabled': onChanged != null,
        }, events: {
          if (onChanged != null)
            'change': (v) {
              if (v is num) {
                onChanged(DateTime.fromMillisecondsSinceEpoch(v.toInt(),
                    isUtc: value.isUtc));
              }
            }
        }) {
    if (min != null && max != null && min.isAfter(max)) {
      throw ArgumentError('Date picker min must precede max.');
    }
  }
}

class BloomNativeProgress extends BloomNativeNode {
  /// A null [value] uses the system's indeterminate activity indicator.
  BloomNativeProgress({super.key, String? label, double? value})
      : super(type: 'progress', props: {'label': label, 'value': value}) {
    if (value != null && (!value.isFinite || value < 0 || value > 1)) {
      throw ArgumentError.value(value, 'value', 'Must be between 0 and 1');
    }
  }
}

class BloomNativeMenu extends BloomNativeNode {
  /// Children may be buttons, nested menus, dividers, sections or pickers.
  BloomNativeMenu({
    super.key,
    required String label,
    String? icon,
    required super.children,
  }) : super(type: 'menu', props: {'label': label, 'icon': icon});
}
