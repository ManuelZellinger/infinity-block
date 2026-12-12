import 'dart:convert';

import 'package:http/http.dart' as http;

/// Anbindung an deinen eigenen Server mit Ollama + Qwen.
///
/// Standard: lokaler Mac-Test über http://127.0.0.1:11434
/// Später: https://dein-server.de  (oder IP) setzen.
class AiServer {
  /// Ollama-API (direkt) oder dein Reverse-Proxy davor.
  static String baseUrl = 'http://127.0.0.1:11434';

  /// Modell auf dem Server (nach ollama pull).
  static String model = 'qwen2.5:7b';

  /// Optional: eigenes Backend z.B. https://api.example.com
  /// Wenn gesetzt, wird POST /v1/chat statt Ollama-direkt genutzt.
  static String? customApiBase;

  static Future<String> chat(String userMessage, {String? system}) async {
    final sys = system ??
        'Du hilfst bei Infinity Games. Antworte kurz, klar, auf Deutsch. '
            'Bei Spielideen: Name, 3 Regeln, Steuerung.';

    try {
      if (customApiBase != null && customApiBase!.isNotEmpty) {
        return await _customChat(sys, userMessage);
      }
      return await _ollamaChat(sys, userMessage);
    } catch (e) {
      return 'Server nicht erreichbar ($e). '
          'Prüfe: Ollama läuft und baseUrl ist richtig.';
    }
  }

  static Future<String> createGameIdea(String description) async {
    final prompt =
        'Erstelle aus dieser Beschreibung ein Minispiel für Infinity Games.\n'
        'Beschreibung: $description\n\n'
        'Antworte genau in diesem Format:\n'
        'NAME: ...\n'
        'TYP: (z.B. Puzzle, Runner, Sortieren)\n'
        'REGELN:\n1. ...\n2. ...\n3. ...\n'
        'STEUERUNG: ...\n'
        'ZIEL: ...';
    return chat(prompt);
  }

  static Future<String> _ollamaChat(String system, String user) async {
    final uri = Uri.parse('$baseUrl/api/chat');
    final res = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'model': model,
            'stream': false,
            'messages': [
              {'role': 'system', 'content': system},
              {'role': 'user', 'content': user},
            ],
          }),
        )
        .timeout(const Duration(seconds: 120));

    if (res.statusCode != 200) {
      return 'Fehler ${res.statusCode}: ${res.body}';
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final msg = data['message'] as Map<String, dynamic>?;
    return (msg?['content'] as String?)?.trim() ??
        (data['response'] as String?)?.trim() ??
        'Keine Antwort';
  }

  static Future<String> _customChat(String system, String user) async {
    final uri = Uri.parse('${customApiBase!.replaceAll(RegExp(r'/$'), '')}/v1/chat');
    final res = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'system': system,
            'message': user,
            'model': model,
          }),
        )
        .timeout(const Duration(seconds: 120));
    if (res.statusCode != 200) {
      return 'Fehler ${res.statusCode}: ${res.body}';
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return (data['reply'] as String?)?.trim() ??
        (data['content'] as String?)?.trim() ??
        'Keine Antwort';
  }

  static Future<bool> ping() async {
    try {
      final uri = Uri.parse('$baseUrl/api/tags');
      final res = await http.get(uri).timeout(const Duration(seconds: 5));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
