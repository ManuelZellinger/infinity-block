import 'dart:convert';

import 'package:http/http.dart' as http;

/// Alles läuft über deinen Server:
/// Ranking, Freunde, Scores, optional KI-Proxy.
///
/// Setze [baseUrl] auf z.B. https://api.dein-server.de
/// Lokal zum Testen: http://127.0.0.1:8080
class GameServer {
  static String baseUrl = 'http://127.0.0.1:8080';

  static Uri _u(String path) =>
      Uri.parse('${baseUrl.replaceAll(RegExp(r'/$'), '')}$path');

  static Future<List<RankEntry>> leaderboard({int limit = 50}) async {
    try {
      final res = await http
          .get(_u('/api/leaderboard?limit=$limit'))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return _demoBoard();
      final list = jsonDecode(res.body) as List<dynamic>;
      return list
          .map((e) => RankEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return _demoBoard();
    }
  }

  static Future<void> submitScore({
    required String playerId,
    required String name,
    required String gameId,
    required int score,
  }) async {
    try {
      await http
          .post(
            _u('/api/score'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'player_id': playerId,
              'name': name,
              'game_id': gameId,
              'score': score,
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  static Future<List<FriendEntry>> friends(String playerId) async {
    try {
      final res = await http
          .get(_u('/api/friends?player_id=${Uri.encodeComponent(playerId)}'))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return [];
      final list = jsonDecode(res.body) as List<dynamic>;
      return list
          .map((e) => FriendEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<bool> ping() async {
    try {
      final res =
          await http.get(_u('/api/health')).timeout(const Duration(seconds: 5));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static List<RankEntry> _demoBoard() => const [
        RankEntry(
            name: 'Manuel Zellinger (Creator)',
            id: '@manuelzellinger',
            score: 12840,
            isCreator: true,
            live: true),
        RankEntry(
            name: 'Nova Fox', id: 'nova_fox42', score: 128400, live: true),
        RankEntry(name: 'Pixel Knight', id: 'pixel_knight7', score: 110200),
        RankEntry(
            name: 'Echo Storm', id: 'echo_storm3', score: 98500, live: true),
      ];
}

class RankEntry {
  final String name;
  final String id;
  final int score;
  final bool isCreator;
  final bool live;

  const RankEntry({
    required this.name,
    required this.id,
    required this.score,
    this.isCreator = false,
    this.live = false,
  });

  factory RankEntry.fromJson(Map<String, dynamic> j) => RankEntry(
        name: j['name'] as String? ?? 'Player',
        id: j['id'] as String? ?? j['player_id'] as String? ?? '',
        score: (j['score'] as num?)?.toInt() ?? 0,
        isCreator: j['is_creator'] as bool? ?? false,
        live: j['live'] as bool? ?? false,
      );
}

class FriendEntry {
  final String id;
  final String name;
  final int score;
  final double? lat;
  final double? lng;
  final bool live;

  const FriendEntry({
    required this.id,
    required this.name,
    required this.score,
    this.lat,
    this.lng,
    this.live = false,
  });

  factory FriendEntry.fromJson(Map<String, dynamic> j) => FriendEntry(
        id: j['id'] as String? ?? '',
        name: j['name'] as String? ?? '',
        score: (j['score'] as num?)?.toInt() ?? 0,
        lat: (j['lat'] as num?)?.toDouble(),
        lng: (j['lng'] as num?)?.toDouble(),
        live: j['live'] as bool? ?? false,
      );
}
