# Infinity Games – eigener Server

Alles (Ranking, Freunde, Scores, KI) läuft hier – **ohne Supabase**.

## Überblick

```
App  →  http(s)://DEIN-SERVER:8080/api/...   Ranking, Freunde, Scores
App  →  http(s)://DEIN-SERVER:11434           Ollama / Qwen 7B  (oder Proxy)
```

## 1. Ollama + Qwen

```bash
curl -fsSL https://ollama.com/install.sh | sh
ollama pull qwen2.5:7b
export OLLAMA_HOST=0.0.0.0:11434
ollama serve
```

## 2. Minimales API (Node-Beispiel)

Datei `server.js` auf dem VPS:

```js
const http = require('http');
const scores = []; // später SQLite/Postgres

const server = http.createServer(async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
  if (req.method === 'OPTIONS') { res.writeHead(204); res.end(); return; }

  const url = new URL(req.url, 'http://localhost');

  if (url.pathname === '/api/health') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ ok: true }));
    return;
  }

  if (url.pathname === '/api/leaderboard') {
    const sorted = [...scores].sort((a, b) => b.score - a.score).slice(0, 50);
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify(sorted.length ? sorted : [
      { name: 'Manuel Zellinger (Creator)', id: '@manuelzellinger', score: 12840, is_creator: true, live: true }
    ]));
    return;
  }

  if (url.pathname === '/api/score' && req.method === 'POST') {
    let body = '';
    req.on('data', c => body += c);
    req.on('end', () => {
      try {
        const j = JSON.parse(body);
        scores.push({
          name: j.name || 'Player',
          id: j.player_id || 'unknown',
          score: Number(j.score) || 0,
          game_id: j.game_id || '',
          live: true,
        });
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({ ok: true }));
      } catch {
        res.writeHead(400); res.end('bad json');
      }
    });
    return;
  }

  if (url.pathname === '/api/friends') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify([]));
    return;
  }

  res.writeHead(404); res.end('not found');
});

server.listen(8080, '0.0.0.0', () => console.log('API on :8080'));
```

Start:

```bash
node server.js
```

## 3. App verbinden

In Flutter:

```dart
GameServer.baseUrl = 'http://DEINE-IP:8080';
AiServer.baseUrl = 'http://DEINE-IP:11434'; // Ollama
```

## 4. Später

- HTTPS (Nginx + Let's Encrypt)
- SQLite oder Postgres statt RAM-Liste
- API-Key im Header
- Firewall: nur nötige Ports
