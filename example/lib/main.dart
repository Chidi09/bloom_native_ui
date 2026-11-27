import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';

import 'pulse_hub_app.dart';

Future<void> main() async {
  await BloomNativeUi.initialize();
  runApp(const PulseHubApp());
}
