import 'dart:math' as math;

import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  await BloomNativeUi.initialize();
  runApp(const PulseHubApp());
}

class _PulsePalette {
  static const cobalt = Color(0xFF1A62C6);
  static const coral = Color(0xFFE63963);
  static const ink = Color(0xFF0F172A);
  static const slate = Color(0xFF64748B);
  static const softIce = Color(0xFFEDF2FA);
  static const white = Color(0xFFFFFFFF);
}

class _PulseStory {
  const _PulseStory({
    required this.id,
    required this.author,
    required this.category,
    required this.title,
    required this.summary,
    required this.date,
    required this.readTime,
    required this.shape,
    required this.gradientTop,
    required this.gradientBottom,
    required this.accent,
    this.badge,
    this.artKind = 'wasp',
  });

  final String id;
  final String author;
  final String category;
  final String title;
  final String summary;
  final String date;
  final String readTime;
  final BloomNativeClipShape shape;
  final Color gradientTop;
  final Color gradientBottom;
  final Color accent;
  final String? badge;
  final String artKind;
}

const _heroStories = <_PulseStory>[
  _PulseStory(
    id: 'wasps',
    author: 'Mia Turner',
    category: 'Technology',
    title: 'Robot Wasps Are Learning to Swarm',
    summary:
        'Micro-actuated aerial swarms coordinate pollination and infrastructure inspection without centralized GPS.',
    date: '21 Oct 2025',
    readTime: '3 min read',
    shape: BloomNativeClipShape.clover4Leaf,
    gradientTop: Color(0xFFF5D033),
    gradientBottom: Color(0xFFB38600),
    accent: Color(0xFF1C1917),
    artKind: 'wasp',
  ),
  _PulseStory(
    id: 'neural',
    author: 'Daniel Brooks',
    category: 'AI & Tech',
    title: 'The Rise of AI: Neural Networks in Action',
    summary:
        'On-device multimodal models now run directly inside native mobile surfaces at locked 120 Hz frame budgets.',
    date: '20 Oct 2025',
    readTime: '4 min read',
    shape: BloomNativeClipShape.arch,
    gradientTop: Color(0xFFCADDF0),
    gradientBottom: Color(0xFF426790),
    accent: Color(0xFFF8FAFC),
    badge: 'Trending #1',
    artKind: 'figure',
  ),
  _PulseStory(
    id: 'robotics',
    author: 'Liam Chen',
    category: 'Technology',
    title: 'Construction Jobs Shift as Robots Rise',
    summary:
        'Autonomous gantry cranes and computer-vision welders are turning job sites into supervised digital fabrication floors.',
    date: '19 Oct 2025',
    readTime: '5 min read',
    shape: BloomNativeClipShape.cookie4Sided,
    gradientTop: Color(0xFF283A4E),
    gradientBottom: Color(0xFF0F1926),
    accent: Color(0xFF60A5FA),
    artKind: 'crane',
  ),
];

const _feedStories = <_PulseStory>[
  _PulseStory(
    id: 'startups_future',
    author: 'Emma Calloway',
    category: 'Startups',
    title: 'Startups Shaping the Future of Technology',
    summary:
        'Lean seed-stage teams are shipping native hardware-accelerated interfaces with a fraction of traditional headcount.',
    date: '20 Oct 2025',
    readTime: '2 min read',
    shape: BloomNativeClipShape.circle,
    gradientTop: Color(0xFF1E293B),
    gradientBottom: Color(0xFF0B1120),
    accent: Color(0xFF38BDF8),
    artKind: 'crane',
  ),
  _PulseStory(
    id: 'supply_chains',
    author: 'Alex Reed',
    category: 'Startups',
    title: 'Autonomous Supply Chains Enter Mainstream',
    summary:
        'Warehouse robotics and predictive routing cut regional fulfillment latency under 90 minutes.',
    date: '19 Oct 2025',
    readTime: '4 min read',
    shape: BloomNativeClipShape.cookie7Sided,
    gradientTop: Color(0xFF2E5E4E),
    gradientBottom: Color(0xFF132D24),
    accent: Color(0xFF86EFAC),
    artKind: 'figure',
  ),
  _PulseStory(
    id: 'on_device',
    author: 'Nadia Okafor',
    category: 'AI & Tech',
    title: 'On-Device Models Break the 120fps Barrier',
    summary:
        'Quantized vision transformers paired with Metal and Vulkan shaders eliminate cloud round-trips for UI intelligence.',
    date: '18 Oct 2025',
    readTime: '3 min read',
    shape: BloomNativeClipShape.clover4Leaf,
    gradientTop: Color(0xFF1D4ED8),
    gradientBottom: Color(0xFF1E1B4B),
    accent: Color(0xFF93C5FD),
    artKind: 'wasp',
  ),
  _PulseStory(
    id: 'solid_state',
    author: 'Kenji Sato',
    category: 'Future',
    title: 'Solid-State Batteries Reach Commercial Pilots',
    summary:
        'High-density ceramic electrolytes double energy density for compact drones and wearable computing.',
    date: '17 Oct 2025',
    readTime: '5 min read',
    shape: BloomNativeClipShape.softBurst,
    gradientTop: Color(0xFF9A3412),
    gradientBottom: Color(0xFF431407),
    accent: Color(0xFFFDBA74),
    artKind: 'crane',
  ),
];

class _VideoClip {
  const _VideoClip({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.url,
  });

  final String id;
  final String title;
  final String subtitle;
  final String url;
}

const _videoClips = <_VideoClip>[
  _VideoClip(
    id: 'swarm',
    title: 'Swarm Robotics Lab',
    subtitle: 'Cached ExoPlayer · 100 MB LRU + 500 ms fast-start',
    url: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
  ),
  _VideoClip(
    id: 'neural',
    title: 'Neural Hardware Tour',
    subtitle: 'Preloaded leading bytes · TextureView card mode',
    url: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4',
  ),
];

const _categories = <String>[
  'All',
  'Trending',
  'Startups',
  'AI & Tech',
  'Future',
];

class PulseHubApp extends StatelessWidget {
  const PulseHubApp({super.key});

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      color: _PulsePalette.cobalt,
      builder: (context, _) => const _PulseHubShell(),
    );
  }
}

class _PulseHubShell extends StatefulWidget {
  const _PulseHubShell();

  @override
  State<_PulseHubShell> createState() => _PulseHubShellState();
}

class _PulseHubShellState extends State<_PulseHubShell> {
  String _selectedTab = 'home';
  String _selectedCategory = 'All';
  String _searchQuery = '';
  _PulseStory? _activeStory;
  bool _alertsOpen = false;
  int _selectedVideoIndex = 0;
  String _playbackState = 'ready';
  final Set<String> _savedIds = {'wasps', 'startups_future'};

  @override
  void initState() {
    super.initState();
    BloomNativeVideo.preload([
      for (final clip in _videoClips) Uri.parse(clip.url),
    ]);
  }

  List<_PulseStory> get _allStories => [..._heroStories, ..._feedStories];

  List<_PulseStory> get _filteredFeed {
    if (_selectedCategory == 'All') return _feedStories;
    if (_selectedCategory == 'Trending') {
      return [..._heroStories, _feedStories.first];
    }
    return _feedStories
        .where((s) => s.category == _selectedCategory)
        .toList();
  }

  List<_PulseStory> get _savedStories =>
      _allStories.where((s) => _savedIds.contains(s.id)).toList();

  void _toggleSaved(String id) {
    setState(() {
      if (_savedIds.contains(id)) {
        _savedIds.remove(id);
      } else {
        _savedIds.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return BloomNativeView(
      fallback: const Center(
        child: Text(
          'PulseHub requires Android or iOS native view hosting.',
        ),
      ),
      child: BloomNativeTabs(
        selectedId: _selectedTab,
        onSelected: (id) => setState(() => _selectedTab = id),
        tabs: [
          BloomNativeTab(
            id: 'home',
            label: 'Home',
            icon: 'house',
            child: _buildHomeTab(),
          ),
          BloomNativeTab(
            id: 'saved',
            label: 'Saved',
            icon: 'bookmark',
            badge: _savedIds.length,
            child: _buildSavedTab(),
          ),
          BloomNativeTab(
            id: 'video',
            label: 'Video',
            icon: 'play.fill',
            child: _buildVideoTab(),
          ),
          BloomNativeTab(
            id: 'search',
            label: 'Search',
            icon: 'magnifyingglass',
            role: BloomNativeTabRole.search,
            child: _buildSearchTab(),
          ),
        ],
      )
          .tint(_PulsePalette.cobalt)
          .colorScheme(BloomNativeColorScheme.light),
    );
  }

  BloomNativeNode _buildHomeTab() {
    final topBar = BloomNativeRow(
      spacing: 8,
      children: [
        BloomNativeText(
          'PulseHub',
          style: BloomNativeTextStyle.title,
          bold: true,
          color: _PulsePalette.ink,
        ),
        BloomNativeSpacer(),
        _circleActionButton(
          key: 'topSearchBtn',
          icon: 'magnifyingglass',
          onTap: () => setState(() => _selectedTab = 'search'),
        ),
        _circleActionButton(
          key: 'topBellBtn',
          icon: 'bell',
          onTap: () => setState(() => _alertsOpen = true),
        ),
      ],
    ).padding(4);

    final heroCarousel = BloomNativeScrollView(
      key: 'heroCarousel',
      axis: BloomNativeAxis.horizontal,
      showsIndicators: false,
      targetBehavior: BloomNativeScrollTargetBehavior.viewAligned,
      child: BloomNativeRow(
        spacing: 14,
        children: [
          for (final story in _heroStories) _buildHeroCard(story),
        ],
      ),
    );

    final chipRail = BloomNativeScrollView(
      key: 'categoryRail',
      axis: BloomNativeAxis.horizontal,
      showsIndicators: false,
      child: BloomNativeRow(
        spacing: 8,
        children: [
          for (final cat in _categories) _buildFilterChip(cat),
        ],
      ),
    );

    final list = BloomNativeList(
      key: 'homeFeed',
      sectionSpacing: BloomNativeListSectionSpacing.compact,
      children: [
        topBar,
        heroCarousel,
        BloomNativeText(
          'For You',
          style: BloomNativeTextStyle.title3,
          bold: true,
          color: _PulsePalette.ink,
        ),
        chipRail,
        for (final story in _filteredFeed) _buildArticleRow(story),
      ],
    );

    return list
        .let(
          (node) => BloomNativePresentation(
            isPresented: _activeStory != null,
            onDismiss: () => setState(() => _activeStory = null),
            content: _activeStory == null
                ? BloomNativeSpacer()
                : _buildReaderSheet(_activeStory!),
            child: node,
          ),
        )
        .let(
          (node) => BloomNativePresentation(
            isPresented: _alertsOpen,
            onDismiss: () => setState(() => _alertsOpen = false),
            content: BloomNativeColumn(
              spacing: 12,
              children: [
                BloomNativeText(
                  'Pulse Alerts',
                  style: BloomNativeTextStyle.title2,
                  bold: true,
                ),
                BloomNativeText(
                  '3 stories in AI & Tech crossed 10k readers in the last hour.',
                  style: BloomNativeTextStyle.body,
                  secondary: true,
                ),
                BloomNativeButton(
                  label: 'Got it',
                  style: BloomNativeButtonStyle.prominent,
                  onPressed: () => setState(() => _alertsOpen = false),
                ),
              ],
            ).padding(20),
            child: node,
          ),
        );
  }

  BloomNativeNode _circleActionButton({
    required String key,
    required String icon,
    required VoidCallback onTap,
  }) {
    return BloomNativeSymbol(
      icon,
      size: 18,
      color: _PulsePalette.ink,
    )
        .padding(10)
        .background(_PulsePalette.softIce, cornerRadius: 20)
        .onTap(onTap, key: key);
  }

  BloomNativeNode _buildHeroCard(_PulseStory story) {
    return BloomNativeStack(
      key: 'hero_${story.id}',
      alignment: 'bottomLeading',
      children: [
        BloomNativeGraphics(
          shape: BloomNativeGraphicsShape.roundedRectangle,
          cornerRadius: 0,
          fill: BloomNativeLinearGradient(
            stops: [
              BloomNativeGradientStop(color: story.gradientTop, location: 0),
              BloomNativeGradientStop(
                  color: story.gradientBottom, location: 1),
            ],
          ),
        ).frame(width: 248, height: 248),
        BloomNativeCanvas(
          width: 248,
          height: 248,
          commands: _buildArtCommands(story, size: 248),
        ),
        BloomNativeGraphics(
          shape: BloomNativeGraphicsShape.rectangle,
          cornerRadius: 0,
          fill: BloomNativeLinearGradient(
            stops: [
              BloomNativeGradientStop(
                  color: const Color(0x00000000), location: 0.42),
              BloomNativeGradientStop(
                  color: const Color(0xB8090D16), location: 1),
            ],
          ),
        ).frame(width: 248, height: 248),
        if (story.badge != null)
          BloomNativeColumn(
            alignment: BloomNativeAlignment.center,
            children: [
              BloomNativeRow(
                spacing: 6,
                children: [
                  BloomNativeSymbol(
                    'bolt.fill',
                    size: 13,
                    color: _PulsePalette.coral,
                  ),
                  BloomNativeText(
                    story.badge!,
                    style: BloomNativeTextStyle.caption,
                    bold: true,
                    color: _PulsePalette.ink,
                  ),
                ],
              )
                  .padding(8)
                  .background(_PulsePalette.white, cornerRadius: 16)
                  .padding(14),
              BloomNativeSpacer(),
            ],
          ).frame(width: 248, height: 248),
        BloomNativeColumn(
          spacing: 4,
          children: [
            BloomNativeText(
              '${story.author}  ·  ${story.category}',
              style: BloomNativeTextStyle.caption,
              color: const Color(0xFFE2E8F0),
            ),
            BloomNativeText(
              story.title,
              style: BloomNativeTextStyle.headline,
              bold: true,
              color: _PulsePalette.white,
              maxLines: 2,
            ),
          ],
        ).padding(26),
      ],
    )
        .frame(width: 248, height: 248)
        .clipShape(story.shape, key: 'clip_${story.id}')
        .onTap(() => setState(() => _activeStory = story),
            key: 'tap_${story.id}');
  }

  BloomNativeNode _buildFilterChip(String label) {
    final selected = _selectedCategory == label;
    return BloomNativeText(
      label,
      style: BloomNativeTextStyle.footnote,
      bold: selected,
      color: selected ? _PulsePalette.white : _PulsePalette.ink,
    )
        .padding(10)
        .background(
          selected ? _PulsePalette.cobalt : _PulsePalette.softIce,
          cornerRadius: 20,
        )
        .onTap(
          () => setState(() => _selectedCategory = label),
          key: 'chip_$label',
        );
  }

  BloomNativeNode _buildArticleRow(_PulseStory story) {
    final isSaved = _savedIds.contains(story.id);
    return BloomNativeRow(
      key: 'row_${story.id}',
      spacing: 12,
      children: [
        BloomNativeColumn(
          spacing: 4,
          children: [
            BloomNativeText(
              '${story.author}  ·  ${story.category}${isSaved ? "  ★" : ""}',
              style: BloomNativeTextStyle.caption,
              color: _PulsePalette.slate,
            ),
            BloomNativeText(
              story.title,
              style: BloomNativeTextStyle.subheadline,
              bold: true,
              color: _PulsePalette.ink,
              maxLines: 2,
            ),
            BloomNativeText(
              '${story.date}   |   ${story.readTime}',
              style: BloomNativeTextStyle.caption,
              color: _PulsePalette.slate,
            ),
          ],
        ).frame(width: 220, alignment: BloomNativeAlignment.leading),
        BloomNativeSpacer(),
        BloomNativeStack(
          children: [
            BloomNativeGraphics(
              shape: BloomNativeGraphicsShape.rectangle,
              fill: BloomNativeLinearGradient(
                stops: [
                  BloomNativeGradientStop(
                      color: story.gradientTop, location: 0),
                  BloomNativeGradientStop(
                      color: story.gradientBottom, location: 1),
                ],
              ),
            ).frame(width: 72, height: 72),
            BloomNativeCanvas(
              width: 72,
              height: 72,
              commands: _buildArtCommands(story, size: 72),
            ),
          ],
        ).frame(width: 72, height: 72).clipShape(story.shape),
      ],
    )
        .padding(12)
        .background(_PulsePalette.softIce, cornerRadius: 20)
        .onTap(() => setState(() => _activeStory = story),
            key: 'article_${story.id}');
  }

  BloomNativeNode _buildReaderSheet(_PulseStory story) {
    final saved = _savedIds.contains(story.id);
    return BloomNativeColumn(
      spacing: 14,
      children: [
        BloomNativeText(
          '${story.category.toUpperCase()}  ·  ${story.readTime}',
          style: BloomNativeTextStyle.caption,
          bold: true,
          color: _PulsePalette.cobalt,
        ),
        BloomNativeText(
          story.title,
          style: BloomNativeTextStyle.title2,
          bold: true,
          color: _PulsePalette.ink,
        ),
        BloomNativeText(
          'By ${story.author} · ${story.date}',
          style: BloomNativeTextStyle.footnote,
          color: _PulsePalette.slate,
        ),
        BloomNativeText(
          story.summary,
          style: BloomNativeTextStyle.body,
          color: _PulsePalette.ink,
        ),
        BloomNativeControlGroup(
          controls: [
            BloomNativeButton(
              label: saved ? 'Saved ✓' : 'Save Story',
              style: saved
                  ? BloomNativeButtonStyle.bordered
                  : BloomNativeButtonStyle.prominent,
              onPressed: () => _toggleSaved(story.id),
            ),
            BloomNativeButton(
              label: 'Close',
              style: BloomNativeButtonStyle.bordered,
              onPressed: () => setState(() => _activeStory = null),
            ),
          ],
        ),
      ],
    ).padding(20);
  }

  BloomNativeNode _buildSavedTab() {
    final saved = _savedStories;
    return BloomNativeNavigation(
      title: 'Saved Stories',
      subtitle: '${saved.length} offline-ready articles',
      child: BloomNativeList(
        key: 'savedList',
        children: [
          if (saved.isEmpty)
            BloomNativeSection(
              title: 'Reading List',
              children: [
                BloomNativeText(
                  'No saved stories yet. Tap any story on Home to bookmark it.',
                  style: BloomNativeTextStyle.body,
                  secondary: true,
                ),
                BloomNativeButton(
                  label: 'Browse Home',
                  style: BloomNativeButtonStyle.prominent,
                  onPressed: () => setState(() => _selectedTab = 'home'),
                ),
              ],
            )
          else
            for (final story in saved) _buildArticleRow(story),
        ],
      ),
    );
  }

  BloomNativeNode _buildVideoTab() {
    final clip = _videoClips[_selectedVideoIndex];
    return BloomNativeNavigation(
      title: 'Pulse Video',
      subtitle: 'Pooled + Cached ExoPlayer (${_playbackState.toUpperCase()})',
      child: BloomNativeForm(
        children: [
          BloomNativeVideo(
            key: 'video_${clip.id}',
            url: Uri.parse(clip.url),
            autoplay: false,
            showControls: true,
            surfaceMode: 'texture',
            allowsPictureInPicture: true,
            onPlaybackState: (state) {
              if (_playbackState != state) {
                setState(() => _playbackState = state);
              }
            },
          ).frame(expandWidth: true, height: 220).clip(cornerRadius: 24),
          BloomNativeSection(
            title: clip.title,
            footer: clip.subtitle,
            children: [
              BloomNativePicker(
                key: 'clipPicker',
                label: 'Clip',
                options: const ['Swarm Lab', 'Neural Tour'],
                selectedIndex: _selectedVideoIndex,
                style: BloomNativePickerStyle.segmented,
                onSelected: (i) => setState(() => _selectedVideoIndex = i),
              ),
            ],
          ),
        ],
      ),
    );
  }

  BloomNativeNode _buildSearchTab() {
    final q = _searchQuery.trim().toLowerCase();
    final matches = _allStories.where((s) {
      if (q.isEmpty) return true;
      return s.title.toLowerCase().contains(q) ||
          s.author.toLowerCase().contains(q) ||
          s.category.toLowerCase().contains(q);
    }).toList();

    return BloomNativeNavigation(
      title: 'Search PulseHub',
      subtitle: 'Instant client-side + native index',
      child: BloomNativeList(
        key: 'searchList',
        children: [
          BloomNativeTextField(
            key: 'searchField',
            placeholder: 'Search robotics, AI, startups...',
            value: _searchQuery,
            onChanged: (v) => setState(() => _searchQuery = v),
          ),
          for (final story in matches) _buildArticleRow(story),
        ],
      ),
    );
  }

  List<BloomNativeCanvasCommand> _buildArtCommands(
    _PulseStory story, {
    required double size,
  }) {
    final s = size / 248.0;
    if (story.artKind == 'wasp') {
      return [
        // Translucent wings
        BloomNativeCanvasEllipseCommand(
          x: 42 * s,
          y: 44 * s,
          width: 72 * s,
          height: 38 * s,
          fillColor: const Color(0xCCFFFBEB),
        ),
        BloomNativeCanvasEllipseCommand(
          x: 134 * s,
          y: 44 * s,
          width: 72 * s,
          height: 38 * s,
          fillColor: const Color(0xCCFFFBEB),
        ),
        // Body segments
        BloomNativeCanvasEllipseCommand(
          x: 102 * s,
          y: 52 * s,
          width: 44 * s,
          height: 44 * s,
          fillColor: story.accent,
        ),
        BloomNativeCanvasEllipseCommand(
          x: 96 * s,
          y: 92 * s,
          width: 56 * s,
          height: 76 * s,
          fillColor: story.accent,
        ),
        BloomNativeCanvasRectCommand(
          x: 102 * s,
          y: 112 * s,
          width: 44 * s,
          height: 10 * s,
          fillColor: const Color(0xFFFACC15),
        ),
        BloomNativeCanvasRectCommand(
          x: 105 * s,
          y: 132 * s,
          width: 38 * s,
          height: 10 * s,
          fillColor: const Color(0xFFFACC15),
        ),
      ];
    }
    if (story.artKind == 'figure') {
      return [
        BloomNativeCanvasEllipseCommand(
          x: 96 * s,
          y: 54 * s,
          width: 56 * s,
          height: 56 * s,
          fillColor: const Color(0xFFE2EEFA),
        ),
        BloomNativeCanvasEllipseCommand(
          x: 72 * s,
          y: 112 * s,
          width: 104 * s,
          height: 92 * s,
          fillColor: const Color(0xFFD6E6F7),
        ),
        for (var i = 0; i < 4; i++)
          BloomNativeCanvasEllipseCommand(
            x: (60 + i * 24) * s,
            y: (42 + math.sin(i * 1.2) * 14) * s,
            width: 10 * s,
            height: 10 * s,
            fillColor: const Color(0xAAFFFFFF),
          ),
      ];
    }
    // crane / robotics
    return [
      BloomNativeCanvasRectCommand(
        x: 56 * s,
        y: 44 * s,
        width: 12 * s,
        height: 140 * s,
        fillColor: const Color(0xFF475569),
      ),
      BloomNativeCanvasRectCommand(
        x: 42 * s,
        y: 58 * s,
        width: 140 * s,
        height: 12 * s,
        fillColor: story.accent,
      ),
      BloomNativeCanvasRectCommand(
        x: 132 * s,
        y: 70 * s,
        width: 4 * s,
        height: 54 * s,
        fillColor: const Color(0xFFCBD5E1),
      ),
      BloomNativeCanvasRectCommand(
        x: 114 * s,
        y: 122 * s,
        width: 40 * s,
        height: 30 * s,
        fillColor: const Color(0xFF94A3B8),
      ),
    ];
  }
}

extension<T> on T {
  R let<R>(R Function(T) fn) => fn(this);
}
