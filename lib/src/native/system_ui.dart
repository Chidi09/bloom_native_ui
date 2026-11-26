import 'dart:async';
import 'package:flutter/services.dart';

/// Active native screens share the application's status bar. The most recently
/// activated screen owns visibility until its appearance lease is released.
class NativeSystemUiLeases {
  static final _visible = <Object, ({bool? visible, bool? homeHidden})>{};

  static void update(Object lease, bool? visible,
      {bool? homeIndicatorAutoHidden}) {
    _visible.remove(lease);
    _visible[lease] = (visible: visible, homeHidden: homeIndicatorAutoHidden);
    _apply();
  }

  static void release(Object lease) {
    if (_visible.remove(lease) != null) _apply();
  }

  static void _apply() {
    var visible = true;
    var homeHidden = false;
    for (final preference in _visible.values) {
      visible = preference.visible ?? visible;
      homeHidden = preference.homeHidden ?? homeHidden;
    }
    unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: [
      if (visible) SystemUiOverlay.top,
      if (!homeHidden) SystemUiOverlay.bottom,
    ]));
  }
}
