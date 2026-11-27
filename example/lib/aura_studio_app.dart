import 'dart:math' as math;

import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await BloomNativeUi.initialize();
  runApp(const AuraStudioApp());
}

/// Custom color & surface palette for AURA — Acoustic & Focus Studio.
class _AuraPalette {
  static const terracotta = Color(0xFFC8553D);
  static const deepForest = Color(0xFF2E5E4E);
  static const obsidianTop = Color(0xFF1A1917);
  static const obsidianBottom = Color(0xFF2C2621);
  static const obsidianBorder = Color(0xFF473E36);
  static const warmSand = Color(0xFFE6B87D);
  static const alabaster = Color(0xFFF6F2EA);
  static const alabasterDeep = Color(0xFFECE4D7);
  static const stoneBorder = Color(0xFFD9CFC0);
  static const warmStone = Color(0xFF6B655C);
}

class _SoundscapePreset {
  const _SoundscapePreset({
    required this.id,
    required this.name,
    required this.frequency,
    required this.rain,
    required this.tape,
    required this.sub,
  });

  final String id;
  final String name;
  final String frequency;
  final double rain;
  final double tape;
  final double sub;
}

const _presets = <_SoundscapePreset>[
  _SoundscapePreset(
    id: 'kyoto',
    name: 'Kyoto Rain',
    frequency: '432 Hz',
    rain: 0.72,
    tape: 0.45,
    sub: 0.38,
  ),
  _SoundscapePreset(
    id: 'tape',
    name: 'Analog Tape',
    frequency: '528 Hz',
    rain: 0.25,
    tape: 0.84,
    sub: 0.52,
  ),
  _SoundscapePreset(
    id: 'cabin',
    name: 'Nordic Cabin',
    frequency: '174 Hz',
    rain: 0.58,
    tape: 0.34,
    sub: 0.78,
  ),
  _SoundscapePreset(
    id: 'library',
    name: 'Dusk Library',
    frequency: '396 Hz',
    rain: 0.40,
    tape: 0.62,
    sub: 0.30,
  ),
];

class _ReflectionEntry {
  const _ReflectionEntry({
    required this.tag,
    required this.text,
    required this.time,
  });

  final String tag;
  final String text;
  final String time;
}

class AuraStudioApp extends StatelessWidget {
  const AuraStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      color: _AuraPalette.terracotta,
      builder: (context, _) => const _AuraShell(),
    );
  }
}

class _AuraShell extends StatefulWidget {
  const _AuraShell();

  @override
  State<_AuraShell> createState() => _AuraShellState();
}

class _AuraShellState extends State<_AuraShell> {
  String _selectedTab = 'studio';

  // Studio state
  int _presetIndex = 0;
  int _cadenceIndex = 0; // 25m, 50m, 90m
  bool _isRunning = true;
  bool _deepWork = true;
  bool _spatialAudio = true;
  bool _liveNotification = true;
  bool _specsExpanded = false;
  bool _showSoundscapes = false;
  double _rain = _presets[0].rain;
  double _tape = _presets[0].tape;
  double _sub = _presets[0].sub;

  // Rhythm state
  int _chartStyleIndex = 0; // 0: Bar, 1: Area, 2: Line

  // Notes state
  String _draftNote = '';
  int _noteTagIndex = 0;
  final List<_ReflectionEntry> _notes = [
    const _ReflectionEntry(
      tag: 'Shipped',
      text: 'Finished Material 3 Expressive floating toolbar polish.',
      time: '10:40',
    ),
    const _ReflectionEntry(
      tag: 'Flow',
      text: '50-minute Kyoto Rain block with zero context switches.',
      time: '09:15',
    ),
  ];

  _SoundscapePreset get _activePreset => _presets[_presetIndex];

  String get _cadenceLabel => const ['25:00', '50:00', '90:00'][_cadenceIndex];

  double get _sessionProgress =>
      ((_rain * 0.4 + _tape * 0.35 + _sub * 0.25)).clamp(0.15, 0.95);

  void _applyPreset(int index) {
    final p = _presets[index];
    setState(() {
      _presetIndex = index;
      _rain = p.rain;
      _tape = p.tape;
      _sub = p.sub;
      _showSoundscapes = false;
    });
  }

  void _saveNote() {
    final trimmed = _draftNote.trim();
    if (trimmed.isEmpty) return;
    final tags = const ['Shipped', 'Flow', 'Idea'];
    setState(() {
      _notes.insert(
        0,
        _ReflectionEntry(
          tag: tags[_noteTagIndex],
          text: trimmed,
          time: 'Now',
        ),
      );
      _draftNote = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    return BloomNativeView(
      fallback: const Center(
        child: Text(
          'AURA Studio requires Android or iOS native view hosting.',
        ),
      ),
      child: BloomNativeTabs(
        selectedId: _selectedTab,
        onSelected: (id) => setState(() => _selectedTab = id),
        tabs: [
          BloomNativeTab(
            id: 'studio',
            label: 'Studio',
            icon: 'sparkles',
            child: _buildStudioTab(),
          ),
          BloomNativeTab(
            id: 'rhythm',
            label: 'Rhythm',
            icon: 'chart.bar',
            child: _buildRhythmTab(),
          ),
          BloomNativeTab(
            id: 'notes',
            label: 'Notes',
            icon: 'doc.text',
            child: _buildNotesTab(),
          ),
        ],
      ).tint(_AuraPalette.terracotta),
    );
  }

  BloomNativeNode _buildStudioTab() {
    final heroCard = BloomNativeStack(
      key: 'heroStack',
      children: [
        BloomNativeGraphics(
          key: 'heroBg',
          shape: BloomNativeGraphicsShape.roundedRectangle,
          cornerRadius: 28,
          fill: BloomNativeLinearGradient(
            stops: [
              BloomNativeGradientStop(
                  color: _AuraPalette.obsidianTop, location: 0),
              BloomNativeGradientStop(
                  color: _AuraPalette.obsidianBottom, location: 1),
            ],
          ),
          stroke: const BloomNativeColorStyle(_AuraPalette.obsidianBorder),
          lineWidth: 1.5,
        ).frame(expandWidth: true, height: 196),
        BloomNativeColumn(
          spacing: 10,
          children: [
            BloomNativeRow(
              spacing: 12,
              children: [
                BloomNativeColumn(
                  spacing: 4,
                  children: [
                    BloomNativeText.rich(
                      [
                        BloomNativeTextSpan(
                          text: '${_activePreset.name.toUpperCase()}  ',
                          style: BloomNativeTextStyle.caption,
                          bold: true,
                          color: _AuraPalette.warmSand,
                        ),
                        BloomNativeTextSpan(
                          text: '· ${_activePreset.frequency}',
                          style: BloomNativeTextStyle.caption,
                          color: const Color(0xFFA89F94),
                        ),
                      ],
                    ),
                    BloomNativeText.rich(
                      [
                        BloomNativeTextSpan(
                          text: _cadenceLabel,
                          style: BloomNativeTextStyle.largeTitle,
                          bold: true,
                          color: const Color(0xFFFAF6F0),
                        ),
                        BloomNativeTextSpan(
                          text: _isRunning ? '  ACTIVE' : '  PAUSED',
                          style: BloomNativeTextStyle.caption,
                          bold: true,
                          color: _isRunning
                              ? _AuraPalette.warmSand
                              : const Color(0xFF8C847A),
                        ),
                      ],
                    ),
                  ],
                ),
                BloomNativeSpacer(),
                if (_isRunning)
                  BloomNativeProgress(
                    key: 'studioLoader',
                  ),
              ],
            ),
            BloomNativeCanvas(
              key: 'waveformCanvas',
              width: 320,
              height: 62,
              accessibilityLabel: 'Live acoustic resonance waveform',
              commands: _buildWaveformCommands(),
            ),
            BloomNativeProgress(
              key: 'sessionWave',
              label:
                  'Acoustic warmth ${(_sessionProgress * 100).round()}% · ${_spatialAudio ? "Spatial" : "Stereo"}',
              value: _sessionProgress,
            ),
          ],
        ).padding(18),
      ],
    );

    final form = BloomNativeForm(
      children: [
        heroCard,
        BloomNativeSection(
          title: 'Session Cadence',
          children: [
            BloomNativePicker(
              key: 'cadencePicker',
              label: 'Duration',
              options: const ['25m', '50m', '90m'],
              selectedIndex: _cadenceIndex,
              style: BloomNativePickerStyle.segmented,
              onSelected: (i) => setState(() => _cadenceIndex = i),
            ),
            BloomNativeRow(
              spacing: 10,
              children: [
                BloomNativeToggle(
                  key: 'deepWorkToggle',
                  label: 'Deep Work',
                  style: BloomNativeToggleStyle.button,
                  value: _deepWork,
                  onChanged: (v) => setState(() => _deepWork = v),
                ),
                BloomNativeToggle(
                  key: 'spatialToggle',
                  label: 'Spatial Audio',
                  style: BloomNativeToggleStyle.button,
                  value: _spatialAudio,
                  onChanged: (v) => setState(() => _spatialAudio = v),
                ),
              ],
            ),
            BloomNativeControlGroup(
              key: 'studioActions',
              controls: [
                BloomNativeButton(
                  key: 'playPauseBtn',
                  label: _isRunning ? 'Pause Focus' : 'Start Focus',
                  style: BloomNativeButtonStyle.prominent,
                  onPressed: () => setState(() => _isRunning = !_isRunning),
                ),
                BloomNativeButton(
                  key: 'soundscapesBtn',
                  label: 'Soundscapes',
                  style: BloomNativeButtonStyle.bordered,
                  onPressed: () => setState(() => _showSoundscapes = true),
                ),
              ],
            ),
          ],
        ),
        BloomNativeSection(
          title: 'Acoustic Mixer',
          footer:
              'Adjusting faders updates the native Compose Canvas spectrum in real time.',
          children: [
            BloomNativeSlider(
              key: 'rainSlider',
              label: 'Rain Texture (${(_rain * 100).round()}%)',
              value: _rain,
              onChanged: (v) => setState(() => _rain = v),
            ),
            BloomNativeSlider(
              key: 'tapeSlider',
              label: 'Analog Tape (${(_tape * 100).round()}%)',
              value: _tape,
              onChanged: (v) => setState(() => _tape = v),
            ),
            BloomNativeSlider(
              key: 'subSlider',
              label: 'Sub Resonance (${(_sub * 100).round()}%)',
              value: _sub,
              onChanged: (v) => setState(() => _sub = v),
            ),
            BloomNativeToggle(
              key: 'liveNotifToggle',
              label: 'Live Status Progress',
              value: _liveNotification,
              onChanged: (v) => setState(() => _liveNotification = v),
            ),
            BloomNativeDisclosureGroup(
              key: 'engineSpecs',
              title: 'Acoustic Engine Specs',
              expanded: _specsExpanded,
              onExpandedChanged: (v) => setState(() => _specsExpanded = v),
              content: BloomNativeText(
                'Native Material 3 Expressive controls paired with GPU-backed Compose Canvas spectrum and hardware haptic detents.',
                style: BloomNativeTextStyle.footnote,
              ),
            ),
          ],
        ),
      ],
    );

    return BloomNativeNavigation(
      title: 'AURA Studio',
      subtitle: 'Acoustic Focus · Material 3 Expressive',
      child: BloomNativePresentation(
        isPresented: _showSoundscapes,
        onDismiss: () => setState(() => _showSoundscapes = false),
        content: BloomNativeColumn(
          spacing: 12,
          children: [
            BloomNativeText(
              'Select Soundscape',
              style: BloomNativeTextStyle.title2,
              bold: true,
            ),
            BloomNativeText(
              'Curated binaural textures tuned for deep work.',
              style: BloomNativeTextStyle.footnote,
              secondary: true,
            ),
            for (var i = 0; i < _presets.length; i++)
              BloomNativeButton(
                key: 'preset_$i',
                label:
                    '${_presets[i].name} · ${_presets[i].frequency}${i == _presetIndex ? "  ✓" : ""}',
                style: i == _presetIndex
                    ? BloomNativeButtonStyle.prominent
                    : BloomNativeButtonStyle.bordered,
                onPressed: () => _applyPreset(i),
              ),
          ],
        ).padding(20),
        child: form,
      ),
    );
  }

  List<BloomNativeCanvasCommand> _buildWaveformCommands() {
    final commands = <BloomNativeCanvasCommand>[];
    const barCount = 18;
    const width = 300.0;
    const height = 58.0;
    final slot = width / barCount;
    final barW = slot * 0.56;

    for (var i = 0; i < barCount; i++) {
      final phase = i / (barCount - 1);
      final wave = 0.5 +
          0.5 *
              math.sin(
                phase * math.pi * 2.4 +
                    _rain * 3.0 +
                    (_isRunning ? 0.6 : 0.0),
              );
      final weight = i < 6
          ? _sub
          : (i < 12 ? _tape : _rain);
      final amp = (0.22 + wave * 0.45 + weight * 0.33).clamp(0.18, 1.0);
      final barH = height * amp;
      final x = i * slot + (slot - barW) / 2;
      final y = (height - barH) / 2;
      final color = i % 3 == 0
          ? _AuraPalette.terracotta
          : (i % 3 == 1
              ? _AuraPalette.warmSand
              : const Color(0xFF7FA99B));
      commands.add(
        BloomNativeCanvasRectCommand(
          x: x,
          y: y,
          width: barW,
          height: barH,
          fillColor: color,
        ),
      );
    }
    return commands;
  }

  BloomNativeNode _buildRhythmTab() {
    final markKind = switch (_chartStyleIndex) {
      1 => BloomNativeChartMarkKind.area,
      2 => BloomNativeChartMarkKind.line,
      _ => BloomNativeChartMarkKind.bar,
    };

    return BloomNativeNavigation(
      title: 'Focus Rhythm',
      subtitle: 'Weekly Cadence & Recovery',
      child: BloomNativeForm(
        children: [
          BloomNativeRow(
            spacing: 10,
            children: [
              _statTile(
                key: 'statFocus',
                value: '4.6h',
                label: 'Deep Focus',
                top: _AuraPalette.obsidianTop,
                bottom: _AuraPalette.obsidianBottom,
                border: _AuraPalette.obsidianBorder,
                valueColor: _AuraPalette.warmSand,
                labelColor: const Color(0xFFB5ACA0),
              ),
              _statTile(
                key: 'statFlow',
                value: '92%',
                label: 'Flow Index',
                top: _AuraPalette.deepForest,
                bottom: const Color(0xFF1F4237),
                border: const Color(0xFF3E7865),
                valueColor: const Color(0xFFF6F2EA),
                labelColor: const Color(0xFFC2DDD3),
              ),
              _statTile(
                key: 'statStreak',
                value: '12d',
                label: 'Streak',
                top: _AuraPalette.alabaster,
                bottom: _AuraPalette.alabasterDeep,
                border: _AuraPalette.stoneBorder,
                valueColor: _AuraPalette.terracotta,
                labelColor: _AuraPalette.warmStone,
              ),
            ],
          ),
          BloomNativeSection(
            title: 'Weekly Focus Minutes',
            children: [
              BloomNativePicker(
                key: 'chartModePicker',
                label: 'Chart Style',
                options: const ['Bar', 'Area', 'Line'],
                selectedIndex: _chartStyleIndex,
                style: BloomNativePickerStyle.segmented,
                onSelected: (i) => setState(() => _chartStyleIndex = i),
              ),
              BloomNativeChart(
                key: 'focusChart',
                accessibilityLabel: 'Weekly deep focus minutes',
                data: [
                  BloomNativeChartDatum(
                      mark: markKind, x: 1, y: 52, label: 'Mon'),
                  BloomNativeChartDatum(
                      mark: markKind, x: 2, y: 74, label: 'Tue'),
                  BloomNativeChartDatum(
                      mark: markKind, x: 3, y: 61, label: 'Wed'),
                  BloomNativeChartDatum(
                      mark: markKind, x: 4, y: 88, label: 'Thu'),
                  BloomNativeChartDatum(
                      mark: markKind, x: 5, y: 69, label: 'Fri'),
                ],
              ),
            ],
          ),
          BloomNativeSection(
            title: 'Daily Balance Rings',
            children: [
              BloomNativeRow(
                spacing: 16,
                children: [
                  BloomNativeActivityRings(
                    key: 'dailyRings',
                    move: 4.6,
                    moveGoal: 5.0,
                    exercise: 24,
                    exerciseGoal: 30,
                    stand: 10,
                    standGoal: 12,
                  ),
                  BloomNativeColumn(
                    spacing: 6,
                    children: [
                      BloomNativeText('Focus  4.6 / 5.0 h',
                          style: BloomNativeTextStyle.subheadline, bold: true),
                      BloomNativeText('Calm Breaks  24 / 30 m',
                          style: BloomNativeTextStyle.footnote,
                          secondary: true),
                      BloomNativeText('Posture  10 / 12 h',
                          style: BloomNativeTextStyle.footnote,
                          secondary: true),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  BloomNativeNode _statTile({
    required String key,
    required String value,
    required String label,
    required Color top,
    required Color bottom,
    required Color border,
    required Color valueColor,
    required Color labelColor,
  }) {
    return BloomNativeStack(
      key: key,
      children: [
        BloomNativeGraphics(
          shape: BloomNativeGraphicsShape.roundedRectangle,
          cornerRadius: 20,
          fill: BloomNativeLinearGradient(
            stops: [
              BloomNativeGradientStop(color: top, location: 0),
              BloomNativeGradientStop(color: bottom, location: 1),
            ],
          ),
          stroke: BloomNativeColorStyle(border),
          lineWidth: 1,
        ).frame(width: 104, height: 82),
        BloomNativeColumn(
          spacing: 2,
          alignment: BloomNativeAlignment.center,
          children: [
            BloomNativeText(
              value,
              style: BloomNativeTextStyle.title2,
              bold: true,
              color: valueColor,
            ),
            BloomNativeText(
              label,
              style: BloomNativeTextStyle.caption,
              color: labelColor,
            ),
          ],
        ).padding(10),
      ],
    );
  }

  BloomNativeNode _buildNotesTab() {
    return BloomNativeNavigation(
      title: 'Session Notes',
      subtitle: 'Capture What Moved Forward',
      child: BloomNativeForm(
        children: [
          BloomNativeStack(
            key: 'notesBanner',
            children: [
              BloomNativeGraphics(
                shape: BloomNativeGraphicsShape.roundedRectangle,
                cornerRadius: 24,
                fill: BloomNativeLinearGradient(
                  stops: [
                    BloomNativeGradientStop(
                        color: _AuraPalette.deepForest, location: 0),
                    BloomNativeGradientStop(
                        color: const Color(0xFF1A382E), location: 1),
                  ],
                ),
                stroke: const BloomNativeColorStyle(Color(0xFF3F7765)),
                lineWidth: 1,
              ).frame(expandWidth: true, height: 98),
              BloomNativeColumn(
                spacing: 4,
                children: [
                  BloomNativeText(
                    'SESSION REFLECTION',
                    style: BloomNativeTextStyle.caption,
                    bold: true,
                    color: _AuraPalette.warmSand,
                  ),
                  BloomNativeText(
                    'Log a quick win or idea before switching contexts.',
                    style: BloomNativeTextStyle.subheadline,
                    color: const Color(0xFFF6F2EA),
                  ),
                ],
              ).padding(16),
            ],
          ),
          BloomNativeSection(
            title: 'Quick Capture',
            children: [
              BloomNativeTextField(
                key: 'noteInput',
                placeholder: 'What did you ship or notice?',
                value: _draftNote,
                onChanged: (v) => setState(() => _draftNote = v),
              ),
              BloomNativePicker(
                key: 'tagPicker',
                label: 'Tag',
                options: const ['Shipped', 'Flow', 'Idea'],
                selectedIndex: _noteTagIndex,
                style: BloomNativePickerStyle.segmented,
                onSelected: (i) => setState(() => _noteTagIndex = i),
              ),
              BloomNativeButton(
                key: 'saveNoteBtn',
                label: 'Save Reflection',
                style: BloomNativeButtonStyle.prominent,
                onPressed: _saveNote,
              ),
            ],
          ),
          BloomNativeSection(
            title: 'Recent Reflections',
            children: [
              for (var i = 0; i < _notes.length; i++)
                BloomNativeColumn(
                  key: 'reflection_$i',
                  spacing: 4,
                  children: [
                    BloomNativeText.rich(
                      [
                        BloomNativeTextSpan(
                          text: '${_notes[i].tag.toUpperCase()}  ',
                          style: BloomNativeTextStyle.caption,
                          bold: true,
                          color: _AuraPalette.terracotta,
                        ),
                        BloomNativeTextSpan(
                          text: '· ${_notes[i].time}',
                          style: BloomNativeTextStyle.caption,
                          color: _AuraPalette.warmStone,
                        ),
                      ],
                    ),
                    BloomNativeText(
                      _notes[i].text,
                      style: BloomNativeTextStyle.body,
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
