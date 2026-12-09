import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'models/app_settings.dart';
import 'screens/block_puzzle_screen.dart';
import 'screens/fruit_merge_screen.dart';
import 'screens/leaderboard_screen.dart';
import 'screens/pixel_runner_screen.dart';
import 'screens/water_sort_screen.dart';
import 'services/supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Silent backend init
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
      title: 'Infinity Block',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00BCD4),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        fontFamily: 'SF Pro Display',
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF070B16),
      body: Stack(
        children: [
          const _Background(),
          SafeArea(
            child: SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _header(context),
                        const SizedBox(height: 22),
                        _RunCard(
                          onTap: () =>
                              _open(context, const PixelRunnerScreen()),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _GameCard(
                                title: 'INFINITY BLOCK',
                                subtitle: 'Block-Puzzle',
                                icon: Icons.grid_view_rounded,
                                colors: const [
                                  Color(0xFF7C4DFF),
                                  Color(0xFFE040FB)
                                ],
                                onTap: () =>
                                    _open(context, const BlockPuzzleScreen()),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: _GameCard(
                                title: 'INFINITY WATER',
                                subtitle: 'Water Sort',
                                icon: Icons.science_rounded,
                                colors: const [
                                  Color(0xFF00ACC1),
                                  Color(0xFF26C6DA)
                                ],
                                onTap: () =>
                                    _open(context, const WaterSortScreen()),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _GameCard(
                                title: 'FRUIT MERGE',
                                subtitle: 'Sammeln & fusionieren',
                                icon: Icons.filter_vintage_rounded,
                                colors: const [
                                  Color(0xFFFF7043),
                                  Color(0xFFFFCA28)
                                ],
                                onTap: () =>
                                    _open(context, const FruitMergeScreen()),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: _GameCard(
                                title: 'LEADERBOARD',
                                subtitle: 'Rangliste & Freunde',
                                icon: Icons.emoji_events_rounded,
                                colors: const [
                                  Color(0xFFFFB300),
                                  Color(0xFFFF6F00)
                                ],
                                onTap: () =>
                                    _open(context, const LeaderboardScreen()),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 26),
                        const Center(
                          child: Text(
                            'INFINITY BLOCK · 4 GAMES · 1 UNIVERSE',
                            style: TextStyle(
                              color: Colors.white24,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF00E5FF), Color(0xFF2979FF)],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF00E5FF).withOpacity(0.4),
                blurRadius: 18,
                spreadRadius: 1,
              ),
            ],
          ),
          child: const Center(
            child: Text(
              '∞',
              style: TextStyle(
                color: Colors.white,
                fontSize: 26,
                height: 1,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Infinity Block',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
              Text(
                'Wähle dein Spiel',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Background extends StatelessWidget {
  const _Background();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B1224), Color(0xFF070B16), Color(0xFF101A33)],
          stops: [0.0, 0.55, 1.0],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -140,
            right: -120,
            child: _glow(const Color(0xFF2979FF), 340),
          ),
          Positioned(
            bottom: -160,
            left: -140,
            child: _glow(const Color(0xFF00BCD4), 380),
          ),
          Positioned(
            top: 420,
            left: -180,
            child: _glow(const Color(0xFF7C4DFF), 300),
          ),
        ],
      ),
    );
  }

  Widget _glow(Color color, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withOpacity(0.18), color.withOpacity(0)],
        ),
      ),
    );
  }
}

class _RunCard extends StatelessWidget {
  final VoidCallback onTap;
  const _RunCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: Container(
          height: 196,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0D47A1), Color(0xFF00838F), Color(0xFF00ACC1)],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF00BCD4).withOpacity(0.28),
                blurRadius: 30,
                offset: const Offset(0, 14),
              ),
            ],
            border: Border.all(color: Colors.white.withOpacity(0.14)),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: CustomPaint(painter: _RailArtPainter()),
                ),
              ),
              Positioned(
                left: 20,
                top: 18,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFD54F),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'SUBWAY STYLE',
                    style: TextStyle(
                      color: Color(0xFF3E2723),
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ),
              const Positioned(
                left: 20,
                bottom: 26,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'INFINITY RUN',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                        shadows: [
                          Shadow(color: Colors.black38, blurRadius: 10),
                        ],
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Züge, Barrieren & Münzen',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: 18,
                bottom: 24,
                child: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.16),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white.withOpacity(0.3)),
                  ),
                  child: const Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
              ),
              const Positioned(
                right: 26,
                top: 22,
                child: Icon(
                  Icons.directions_run_rounded,
                  color: Colors.white24,
                  size: 92,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailArtPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final horizon = size.height * 0.38;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withOpacity(0.14);
    for (final f in [-0.35, -0.12, 0.12, 0.35]) {
      canvas.drawLine(
        Offset(size.width * (0.5 + f * 0.25), size.height),
        Offset(size.width * 0.5 + f * 20, horizon),
        paint,
      );
    }
    for (var i = 1; i < 9; i++) {
      final t = i / 9;
      final y = size.height - t * (size.height - horizon);
      final spread = 0.06 + t * 0.12;
      canvas.drawLine(
        Offset(size.width * (0.5 - spread), y),
        Offset(size.width * (0.5 + spread), y),
        paint,
      );
    }
    canvas.drawCircle(
      Offset(size.width * 0.82, size.height * 0.2),
      size.height * 0.28,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withOpacity(0.12),
            Colors.white.withOpacity(0),
          ],
        ).createShader(Rect.fromCircle(
          center: Offset(size.width * 0.82, size.height * 0.2),
          radius: size.height * 0.28,
        )),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _GameCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback onTap;

  const _GameCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          height: 158,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                colors[0].withOpacity(0.85),
                colors[1].withOpacity(0.55),
              ],
            ),
            border: Border.all(color: Colors.white.withOpacity(0.16)),
            boxShadow: [
              BoxShadow(
                color: colors[0].withOpacity(0.25),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withOpacity(0.16)),
                ),
                child: Icon(icon, color: Colors.white, size: 26),
              ),
              const Spacer(),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.75),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
