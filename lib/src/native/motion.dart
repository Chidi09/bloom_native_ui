import 'package:flutter/foundation.dart';

import 'node.dart';

/// A native animation curve: SwiftUI `Animation` on iOS, Compose animation
/// specs on Android. Attach it to a motion modifier such as [BloomNativeMotion.scale];
/// the platform animates each change of that modifier's value natively, without
/// per-frame Dart rebuilds.
///
/// Endless animations ([repeatForever]) are decorative: they are disabled
/// when the person has Reduce Motion on.
@immutable
class BloomNativeAnimation {
  const BloomNativeAnimation._(
    this._kind, {
    this.duration = 0.35,
    this.response = 0.5,
    this.dampingFraction = 0.825,
    this.delay = 0,
    this.speed = 1,
    this.repeatCount,
    this.autoreverses = true,
  });

  const BloomNativeAnimation.linear({double duration = 0.35})
      : this._('linear', duration: duration);
  const BloomNativeAnimation.easeIn({double duration = 0.35})
      : this._('easeIn', duration: duration);
  const BloomNativeAnimation.easeOut({double duration = 0.35})
      : this._('easeOut', duration: duration);
  const BloomNativeAnimation.easeInOut({double duration = 0.35})
      : this._('easeInOut', duration: duration);
  const BloomNativeAnimation.spring(
      {double response = 0.5, double dampingFraction = 0.825})
      : this._('spring', response: response, dampingFraction: dampingFraction);
  const BloomNativeAnimation.bouncy({double response = 0.5})
      : this._('bouncy', response: response);
  const BloomNativeAnimation.smooth({double response = 0.5})
      : this._('smooth', response: response);

  final String _kind;

  /// Seconds, for the timing curves (linear and ease).
  final double duration;

  /// Seconds to settle, for spring-based curves.
  final double response;
  final double dampingFraction;
  final double delay;
  final double speed;

  /// `null` plays once, `-1` repeats forever, otherwise the number of plays.
  final int? repeatCount;
  final bool autoreverses;

  BloomNativeAnimation _copy({
    double? delay,
    double? speed,
    int? repeatCount,
    bool? autoreverses,
  }) =>
      BloomNativeAnimation._(
        _kind,
        duration: duration,
        response: response,
        dampingFraction: dampingFraction,
        delay: delay ?? this.delay,
        speed: speed ?? this.speed,
        repeatCount: repeatCount ?? this.repeatCount,
        autoreverses: autoreverses ?? this.autoreverses,
      );

  BloomNativeAnimation delayed(double seconds) => _copy(delay: seconds);
  BloomNativeAnimation speedMultiplier(double value) => _copy(speed: value);

  /// Loops while the value stays at its new target. Change the value once
  /// (for example on appear) to start an endless drift or pulse.
  BloomNativeAnimation repeatForever({bool autoreverses = true}) =>
      _copy(repeatCount: -1, autoreverses: autoreverses);

  BloomNativeAnimation repeated(int count, {bool autoreverses = true}) {
    if (count < 1) throw ArgumentError.value(count, 'count', 'Must be >= 1');
    return _copy(repeatCount: count, autoreverses: autoreverses);
  }

  Map<String, Object?> toMap() {
    for (final (name, value) in [
      ('duration', duration),
      ('response', response),
      ('dampingFraction', dampingFraction),
      ('delay', delay),
      ('speed', speed),
    ]) {
      if (!value.isFinite || value < 0) {
        throw ArgumentError.value(value, name, 'Must be finite and >= 0');
      }
    }
    return {
      'kind': _kind,
      'duration': duration,
      'response': response,
      'dampingFraction': dampingFraction,
      'delay': delay,
      'speed': speed,
      'repeatCount': repeatCount,
      'autoreverses': autoreverses,
    };
  }
}

double _finite(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'Must be finite');
  }
  return value;
}

/// Native transforms. Each takes an optional [BloomNativeAnimation] that
/// animates changes to that transform's own value.
extension BloomNativeMotion on BloomNativeNode {
  /// Moves the rendered content without affecting layout.
  BloomNativeNode offset({
    double x = 0,
    double y = 0,
    BloomNativeAnimation? animation,
    String? key,
  }) =>
      BloomNativeNode(type: 'effect.offset', key: key, props: {
        'x': _finite(x, 'x'),
        'y': _finite(y, 'y'),
        'animation': animation?.toMap(),
      }, slots: {
        'content': this
      });

  /// Scales the rendered content around [anchorX], [anchorY] (0...1).
  BloomNativeNode scale(
    double value, {
    double? y,
    double anchorX = .5,
    double anchorY = .5,
    BloomNativeAnimation? animation,
    String? key,
  }) =>
      BloomNativeNode(type: 'effect.scale', key: key, props: {
        'x': _finite(value, 'value'),
        'y': _finite(y ?? value, 'y'),
        'anchorX': _finite(anchorX, 'anchorX'),
        'anchorY': _finite(anchorY, 'anchorY'),
        'animation': animation?.toMap(),
      }, slots: {
        'content': this
      });

  /// Rotates the rendered content clockwise by [degrees].
  BloomNativeNode rotation(
    double degrees, {
    double anchorX = .5,
    double anchorY = .5,
    BloomNativeAnimation? animation,
    String? key,
  }) =>
      BloomNativeNode(type: 'effect.rotation', key: key, props: {
        'degrees': _finite(degrees, 'degrees'),
        'anchorX': _finite(anchorX, 'anchorX'),
        'anchorY': _finite(anchorY, 'anchorY'),
        'animation': animation?.toMap(),
      }, slots: {
        'content': this
      });

  /// Gaussian blur. On Android this requires API 31+ and is skipped below.
  BloomNativeNode blur(
    double radius, {
    bool opaque = false,
    BloomNativeAnimation? animation,
    String? key,
  }) {
    if (!radius.isFinite || radius < 0) {
      throw ArgumentError.value(radius, 'radius', 'Must be finite and >= 0');
    }
    return BloomNativeNode(type: 'effect.blur', key: key, props: {
      'radius': radius,
      'opaque': opaque,
      'animation': animation?.toMap(),
    }, slots: {
      'content': this
    });
  }

  /// Opacity whose changes animate natively.
  BloomNativeNode fade(
    double value, {
    required BloomNativeAnimation animation,
    String? key,
  }) {
    if (!value.isFinite || value < 0 || value > 1) {
      throw ArgumentError.value(value, 'opacity', 'Must be between 0 and 1');
    }
    return BloomNativeNode(
        type: 'opacity',
        key: key,
        props: {'value': value, 'animation': animation.toMap()},
        slots: {'content': this});
  }
}
