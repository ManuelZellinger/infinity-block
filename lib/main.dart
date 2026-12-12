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

/// Drei klare Fenster: Home · Spiele · Map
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
        indicatorColor: const Color(0xFF00BCD4).withOpacity(0.2),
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
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Infinity Games',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Home',
                      style: TextStyle(color: Colors.white54, fontSize: 13),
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
          _sectionTitle('Zuletzt gespielt'),
          const SizedBox(height: 10),
          if (s.recentGameIds.isEmpty)
            const Text(
              'Noch nichts gespielt',
              style: TextStyle(color: Colors.white38),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final id in s.recentGameIds.take(6))
                  _chip(id, () => _openGame(context, id)),
              ],
            ),
          const SizedBox(height: 22),
          _sectionTitle('Freunde'),
          const SizedBox(height: 10),
          LiquidGlass(
            isDark: true,
            radius: 18,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Icon(Icons.people_alt_rounded, color: Colors.cyanAccent),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Freunde & Anfragen',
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
          _sectionTitle('Pro'),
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
                        : 'Nur mit Pro · Spiel per Beschreibung',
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

  Widget _chip(String id, VoidCallback onTap) {
    return ActionChip(
      label: Text(_label(id)),
      onPressed: onTap,
      backgroundColor: Colors.white10,
      labelStyle: const TextStyle(color: Colors.white),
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
    _GameInfo('run', 'Infinity Run', 'Runner', Icons.directions_run_rounded,
        Color(0xFF00ACC1), mine: true, popular: 100),
    _GameInfo('block', 'Infinity Block', 'Puzzle', Icons.grid_view_rounded,
        Color(0xFF7C4DFF), mine: true, popular: 95),
    _GameInfo('water', 'Infinity Water', 'Sortieren', Icons.science_rounded,
        Color(0xFF26C6DA), mine: true, popular: 88),
    _GameInfo('fruit', 'Fruit Merge', 'Merge', Icons.filter_vintage_rounded,
        Color(0xFFFF7043), mine: true, popular: 82),
  ];

  // Community-Platzhalter (später Server)
  static const _community = [
    _GameInfo('c1', 'Neon Dash', 'Community', Icons.bolt, Color(0xFFFFC107),
        popular: 40),
    _GameInfo('c2', 'Quiet Maze', 'Community', Icons.grid_4x4, Color(0xFF66BB6A),
        popular: 22),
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
                  'DEINE / OFFIZIELL',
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
                  'WEITERE (Beliebtheit)',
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
            context.read<AppSettings>().markPlayed(g.id);
            _openGame(context, g.id);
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
                        g.subtitle +
                            (g.mine ? '' : ' · ${g.popular} Plays'),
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
    // Demo-Freunde (Wien) – gleiche Daten wie Leaderboard-Map
    const friends = [
      MapFriend(
        id: 'manuelzellinger',
        name: 'Manuel Zellinger',
        handle: 'manuelzellinger',
        score: 12840,
        lat: 48.2082,
        lng: 16.3738,
        color: Color(0xFF00BCD4),
        live: true,
      ),
      MapFriend(
        id: 'nova_fox42',
        name: 'Nova Fox',
        handle: 'nova_fox42',
        score: 128400,
        lat: 48.2105,
        lng: 16.3660,
        color: Color(0xFFFF9800),
        live: true,
      ),
      MapFriend(
        id: 'pixel_knight7',
        name: 'Pixel Knight',
        handle: 'pixel_knight7',
        score: 110200,
        lat: 48.2140,
        lng: 16.3560,
        color: Color(0xFF9C27B0),
      ),
      MapFriend(
        id: 'echo_storm3',
        name: 'Echo Storm',
        handle: 'echo_storm3',
        score: 98500,
        lat: 48.2010,
        lng: 16.3790,
        color: Color(0xFF2196F3),
        live: true,
      ),
    ];

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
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
              'Freunde in der Nähe (Demo)',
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

class _SettingsScreen extends StatelessWidget {
  const _SettingsScreen();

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
          ListTile(
            title: const Text('Name', style: TextStyle(color: Colors.white70)),
            subtitle: Text(s.playerName,
                style: const TextStyle(color: Colors.white)),
          ),
          ListTile(
            title: const Text('ID', style: TextStyle(color: Colors.white70)),
            subtitle:
                Text(s.playerId, style: const TextStyle(color: Colors.white)),
          ),
          SwitchListTile(
            title: const Text('Pro (Test)', style: TextStyle(color: Colors.white)),
            subtitle: const Text('KI Spiel erstellen freischalten',
                style: TextStyle(color: Colors.white54)),
            value: s.hasPro,
            onChanged: (v) => s.hasPro = v,
          ),
          SwitchListTile(
            title: const Text('Ad free (Test)',
                style: TextStyle(color: Colors.white)),
            value: s.adFree,
            onChanged: (v) => s.adFree = v,
          ),
          const SizedBox(height: 12),
          Text(
            s.hasPro
                ? 'Spielzeit: unbegrenzt'
                : 'Spielzeit: ${s.minutesLeft} Min. übrig (Free)',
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
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen!));
}
