import 'dart:async';
import 'dart:convert';

import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

void main(List<String> arguments) async {
  final launch = SceneLaunch.fromArguments(arguments);
  await BloomNativeUi.initialize();
  runApp(BloomNativeUi.wrap(SceneCatalogApp(launch: launch)));
}

class SceneLaunch {
  const SceneLaunch({required this.identifier, required this.state});

  final String identifier;
  final Map<String, Object?> state;

  factory SceneLaunch.fromArguments(List<String> arguments) {
    for (final argument in arguments) {
      const prefix = '--bloom-scene=';
      if (!argument.startsWith(prefix)) continue;
      try {
        final payload = jsonDecode(argument.substring(prefix.length));
        if (payload is Map && payload['identifier'] is String) {
          return SceneLaunch(
            identifier: payload['identifier'] as String,
            state: payload['state'] is Map
                ? (payload['state'] as Map).cast<String, Object?>()
                : const {},
          );
        }
      } on FormatException {
        break;
      }
    }
    return const SceneLaunch(identifier: 'bloom-primary', state: {});
  }
}

class SceneCatalogApp extends StatefulWidget {
  const SceneCatalogApp({super.key, required this.launch});

  final SceneLaunch launch;

  @override
  State<SceneCatalogApp> createState() => _SceneCatalogAppState();
}

class _SceneCatalogAppState extends State<SceneCatalogApp> {
  static const _secondSceneIdentifier = 'bloom-second';

  late String _text = widget.launch.state['initialText'] as String? ?? '';
  String _status = 'Scene ready';
  String _focusStatus = 'not focused';
  List<String> _path = const [];
  int _counter = 0;
  String? _sceneError;
  late final StreamSubscription<BloomNativeApplicationErrorEvent>
      _sceneErrorSubscription;

  bool get _isSecondary => widget.launch.identifier == _secondSceneIdentifier;

  @override
  void initState() {
    super.initState();
    _sceneErrorSubscription =
        BloomNativeApplication.sceneErrors.listen((event) {
      if (!mounted) return;
      setState(() {
        _sceneError = '${event.operation}: ${event.message} (${event.code})';
        _status = 'Scene request failed';
      });
    });
  }

  @override
  void dispose() {
    _sceneErrorSubscription.cancel();
    super.dispose();
  }

  void _setStatus(String value) {
    if (mounted) setState(() => _status = value);
  }

  Future<void> _openSecondScene() async {
    _setStatus('Requesting second scene…');
    try {
      await BloomNativeApplication.activateScene(
        identifier: _secondSceneIdentifier,
        configurationName: 'Bloom Scene',
        state: {
          'initialText': 'Text owned by $_secondSceneIdentifier',
          'openedFrom': widget.launch.identifier,
        },
      );
      _setStatus('Second scene activation requested');
    } on PlatformException catch (error) {
      _setStatus('Activation rejected: ${error.code}');
    } on ArgumentError catch (error) {
      _setStatus('Invalid scene request: $error');
    }
  }

  Future<void> _closeThisScene() async {
    _setStatus('Requesting scene close…');
    try {
      await BloomNativeApplication.destroyScene(
        identifier: widget.launch.identifier,
      );
      _setStatus('Scene close requested');
    } on PlatformException catch (error) {
      _setStatus('Close rejected: ${error.code}');
    }
  }

  BloomNativeNode get _root => BloomNativeNavigation(
        title: _isSecondary ? 'Second Scene' : 'Scene Catalog',
        largeTitle: true,
        child: BloomNativeList(children: [
          BloomNativeSection(
            title: 'Window identity',
            children: [
              BloomNativeText(
                'Scene ID: ${widget.launch.identifier}',
                style: BloomNativeTextStyle.headline,
              ),
              BloomNativeText(
                'Initial state: ${jsonEncode(widget.launch.state)}',
                secondary: true,
              ),
              BloomNativeText('Status: $_status'),
              if (_sceneError != null)
                BloomNativeText(
                  'Native scene error: $_sceneError',
                  secondary: true,
                ),
            ],
          ),
          BloomNativeSection(
            title: 'Independent window state',
            children: [
              BloomNativeTextField(
                key: 'scene-text',
                placeholder: 'Text for this window',
                value: _text,
                onChanged: (value) => setState(() => _text = value),
                onFocusChanged: (focused) => setState(
                  () => _focusStatus = focused ? 'focused' : 'not focused',
                ),
              ),
              BloomNativeText('Field is $_focusStatus'),
              BloomNativeText('Local counter: $_counter'),
              BloomNativeButton(
                label: 'Increment this window',
                icon: 'plus',
                onPressed: () => setState(() => _counter++),
              ),
            ],
          ),
          BloomNativeSection(
            title: 'Scene lifecycle',
            children: [
              if (_isSecondary)
                BloomNativeButton(
                  label: 'Close this second scene',
                  icon: 'xmark',
                  role: BloomNativeButtonRole.destructive,
                  onPressed: _closeThisScene,
                )
              else ...[
                BloomNativeButton(
                  label: 'Open or activate second scene',
                  icon: 'rectangle.on.rectangle',
                  style: BloomNativeButtonStyle.prominent,
                  onPressed: _openSecondScene,
                ),
                BloomNativeButton(
                  label: 'Close second scene',
                  icon: 'xmark',
                  role: BloomNativeButtonRole.destructive,
                  onPressed: () async {
                    try {
                      await BloomNativeApplication.destroyScene(
                        identifier: _secondSceneIdentifier,
                      );
                      _setStatus('Second scene close requested');
                    } on PlatformException catch (error) {
                      _setStatus('Close rejected: ${error.code}');
                    }
                  },
                ),
              ],
              BloomNativeButton(
                label: 'Open native detail',
                icon: 'arrow.right',
                onPressed: () => setState(() => _path = const ['details']),
              ),
            ],
          ),
        ]),
      );

  BloomNativeNode get _detail => BloomNativeNavigation(
        title: 'Window Detail',
        largeTitle: false,
        child: BloomNativeList(children: [
          BloomNativeText('Detail for ${widget.launch.identifier}'),
          BloomNativeText(
              'This route and its local state belong to this scene.'),
          BloomNativeButton(
            label: 'Increment this window',
            icon: 'plus',
            onPressed: () => setState(() => _counter++),
          ),
          BloomNativeText('Local counter: $_counter'),
        ]),
      );

  @override
  Widget build(BuildContext context) => WidgetsApp(
        color: const Color(0xff2878d0),
        builder: (context, _) => BloomNativeView(
          child: BloomNativeNavigationStack(
            root: _root,
            destinations: {'details': _detail},
            path: _path,
            onPathChanged: (value) => setState(() => _path = value),
          ),
          onError: _setStatus,
        ),
      );
}
