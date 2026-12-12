import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_settings.dart';
import '../services/ai_server.dart';
import '../widgets/liquid_glass.dart';

/// Pro-Funktion: Beschreibung → Spielidee + Chat (gleiche KI).
class ProCreateScreen extends StatefulWidget {
  const ProCreateScreen({super.key});

  @override
  State<ProCreateScreen> createState() => _ProCreateScreenState();
}

class _ProCreateScreenState extends State<ProCreateScreen> {
  final _desc = TextEditingController();
  final _chat = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <_Msg>[];
  bool _busy = false;
  String? _lastIdea;
  bool? _serverOk;

  @override
  void initState() {
    super.initState();
    _checkServer();
  }

  Future<void> _checkServer() async {
    final ok = await AiServer.ping();
    if (mounted) setState(() => _serverOk = ok);
  }

  @override
  void dispose() {
    _desc.dispose();
    _chat.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final text = _desc.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() => _busy = true);
    final idea = await AiServer.createGameIdea(text);
    if (!mounted) return;
    setState(() {
      _lastIdea = idea;
      _messages.add(_Msg(true, text));
      _messages.add(_Msg(false, idea));
      _busy = false;
    });
    _jump();
  }

  Future<void> _sendChat() async {
    final text = _chat.text.trim();
    if (text.isEmpty || _busy) return;
    _chat.clear();
    setState(() {
      _busy = true;
      _messages.add(_Msg(true, text));
    });
    _jump();
    final reply = await AiServer.chat(
      text,
      system: _lastIdea == null
          ? null
          : 'Du bist die Infinity-Games-KI. Letzte Spielidee:\n$_lastIdea',
    );
    if (!mounted) return;
    setState(() {
      _messages.add(_Msg(false, reply));
      _busy = false;
    });
    _jump();
  }

  void _jump() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSettings>();
    final isDark = true;

    if (!s.hasPro) {
      return Scaffold(
        backgroundColor: const Color(0xFF0B0F18),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Pro · Spiel erstellen'),
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Spiel erstellen mit KI ist nur mit Infinity Block Plus (Pro) verfügbar.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 16),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0B0F18),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Pro · Spiel erstellen'),
        actions: [
          IconButton(
            tooltip: 'Server prüfen',
            onPressed: _checkServer,
            icon: Icon(
              _serverOk == true
                  ? Icons.cloud_done_rounded
                  : Icons.cloud_off_rounded,
              color: _serverOk == true
                  ? const Color(0xFF30D158)
                  : Colors.white38,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: LiquidGlass(
              isDark: isDark,
              radius: 18,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Beschreibung',
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _desc,
                    maxLines: 3,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      hintText: 'z.B. Puzzle mit fallenden Früchten…',
                      hintStyle: TextStyle(color: Colors.white38),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed: _busy ? null : _create,
                      child: Text(_busy ? '…' : 'Erstellen'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: _messages.length,
              itemBuilder: (_, i) {
                final m = _messages[i];
                return Align(
                  alignment:
                      m.mine ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.sizeOf(context).width * 0.85,
                    ),
                    decoration: BoxDecoration(
                      color: m.mine
                          ? const Color(0xFF1565C0)
                          : Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      m.text,
                      style: const TextStyle(color: Colors.white, height: 1.35),
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: LiquidGlass(
                isDark: isDark,
                radius: 22,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _chat,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          hintText: 'Chat mit der KI…',
                          hintStyle: TextStyle(color: Colors.white38),
                        ),
                        onSubmitted: (_) => _sendChat(),
                      ),
                    ),
                    IconButton(
                      onPressed: _busy ? null : _sendChat,
                      icon: const Icon(Icons.send_rounded, color: Colors.cyanAccent),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Msg {
  final bool mine;
  final String text;
  _Msg(this.mine, this.text);
}
