import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';

/// Run with `flutter run -t lib/video_catalog.dart` in the example host.
Future<void> main() async {
  await BloomNativeUi.initialize();
  runApp(BloomNativeUi.wrap(const VideoCatalogApp()));
}

class VideoCatalogApp extends StatefulWidget {
  const VideoCatalogApp({super.key});

  @override
  State<VideoCatalogApp> createState() => _VideoCatalogAppState();
}

class _VideoCatalogAppState extends State<VideoCatalogApp> {
  String _playback = 'Ready · press play in the native controls';
  String _pictureInPicture = 'Not active';

  @override
  Widget build(BuildContext context) => WidgetsApp(
        color: const Color(0xff111827),
        builder: (context, _) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Native AVKit · Picture in Picture',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                Text('Playback: $_playback'),
                const SizedBox(height: 4),
                Text('Picture in Picture: $_pictureInPicture'),
                const SizedBox(height: 18),
                BloomNativeView(
                  height: 300,
                  child: BloomNativeVideo(
                    url: Uri.parse(
                      'https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/master.m3u8',
                    ),
                    autoplay: false,
                    showControls: true,
                    allowsPictureInPicture: true,
                    automaticallyStartsPictureInPicture: false,
                    entersFullScreenWhenPlaybackBegins: false,
                    exitsFullScreenWhenPlaybackEnds: false,
                    requiresLinearPlayback: false,
                    onPlaybackState: (value) {
                      if (mounted) setState(() => _playback = value);
                    },
                    onPictureInPictureState: (state) {
                      if (mounted) {
                        setState(() => _pictureInPicture = state.name);
                      }
                    },
                    onError: (error) {
                      if (mounted) {
                        setState(() => _playback =
                            'Error: ${error['message'] ?? 'Video playback failed'}');
                      }
                    },
                  ),
                  fallback: const Center(
                    child: Text(
                        'Native AVKit video is available in the iOS host.'),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Playback is manual. Use the native player controls to start '
                  'the stream and enter Picture in Picture.',
                ),
              ],
            ),
          ),
        ),
      );
}
