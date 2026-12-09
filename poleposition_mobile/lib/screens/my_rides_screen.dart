import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../services/api.dart';

class MyRidesScreen extends StatefulWidget {
  const MyRidesScreen({super.key});

  @override
  State<MyRidesScreen> createState() => _MyRidesScreenState();
}

class _MyRidesScreenState extends State<MyRidesScreen> {
  MyStatsDto? _stats;
  final List<LapResultDto> _items = [];
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  String? _track;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Future.wait([Api.myStats(), Api.myLapResults(page: 1)]);
      final stats = r[0] as MyStatsDto;
      final results = r[1] as PagedResult<LapResultDto>;
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _items
          ..clear()
          ..addAll(results.items);
        _page = 1;
        _hasMore = results.hasMore;
        final tracks = stats.progress.map((p) => p.trackName).toSet();
        if (_track == null || !tracks.contains(_track)) {
          _track = tracks.isEmpty ? null : tracks.first;
        }
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    setState(() => _loadingMore = true);
    try {
      final r = await Api.myLapResults(page: _page + 1);
      if (!mounted) return;
      setState(() {
        _page++;
        _items.addAll(r.items);
        _hasMore = r.hasMore;
      });
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _stats == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!),
          TextButton(onPressed: _loadAll, child: const Text('Pokušaj ponovo')),
        ]),
      );
    }
    final stats = _stats!;
    if (stats.totalResults == 0 && _items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadAll,
        child: ListView(children: const [
          SizedBox(height: 200),
          Center(child: Text('Još nemate zabilježenih vožnji.')),
        ]),
      );
    }
    final title = Theme.of(context).textTheme.titleMedium;
    final progress = (stats.progress.where((p) => p.trackName == _track).toList()
      ..sort((a, b) => a.date.compareTo(b.date)));
    final tracks = stats.progress.map((p) => p.trackName).toSet().toList();

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Row(children: [
            Expanded(
                child: _summary(Icons.flag, 'Ukupno vožnji', '${stats.totalResults}')),
            const SizedBox(width: 8),
            Expanded(
                child: _summary(Icons.timer, 'Prosječan krug',
                    stats.averageLapMs > 0 ? formatLap(stats.averageLapMs) : '-')),
          ]),
          const SizedBox(height: 16),
          Text('Najbolji krugovi po stazi', style: title),
          const SizedBox(height: 4),
          if (stats.bestLaps.isEmpty)
            const Padding(
                padding: EdgeInsets.all(8), child: Text('Nema zabilježenih krugova.'))
          else
            ...stats.bestLaps.map((b) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.emoji_events, color: Colors.amber),
                    title: Text(b.trackName),
                    subtitle: Text(formatDate(b.date)),
                    trailing: Text(b.bestLapText,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                )),
          const SizedBox(height: 16),
          Text('Napredak kroz sesije', style: title),
          if (tracks.length > 1)
            Wrap(
              spacing: 8,
              children: tracks
                  .map((t) => ChoiceChip(
                        label: Text(t),
                        selected: t == _track,
                        onSelected: (_) => setState(() => _track = t),
                      ))
                  .toList(),
            ),
          const SizedBox(height: 8),
          if (progress.length < 2)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('Za grafikon su potrebne najmanje dvije vožnje na istoj stazi.'),
            )
          else ...[
            SizedBox(
              height: 190,
              child: CustomPaint(
                size: Size.infinite,
                painter: _ProgressChart(
                  points: progress,
                  lineColor: Theme.of(context).colorScheme.primary,
                  textColor: Colors.black87,
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text('Brže vrijeme je više na grafikonu.',
                  style: TextStyle(fontSize: 12, color: Colors.black54)),
            ),
          ],
          const SizedBox(height: 16),
          Text('Historija vožnji', style: title),
          const SizedBox(height: 4),
          ..._items.map((r) => Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: r.position == 1
                        ? Colors.amber
                        : Theme.of(context).colorScheme.secondaryContainer,
                    child: Text('${r.position}.'),
                  ),
                  title: Text(r.trackName),
                  subtitle: Text(formatDateTime(r.sessionStart)),
                  trailing: Text(r.lapTimeText,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              )),
          if (_hasMore)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Center(
                child: _loadingMore
                    ? const CircularProgressIndicator()
                    : OutlinedButton(
                        onPressed: _loadMore, child: const Text('Učitaj još')),
              ),
            ),
        ],
      ),
    );
  }

  Widget _summary(IconData icon, String label, String value) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Icon(icon),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value, style: Theme.of(context).textTheme.titleLarge),
              Text(label, style: const TextStyle(fontSize: 12)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _ProgressChart extends CustomPainter {
  final List<ProgressPointDto> points;
  final Color lineColor;
  final Color textColor;

  _ProgressChart({
    required this.points,
    required this.lineColor,
    required this.textColor,
  });

  void _text(Canvas canvas, String s, Offset o, {bool alignRight = false}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontSize: 11, color: textColor)),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.drawPaint(Paint()..color = const Color(0x00000000));
    tp.paint(canvas, alignRight ? Offset(o.dx - tp.width, o.dy) : o);
  }

  @override
  void paint(Canvas canvas, Size size) {
    const left = 58.0, right = 12.0, top = 12.0, bottom = 24.0;
    final w = size.width - left - right;
    final h = size.height - top - bottom;

    var minV = points.map((p) => p.lapTimeMs).reduce(math.min).toDouble();
    var maxV = points.map((p) => p.lapTimeMs).reduce(math.max).toDouble();
    if (maxV - minV < 1000) {
      minV -= 500;
      maxV += 500;
    }

    double dx(int i) => left + w * i / (points.length - 1);
    double dy(num v) => top + h * (v - minV) / (maxV - minV);

    final grid = Paint()
      ..color = Colors.black12
      ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final v = minV + (maxV - minV) * i / 2;
      final y = dy(v);
      canvas.drawLine(Offset(left, y), Offset(size.width - right, y), grid);
      _text(canvas, formatLap(v.round()), Offset(left - 6, y - 7), alignRight: true);
    }

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final o = Offset(dx(i), dy(points[i].lapTimeMs));
      if (i == 0) {
        path.moveTo(o.dx, o.dy);
      } else {
        path.lineTo(o.dx, o.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    final dot = Paint()..color = lineColor;
    for (var i = 0; i < points.length; i++) {
      canvas.drawCircle(Offset(dx(i), dy(points[i].lapTimeMs)), 4, dot);
    }

    final y = size.height - bottom + 6;
    _text(canvas, formatDate(points.first.date), Offset(left, y));
    _text(canvas, formatDate(points.last.date), Offset(size.width - right, y),
        alignRight: true);
  }

  @override
  bool shouldRepaint(covariant _ProgressChart old) =>
      old.points != points || old.lineColor != lineColor;
}