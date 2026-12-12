import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lokale Spieler-Einstellungen + Pro / Session.
class AppSettings extends ChangeNotifier {
  String _playerId = '';
  String _playerName = 'Player';
  bool _isCreator = false;
  bool _hasPro = false;
  bool _adFree = false;
  DateTime? _sessionStart;
  final List<String> _recentGameIds = [];

  static const freeMinutes = 30;

  AppSettings() {
    _load();
  }

  String get playerId => _playerId;
  String get playerName => _playerName;
  bool get isCreator => _isCreator;
  bool get hasPro => _hasPro || _isCreator;
  bool get adFree => _adFree || hasPro;
  List<String> get recentGameIds => List.unmodifiable(_recentGameIds);

  /// Unlimited play with Pro/Creator; otherwise 30 minutes per session.
  bool get canPlay {
    if (hasPro) return true;
    _sessionStart ??= DateTime.now();
    final used = DateTime.now().difference(_sessionStart!).inMinutes;
    return used < freeMinutes;
  }

  int get minutesLeft {
    if (hasPro) return 999;
    _sessionStart ??= DateTime.now();
    final used = DateTime.now().difference(_sessionStart!).inMinutes;
    return (freeMinutes - used).clamp(0, freeMinutes);
  }

  set playerId(String value) {
    if (_playerId == value) return;
    _playerId = value;
    _save();
    notifyListeners();
  }

  set playerName(String value) {
    if (_playerName == value) return;
    _playerName = value;
    _save();
    notifyListeners();
  }

  set isCreator(bool value) {
    if (_isCreator == value) return;
    _isCreator = value;
    _save();
    notifyListeners();
  }

  set hasPro(bool value) {
    if (_hasPro == value) return;
    _hasPro = value;
    _save();
    notifyListeners();
  }

  set adFree(bool value) {
    if (_adFree == value) return;
    _adFree = value;
    _save();
    notifyListeners();
  }

  void markPlayed(String gameId) {
    _recentGameIds.remove(gameId);
    _recentGameIds.insert(0, gameId);
    if (_recentGameIds.length > 12) {
      _recentGameIds.removeRange(12, _recentGameIds.length);
    }
    _save();
    notifyListeners();
  }

  void startSessionIfNeeded() {
    _sessionStart ??= DateTime.now();
  }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _playerId = p.getString('player_id') ?? '';
      _playerName = p.getString('player_name') ?? 'Player';
      _isCreator = p.getBool('is_creator') ?? false;
      _hasPro = p.getBool('has_pro') ?? false;
      _adFree = p.getBool('ad_free') ?? false;
      _recentGameIds
        ..clear()
        ..addAll(p.getStringList('recent_games') ?? []);
      if (_playerId.isEmpty) {
        _playerId = 'player_${DateTime.now().millisecondsSinceEpoch % 100000}';
        await _save();
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('player_id', _playerId);
      await p.setString('player_name', _playerName);
      await p.setBool('is_creator', _isCreator);
      await p.setBool('has_pro', _hasPro);
      await p.setBool('ad_free', _adFree);
      await p.setStringList('recent_games', _recentGameIds);
    } catch (_) {}
  }
}
