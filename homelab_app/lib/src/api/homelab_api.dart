import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

/// Клиент homelab: чат через OpenAI-совместимый API-сервер Hermes,
/// системные эндпоинты (healthz, status, services) — через system-api.
class HomelabApi {
  HomelabApi(
    this.baseUrl, {
    this.useApiPrefix = false,
    this.apiKey = '',
    this.model = 'hermes-agent',
  });

  final String baseUrl;
  /// true = пути с префиксом /api/ (для подключения через веб-прокси, порт 18079)
  final bool useApiPrefix;
  /// Bearer-ключ OpenAI-совместимого API-сервера Hermes (API_SERVER_KEY).
  final String apiKey;
  /// Имя модели Hermes (профиль или API_SERVER_MODEL_NAME).
  final String model;

  String get _base => baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
  String get _path => useApiPrefix ? '${_base}api/' : _base;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (apiKey.isNotEmpty) 'Authorization': 'Bearer $apiKey',
      };

  Future<bool> healthz() async {
    try {
      final r = await http.get(Uri.parse('${_path}healthz')).timeout(
        const Duration(seconds: 5),
      );
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  String _errorMessage(int status, String body) {
    final isHtml = body.trimLeft().toLowerCase().startsWith('<!doctype') ||
        body.trimLeft().toLowerCase().startsWith('<html');
    final String msg = isHtml
        ? 'HTTP $status: сервер вернул HTML вместо JSON.'
        : (body.length > 300
              ? 'HTTP $status: ${body.substring(0, 300)}…'
              : 'HTTP $status: $body');
    return msg;
  }

  /// POST /v1/chat/completions (OpenAI-совместимо, Hermes) — без стриминга.
  Future<String> chat(List<Map<String, String>> messages) async {
    final r = await http.post(
      Uri.parse('${_path}v1/chat/completions'),
      headers: _headers,
      body: jsonEncode({'model': model, 'messages': messages}),
    );
    if (r.statusCode != 200) {
      throw Exception(_errorMessage(r.statusCode, r.body));
    }
    final data = jsonDecode(r.body) as Map<String, dynamic>;
    final choices = data['choices'] as List? ?? const [];
    String content = '';
    if (choices.isNotEmpty) {
      final first = choices.first as Map?;
      final msg = first?['message'] as Map?;
      content = (msg?['content'] ?? '').toString();
    }
    return content;
  }

  /// POST /v1/chat/completions (stream: true) → SSE OpenAI: choices[0].delta.content
  Stream<String> chatStream(List<Map<String, String>> messages) async* {
    final request =
        http.Request('POST', Uri.parse('${_path}v1/chat/completions'));
    request.headers.addAll(_headers);
    request.body =
        jsonEncode({'model': model, 'messages': messages, 'stream': true});
    final client = http.Client();
    try {
      final response = await client.send(request);
      if (response.statusCode != 200) {
        final body = await response.stream.bytesToString();
        throw Exception(_errorMessage(response.statusCode, body));
      }
      String buffer = '';
      await for (final chunk in response.stream.transform(utf8.decoder)) {
        buffer += chunk;
        int idx;
        while ((idx = buffer.indexOf('\n\n')) >= 0) {
          final part = buffer.substring(0, idx);
          buffer = buffer.substring(idx + 2);
          for (final line in part.split('\n')) {
            final dataIdx = line.indexOf('data: ');
            if (dataIdx < 0) continue;
            final jsonStr = line.substring(dataIdx + 6).trim();
            if (jsonStr.isEmpty || jsonStr == '[DONE]') continue;
            try {
              final data = jsonDecode(jsonStr) as Map<String, dynamic>?;
              if (data == null) continue;
              final choices = data['choices'] as List? ?? const [];
              if (choices.isEmpty) continue;
              final delta = (choices.first as Map?)?['delta'] as Map?;
              final content = delta?['content'];
              if (content != null && content.toString().isNotEmpty) {
                yield content.toString();
              }
            } catch (_) {}
          }
        }
      }
    } finally {
      client.close();
    }
  }

  /// GET /api/v1/system/status → { ok, ts, services: { name: "ok"|"error:..." }, models: { fast, chat } }
  Future<Map<String, dynamic>> getSystemStatus() async {
    final r = await http
        .get(Uri.parse('${_path}v1/system/status'))
        .timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) {
      throw Exception('HTTP ${r.statusCode}: ${r.body}');
    }
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  /// POST /api/v1/system/services with [{ name, url }] → { ok, ts, services: { name: "ok"|"error:..." } }
  Future<Map<String, dynamic>> probeServices(
      List<Map<String, String>> items) async {
    final r = await http
        .post(
          Uri.parse('${_path}v1/system/services'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(items),
        )
        .timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) {
      throw Exception('HTTP ${r.statusCode}: ${r.body}');
    }
    return jsonDecode(r.body) as Map<String, dynamic>;
  }
}
