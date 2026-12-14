import 'package:flutter/material.dart';

import 'pausa_theme.dart';
import 'services/product_analytics.dart';

class AnalyticsDashboardPage extends StatefulWidget {
  const AnalyticsDashboardPage({super.key});

  @override
  State<AnalyticsDashboardPage> createState() => _AnalyticsDashboardPageState();
}

class _AnalyticsDashboardPageState extends State<AnalyticsDashboardPage> {
  Map<String, dynamic>? _data;
  bool _remote = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final service = ProductAnalytics.instance;
      final remote = await service.remoteSnapshot();
      final data = remote ?? await service.localSnapshot();
      if (mounted) {
        setState(() {
          _data = data;
          _remote = remote != null;
        });
      }
    } catch (error) {
      final local = await ProductAnalytics.instance.localSnapshot();
      if (mounted) {
        setState(() {
          _data = local;
          _remote = false;
          _error = '$error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final games = _counts(_data?['games']);
    final events = _counts(_data?['events']);
    final totalPlays = games.fold<int>(0, (sum, item) => sum + item.$2);
    final eventMap = {for (final item in events) item.$1: item.$2};
    final completions = eventMap['game_complete'] ?? 0;
    final interstitials = eventMap['interstitial_shown'] ?? 0;
    final rewarded = eventMap['rewarded_completed'] ?? 0;
    final activeInstalls = (_data?['activeInstalls'] as num?)?.toInt();
    return Scaffold(
      backgroundColor: PausaColors.background,
      appBar: AppBar(
        title: const Text(
          'Indicadores privados',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: _data == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: PausaStyle.panel(color: PausaColors.midnight),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _remote ? 'TODOS LOS USUARIOS' : 'ESTE DISPOSITIVO',
                        style: const TextStyle(
                          color: PausaColors.gold,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '$totalPlays aperturas de juegos',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _remote
                            ? 'Datos anonimos agregados por tu servidor.'
                            : 'Configura ANALYTICS_DASHBOARD_URL para ver el agregado real de la audiencia.',
                        style: const TextStyle(
                          color: Color(0xFFBBC5D8),
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      'No se pudo actualizar el agregado. Mostrando respaldo local.\n$_error',
                      style: const TextStyle(
                        color: Colors.deepOrange,
                        fontSize: 12,
                      ),
                    ),
                  ),
                const SizedBox(height: 22),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    if (activeInstalls != null)
                      _Kpi(label: 'Activos 28 dias', value: '$activeInstalls'),
                    _Kpi(
                      label: 'Finalizacion',
                      value: totalPlays == 0
                          ? '0%'
                          : '${(completions * 100 / totalPlays).round()}%',
                    ),
                    _Kpi(label: 'Intersticiales', value: '$interstitials'),
                    _Kpi(label: 'Recompensados', value: '$rewarded'),
                  ],
                ),
                const SizedBox(height: 22),
                const Text(
                  'Que juega mas la gente',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                if (games.isEmpty)
                  const Text('Aun no hay partidas registradas.'),
                for (var i = 0; i < games.length; i++)
                  _MetricRow(
                    rank: i + 1,
                    label: _label(games[i].$1),
                    value: games[i].$2,
                    ratio: totalPlays == 0 ? 0 : games[i].$2 / totalPlays,
                  ),
                const SizedBox(height: 22),
                const Text(
                  'Embudo y anuncios',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final item in events)
                      Chip(
                        label: Text('${_label(item.$1)}  ${item.$2}'),
                        backgroundColor: Colors.white,
                      ),
                  ],
                ),
              ],
            ),
    );
  }

  static List<(String, int)> _counts(Object? raw) {
    if (raw is! Map) return [];
    final result = raw.entries
        .map((e) => (e.key.toString(), (e.value as num?)?.toInt() ?? 0))
        .toList();
    result.sort((a, b) => b.$2.compareTo(a.$2));
    return result;
  }

  static String _label(String key) => key
      .split('_')
      .map(
        (word) =>
            word.isEmpty ? '' : '${word[0].toUpperCase()}${word.substring(1)}',
      )
      .join(' ');
}

class _Kpi extends StatelessWidget {
  const _Kpi({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    width: 155,
    padding: const EdgeInsets.all(14),
    decoration: PausaStyle.panel(radius: 17),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 3),
        Text(label, style: const TextStyle(color: PausaColors.muted)),
      ],
    ),
  );
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.rank,
    required this.label,
    required this.value,
    required this.ratio,
  });
  final int rank;
  final String label;
  final int value;
  final double ratio;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    padding: const EdgeInsets.all(14),
    decoration: PausaStyle.panel(radius: 17),
    child: Row(
      children: [
        CircleAvatar(
          backgroundColor: PausaColors.lavender,
          foregroundColor: PausaColors.purple,
          child: Text(
            '$rank',
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 7),
              LinearProgressIndicator(
                value: ratio,
                minHeight: 7,
                borderRadius: BorderRadius.circular(8),
                backgroundColor: PausaColors.border,
                color: PausaColors.purple,
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          '$value',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        ),
      ],
    ),
  );
}
