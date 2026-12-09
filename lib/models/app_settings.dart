import 'package:flutter/foundation.dart';

/// Lokale Spieler-Einstellungen.
///
/// Wird vom Leaderboard über `context.watch<AppSettings>()` gelesen.
class AppSettings extends ChangeNotifier {
  String _playerId;
  String _playerName;
  bool _isCreator;

  AppSettings({
    String playerId = '',
    String playerName = '',
    bool isCreator = false,
  })  : _playerId = playerId,
        _playerName = playerName,
        _isCreator = isCreator;

  String get playerId => _playerId;
  String get playerName => _playerName;
  bool get isCreator => _isCreator;

  set playerId(String value) {
    if (_playerId == value) return;
    _playerId = value;
    notifyListeners();
  }

  set playerName(String value) {
    if (_playerName == value) return;
    _playerName = value;
    notifyListeners();
  }

  set isCreator(bool value) {
    if (_isCreator == value) return;
    _isCreator = value;
    notifyListeners();
  }
}
