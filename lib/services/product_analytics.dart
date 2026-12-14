import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Analitica de producto, deliberadamente anonima y pequena.
///
/// Siempre conserva contadores en el dispositivo. En produccion puede enviar
/// eventos al backend definido con ANALYTICS_INGEST_URL; nunca envia nombres,
/// correo, publicidad ID ni progreso detallado del jugador.
class ProductAnalytics {
  ProductAnalytics._();

  static final ProductAnalytics instance = ProductAnalytics._();

  static const _storeKey = 'pausabox_analytics_v1';
  static const _installKey = 'pausabox_anonymous_install_v1';
  static const _ingestUrl = String.fromEnvironment('ANALYTICS_INGEST_URL');
  static const _dashboardUrl = String.fromEnvironment(
    'ANALYTICS_DASHBOARD_URL',
  );
  static const _ingestToken = String.fromEnvironment('ANALYTICS_INGEST_TOKEN');
  static const _dashboardToken = String.fromEnvironment(
    'ANALYTICS_DASHBOARD_TOKEN',
  );
  static const ownerPin = String.fromEnvironment('OWNER_DASHBOARD_PIN');

  Future<void> _writes = Future<void>.value();

  bool get remoteCollectionConfigured => _ingestUrl.isNotEmpty;
  bool get remoteDashboardConfigured => _dashboardUrl.isNotEmpty;
  bool get ownerDashboardEnabled => ownerPin.isNotEmpty;

  Future<void> initialize() async {
    await track('app_open');
  }

  Future<void> track(
    String event, {
    String? game,
    Map<String, Object?> values = const {},
  }) {
    final safeEvent = _safeKey(event);
    final safeGame = game == null ? null : _safeKey(game);
    _writes = _writes
        .then((_) async {
          final prefs = await SharedPreferences.getInstance();
          final data = _read(prefs);
          final events = _intMap(data['events']);
          final games = _intMap(data['games']);
          events[safeEvent] = (events[safeEvent] ?? 0) + 1;
          if (safeEvent == 'game_open' && safeGame != null) {
            games[safeGame] = (games[safeGame] ?? 0) + 1;
          }
          data
            ..['events'] = events
            ..['games'] = games
            ..['updatedAt'] = DateTime.now().toUtc().toIso8601String();
          await prefs.setString(_storeKey, jsonEncode(data));
          if (_ingestUrl.isNotEmpty) {
            unawaited(_send(safeEvent, safeGame, values, prefs));
          }
        })
        .catchError((Object error) {
          debugPrint('ANALYTICS STORE ERROR: $error');
        });
    return _writes;
  }

  Future<Map<String, dynamic>> localSnapshot() async {
    await _writes;
    return _read(await SharedPreferences.getInstance());
  }

  Future<Map<String, dynamic>?> remoteSnapshot() async {
    if (_dashboardUrl.isEmpty) return null;
    final response = await http
        .get(
          Uri.parse(_dashboardUrl),
          headers: {
            'accept': 'application/json',
            if (_dashboardToken.isNotEmpty)
              'authorization': 'Bearer $_dashboardToken',
          },
        )
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw StateError('El panel respondio ${response.statusCode}');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Respuesta de metricas invalida');
    }
    return decoded;
  }

  Future<void> _send(
    String event,
    String? game,
    Map<String, Object?> values,
    SharedPreferences prefs,
  ) async {
    try {
      var installId = prefs.getString(_installKey);
      if (installId == null) {
        final random = Random.secure();
        installId = List.generate(
          4,
          (_) => random.nextInt(0x100000000).toRadixString(16).padLeft(8, '0'),
        ).join();
        await prefs.setString(_installKey, installId);
      }
      await http
          .post(
            Uri.parse(_ingestUrl),
            headers: {
              'content-type': 'application/json',
              if (_ingestToken.isNotEmpty)
                'authorization': 'Bearer $_ingestToken',
            },
            body: jsonEncode({
              'event': event,
              if (game != null) 'game': game,
              'installId': installId,
              'occurredAt': DateTime.now().toUtc().toIso8601String(),
              'platform': defaultTargetPlatform.name,
              'values': values.map(
                (key, value) => MapEntry(_safeKey(key), _safeValue(value)),
              ),
            }),
          )
          .timeout(const Duration(seconds: 8));
    } catch (error) {
      debugPrint('ANALYTICS SEND ERROR: $error');
    }
  }

  static Map<String, dynamic> _read(SharedPreferences prefs) {
    try {
      final decoded = jsonDecode(prefs.getString(_storeKey) ?? '{}');
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return <String, dynamic>{
      'events': <String, int>{},
      'games': <String, int>{},
    };
  }

  static Map<String, int> _intMap(Object? value) {
    if (value is! Map) return <String, int>{};
    return value.map(
      (key, count) => MapEntry(key.toString(), (count as num?)?.toInt() ?? 0),
    );
  }

  static String _safeKey(String value) {
    final cleaned = value
        .toLowerCase()
        .replaceAll(RegExp('[^a-z0-9_]+'), '_')
        .replaceAll(RegExp('^_+|_+\$'), '');
    return cleaned.substring(0, min(40, cleaned.length));
  }

  static Object? _safeValue(Object? value) {
    if (value is bool || value is num) return value;
    if (value is String) return value.substring(0, min(60, value.length));
    return null;
  }
}
