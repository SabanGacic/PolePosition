import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../models/models.dart';
import '../services/api.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  List<LookupDto> _tracks = [];
  int? _trackId;
  String _period = 'AllTime';
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  final List<LeaderboardEntryDto> _items = [];
  LeaderboardEntryDto? _me;
  int _page = 1;
  bool _hasMore = false;
  bool _loading = false;
  String? _error;

  static const _monthNames = [
    'Januar', 'Februar', 'Mart', 'April', 'Maj', 'Juni',
    'Juli', 'August', 'Septembar', 'Oktobar', 'Novembar', 'Decembar'
  ];

  @override
  void initState() {
    super.initState();
    Api.tracks().then((t) {
      if (!mounted) return;
      setState(() => _tracks = t);
      if (t.isNotEmpty) {
        _trackId = t.first.id;
        _load(reset: true);
      }
    }).catchError((e) {
      if (mounted) setState(() => _error = e.toString());
    });
  }

  Future<void> _load({bool reset = false}) async {
    if (_trackId == null) return;
    if (reset) {
      _page = 1;
      _items.clear();
      _me = null;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Api.leaderboard(
        trackId: _trackId!,
        period: _period,
        year: _month.year,
        month: _month.month,
        page: _page,
      );
      setState(() {
        _items.addAll(r.entries.items);
        _hasMore = r.entries.hasMore;
        _me = r.me;
      });
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _shiftMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
    _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: DropdownButtonFormField<int>(
            initialValue: _trackId,
            isExpanded: true,
            decoration: const InputDecoration(
                labelText: 'Staza', border: OutlineInputBorder()),
            items: _tracks
                .map((t) => DropdownMenuItem(value: t.id, child: Text(t.name)))
                .toList(),
            onChanged: (v) {
              setState(() => _trackId = v);
              _load(reset: true);
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'AllTime', label: Text('Svih vremena')),
              ButtonSegment(value: 'Month', label: Text('Mjesec')),
            ],
            selected: {_period},
            onSelectionChanged: (s) {
              setState(() => _period = s.first);
              _load(reset: true);
            },
          ),
        ),
        if (_period == 'Month')
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => _shiftMonth(-1)),
              Text('${_monthNames[_month.month - 1]} ${_month.year}',
                  style: Theme.of(context).textTheme.titleMedium),
              IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => _shiftMonth(1)),
            ],
          ),
        Expanded(child: _body()),
        if (_me != null && !_items.any((e) => e.isCurrentUser))
          Card(
            color: Colors.red.shade50,
            margin: const EdgeInsets.all(8),
            child: _tile(_me!),
          ),
      ],
    );
  }

  Widget _tile(LeaderboardEntryDto e) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: e.rank <= 3 ? Colors.red : Colors.grey.shade300,
        foregroundColor: e.rank <= 3 ? Colors.white : Colors.black87,
        child: Text('${e.rank}'),
      ),
      title: Text(e.driverName,
          style: TextStyle(
              fontWeight: e.isCurrentUser ? FontWeight.bold : FontWeight.normal)),
      subtitle: Text('Broj sesija: ${e.resultsCount}'),
      trailing: Text(e.bestLapText,
          style: const TextStyle(fontWeight: FontWeight.bold)),
      tileColor: e.isCurrentUser ? Colors.red.shade50 : null,
    );
  }

  Widget _body() {
    if (_error != null) return Center(child: Text(_error!));
    if (_items.isEmpty && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_items.isEmpty) {
      return const Center(child: Text('Nema rezultata za odabrane filtere.'));
    }
    return RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: ListView.builder(
        itemCount: _items.length + (_hasMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == _items.length) {
            return Padding(
              padding: const EdgeInsets.all(12),
              child: Center(
                child: _loading
                    ? const CircularProgressIndicator()
                    : OutlinedButton(
                        onPressed: () {
                          _page++;
                          _load();
                        },
                        child: const Text('Učitaj još'),
                      ),
              ),
            );
          }
          return _tile(_items[i]);
        },
      ),
    );
  }
}