import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'models/app_settings.dart';
import 'screens/block_puzzle_screen.dart';
import 'screens/fruit_merge_screen.dart';
import 'screens/leaderboard_screen.dart';
import 'screens/pixel_runner_screen.dart';
import 'screens/pro_create_screen.dart';
import 'screens/water_sort_screen.dart';
import 'services/supabase_service.dart';
import 'widgets/friends_map.dart';
import 'widgets/liquid_glass.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await SupabaseService.initialize();
  } catch (_) {}
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppSettings(),
      child: const InfinityBlockApp(),
    ),
  );
}

class InfinityBlockApp extends StatelessWidget {
  const InfinityBlockApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Infinity Games',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00BCD4),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF0B0F18),
      ),
      home: const MainShell(),
    );
  }
}

/// Home · Spiele · Map
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0F18),
      body: IndexedStack(
        index: _tab,
        children: const [
          _HomeTab(),
          _GamesTab(),
          _MapTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        height: 64,
        backgroundColor: const Color(0xFF121826),
        indicatorColor: const Color(0xFF00BCD4).withOpacity(0.22),
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.sports_esports_outlined),
            selectedIcon: Icon(Icons.sports_esports_rounded),
            label: 'Spiele',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map_rounded),
            label: 'Map',
          ),
        ],
      ),
    );
  }
}

// ─── Home ───────────────────────────────────────────────────────────────────

class _HomeTab extends StatelessWidget {
  const _HomeTab();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSettings>();
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Infinity Games',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.hasPro
                          ? 'Pro aktiv · unbegrenzte Spielzeit'
                          : 'Free · noch ${s.minutesLeft} Min.',
                      style: const TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Einstellungen',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const _SettingsScreen()),
                ),
                icon: const Icon(Icons.settings_rounded, color: Colors.white70),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _sectionTitle('Schnellstart'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _quickPlay(
                  context,
                  'Block',
                  Icons.grid_view_rounded,
                  const Color(0xFF7C4DFF),
                  'block',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _quickPlay(
                  context,
                  'Run',
                  Icons.directions_run_rounded,
                  const Color(0xFF00ACC1),
                  'run',
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          _sectionTitle('Zuletzt gespielt'),
          const SizedBox(height: 10),
          if (s.recentGameIds.isEmpty)
            const Text(
              'Noch nichts gespielt – starte unter Spiele',
              style: TextStyle(color: Colors.white38),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final id in s.recentGameIds.take(6))
                  ActionChip(
                    label: Text(_label(id)),
                    onPressed: () => _openGame(context, id),
                    backgroundColor: Colors.white10,
                    labelStyle: const TextStyle(color: Colors.white),
                  ),
              ],
            ),
          const SizedBox(height: 22),
          _sectionTitle('Freunde & Rangliste'),
          const SizedBox(height: 10),
          LiquidGlass(
            isDark: true,
            radius: 18,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Icon(Icons.emoji_events_rounded, color: Color(0xFFFFD54F)),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Infinity Rangliste & Freunde',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const LeaderboardScreen()),
                  ),
                  child: const Text('Öffnen'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          _sectionTitle('Pro & KI'),
          const SizedBox(height: 10),
          LiquidGlass(
            isDark: true,
            radius: 18,
            tint: const Color(0xFF7C4DFF),
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Icon(Icons.auto_awesome, color: Color(0xFFE040FB)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    s.hasPro
                        ? 'KI: Spiel erstellen & Chat'
                        : 'Mit Pro oder Creator-Code freischalten',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ProCreateScreen()),
                  ),
                  child: Text(s.hasPro ? 'Start' : 'Info'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String t) => Text(
        t.toUpperCase(),
        style: const TextStyle(
          color: Colors.white54,
          fontSize: 11,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.6,
        ),
      );

  Widget _quickPlay(
    BuildContext context,
    String label,
    IconData icon,
    Color color,
    String id,
  ) {
    return Material(
      color: color.withOpacity(0.2),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openGame(context, id),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Column(
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 6),
              Text(label,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Spiele ─────────────────────────────────────────────────────────────────

class _GamesTab extends StatefulWidget {
  const _GamesTab();

  @override
  State<_GamesTab> createState() => _GamesTabState();
}

class _GamesTabState extends State<_GamesTab> {
  final _search = TextEditingController();
  String _q = '';

  static const _official = [
    _GameInfo('block', 'Infinity Block', 'Puzzle · Block Blast Style',
        Icons.grid_view_rounded, Color(0xFF7C4DFF),
        mine: true, popular: 100),
    _GameInfo('run', 'Infinity Run', 'Runner · 3 Spuren',
        Icons.directions_run_rounded, Color(0xFF00ACC1),
        mine: true, popular: 96),
    _GameInfo('water', 'Infinity Water', 'Sortieren',
        Icons.science_rounded, Color(0xFF26C6DA),
        mine: true, popular: 88),
    _GameInfo('fruit', 'Fruit Merge', 'Merge',
        Icons.filter_vintage_rounded, Color(0xFFFF7043),
        mine: true, popular: 82),
  ];

  static const _community = [
    _GameInfo('c1', 'Neon Dash', 'Community', Icons.bolt, Color(0xFFFFC107),
        popular: 40),
    _GameInfo('c2', 'Quiet Maze', 'Community', Icons.grid_4x4,
        Color(0xFF66BB6A), popular: 22),
  ];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSettings>();
    final q = _q.toLowerCase();
    final mine = _official
        .where((g) => q.isEmpty || g.title.toLowerCase().contains(q))
        .toList();
    final others = List<_GameInfo>.from(_community)
      ..sort((a, b) => b.popular.compareTo(a.popular));
    final filteredOthers = others
        .where((g) => q.isEmpty || g.title.toLowerCase().contains(q))
        .toList();

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Spiele',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                if (s.hasPro)
                  IconButton(
                    tooltip: 'KI erstellen',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const ProCreateScreen()),
                    ),
                    icon: const Icon(Icons.add_circle_outline,
                        color: Color(0xFFE040FB)),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: LiquidGlass(
              isDark: true,
              radius: 22,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: TextField(
                controller: _search,
                onChanged: (v) => setState(() => _q = v),
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Suchen…',
                  hintStyle: TextStyle(color: Colors.white38),
                  icon: Icon(Icons.search, color: Colors.white54),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: [
                const Text(
                  'OFFIZIELL',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                for (final g in mine) _gameTile(context, g),
                const SizedBox(height: 18),
                const Text(
                  'WEITERE',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                for (final g in filteredOthers) _gameTile(context, g),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _gameTile(BuildContext context, _GameInfo g) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            if (g.mine) {
              context.read<AppSettings>().markPlayed(g.id);
              _openGame(context, g.id);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Community-Spiel – Demo'),
                ),
              );
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: g.color.withOpacity(0.25),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(g.icon, color: g.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        g.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        g.subtitle,
                        style: const TextStyle(
                            color: Colors.white54, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white38),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Map ────────────────────────────────────────────────────────────────────

class _MapTab extends StatelessWidget {
  const _MapTab();

  @override
  Widget build(BuildContext context) {
    // Demo-Pins um Linz / Oberösterreich
    const friends = [
      MapFriend(
        id: 'manuelzellinger',
        name: 'Manuel Zellinger',
        handle: 'manuelzellinger',
        score: 12840,
        lat: 48.3069,
        lng: 14.2858,
        color: Color(0xFF00BCD4),
        live: true,
      ),
      MapFriend(
        id: 'nova_fox42',
        name: 'Nova Fox',
        handle: 'nova_fox42',
        score: 9800,
        lat: 48.3120,
        lng: 14.2900,
        color: Color(0xFFFF9800),
        live: true,
      ),
      MapFriend(
        id: 'pixel_knight7',
        name: 'Pixel Knight',
        handle: 'pixel_knight7',
        score: 7600,
        lat: 48.3000,
        lng: 14.2700,
        color: Color(0xFF9C27B0),
      ),
      MapFriend(
        id: 'echo_storm3',
        name: 'Echo Storm',
        handle: 'echo_storm3',
        score: 5400,
        lat: 48.3200,
        lng: 14.3000,
        color: Color(0xFF2196F3),
        live: true,
      ),
    ];

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Text(
              'Map',
              style: TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Apple Maps · Freunde in der Nähe',
              style: TextStyle(color: Colors.white54, fontSize: 13),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: FriendsMap(friends: friends, isDark: true),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Settings ───────────────────────────────────────────────────────────────

class _SettingsScreen extends StatefulWidget {
  const _SettingsScreen();

  @override
  State<_SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<_SettingsScreen> {
  final _codeCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  String? _codeMsg;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppSettings>();
    _nameCtrl.text = s.playerName;
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSettings>();
    return Scaffold(
      backgroundColor: const Color(0xFF0B0F18),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Einstellungen'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('PROFIL',
              style: TextStyle(
                  color: Colors.white54,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4)),
          const SizedBox(height: 10),
          LiquidGlass(
            isDark: true,
            radius: 16,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: TextField(
              controller: _nameCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                border: InputBorder.none,
                labelText: 'Name',
                labelStyle: TextStyle(color: Colors.white54),
              ),
              onSubmitted: (v) => s.playerName = v.trim().isEmpty ? 'Player' : v.trim(),
            ),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('ID', style: TextStyle(color: Colors.white70)),
            subtitle:
                Text(s.playerId, style: const TextStyle(color: Colors.white)),
          ),
          const SizedBox(height: 16),
          const Text('CREATOR CODE',
              style: TextStyle(
                  color: Colors.white54,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4)),
          const SizedBox(height: 10),
          LiquidGlass(
            isDark: true,
            radius: 16,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: TextField(
              controller: _codeCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                border: InputBorder.none,
                hintText: 'Creator Code eingeben',
                hintStyle: TextStyle(color: Colors.white38),
              ),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () {
              final ok = s.applyCreatorCode(_codeCtrl.text);
              setState(() {
                _codeMsg = ok
                    ? 'Code akzeptiert – Pro freigeschaltet'
                    : 'Ungültiger Code';
              });
              if (ok) {
                _nameCtrl.text = s.playerName;
                _codeCtrl.clear();
              }
            },
            child: const Text('Einlösen'),
          ),
          if (_codeMsg != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _codeMsg!,
                style: TextStyle(
                  color: _codeMsg!.startsWith('Ungültig')
                      ? Colors.redAccent
                      : Colors.greenAccent,
                ),
              ),
            ),
          const SizedBox(height: 20),
          const Text('ABO (TEST)',
              style: TextStyle(
                  color: Colors.white54,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Pro', style: TextStyle(color: Colors.white)),
            subtitle: const Text('Unbegrenzt + KI',
                style: TextStyle(color: Colors.white54)),
            value: s.hasPro,
            onChanged: (v) {
              if (!s.isCreator && !s.viaCreatorCode) s.hasPro = v;
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ad free', style: TextStyle(color: Colors.white)),
            value: s.adFree,
            onChanged: (v) => s.adFree = v,
          ),
          const SizedBox(height: 12),
          Text(
            s.hasPro
                ? 'Spielzeit: unbegrenzt'
                : 'Spielzeit Free: ${s.minutesLeft} Min. übrig',
            style: const TextStyle(color: Colors.white54),
          ),
        ],
      ),
    );
  }
}

// ─── helpers ────────────────────────────────────────────────────────────────

class _GameInfo {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool mine;
  final int popular;
  const _GameInfo(
    this.id,
    this.title,
    this.subtitle,
    this.icon,
    this.color, {
    this.mine = false,
    this.popular = 0,
  });
}

String _label(String id) {
  switch (id) {
    case 'run':
      return 'Run';
    case 'block':
      return 'Block';
    case 'water':
      return 'Water';
    case 'fruit':
      return 'Fruit';
    default:
      return id;
  }
}

void _openGame(BuildContext context, String id) {
  final s = context.read<AppSettings>();
  s.startSessionIfNeeded();
  if (!s.canPlay) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Free-Spielzeit vorbei (30 Min). Pro oder Creator-Code freischalten.',
        ),
      ),
    );
    return;
  }
  Widget? screen;
  switch (id) {
    case 'run':
      screen = const PixelRunnerScreen();
      break;
    case 'block':
      screen = const BlockPuzzleScreen();
      break;
    case 'water':
      screen = const WaterSortScreen();
      break;
    case 'fruit':
      screen = const FruitMergeScreen();
      break;
  }
  if (screen == null) return;
  s.markPlayed(id);
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen!));
}
