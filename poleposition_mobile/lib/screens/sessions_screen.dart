import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../services/api.dart';
import 'session_detail_screen.dart';

class SessionsScreen extends StatefulWidget {
  const SessionsScreen({super.key});

  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  final List<SessionDto> _items = [];
  List<LookupDto> _tracks = [];
  List<LookupDto> _types = [];
  int? _trackId;
  int? _typeId;
  DateTime? _from;
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadFilters();
    _load(reset: true);
  }

  Future<void> _loadFilters() async {
    try {
      final t = await Api.tracks();
      final s = await Api.sessionTypes();
      if (mounted) setState(() {
        _tracks = t;
        _types = s;
      });
    } catch (_) {}
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      _page = 1;
      _items.clear();
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Api.sessions(
          page: _page, trackId: _trackId, sessionTypeId: _typeId, from: _from);
      setState(() {
        _items.addAll(r.items);
        _hasMore = r.hasMore;
      });
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _from ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) {
      setState(() => _from = d);
      _load(reset: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int?>(
                  value: _trackId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'Staza', border: OutlineInputBorder(), isDense: true),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Sve staze')),
                    ..._tracks.map((t) =>
                        DropdownMenuItem(value: t.id, child: Text(t.name))),
                  ],
                  onChanged: (v) {
                    setState(() => _trackId = v);
                    _load(reset: true);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<int?>(
                  value: _typeId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'Tip', border: OutlineInputBorder(), isDense: true),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Svi tipovi')),
                    ..._types.map((t) =>
                        DropdownMenuItem(value: t.id, child: Text(t.name))),
                  ],
                  onChanged: (v) {
                    setState(() => _typeId = v);
                    _load(reset: true);
                  },
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              TextButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today, size: 18),
                label: Text(_from == null
                    ? 'Od datuma'
                    : '${_from!.day}.${_from!.month}.${_from!.year}'),
              ),
              if (_from != null)
                IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    setState(() => _from = null);
                    _load(reset: true);
                  },
                ),
            ],
          ),
        ),
        Expanded(child: _buildList()),
      ],
    );
  }

  Widget _buildList() {
    if (_error != null) {
      return Center(
          child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_error!),
          TextButton(onPressed: () => _load(reset: true), child: const Text('Pokušaj ponovo')),
        ],
      ));
    }
    if (_items.isEmpty && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_items.isEmpty) {
      return const Center(child: Text('Nema dostupnih termina.'));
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
          final s = _items[i];
          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: ListTile(
              title: Text('${s.sessionTypeName} - ${s.trackName}'),
              subtitle: Text(
                  '${formatDateTime(s.startTime)} - ${formatTime(s.endTime)}\nKart: ${s.kartCode}'),
              isThreeLine: true,
              trailing: Text(formatMoney(s.price),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              onTap: () async {
                final booked = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(builder: (_) => SessionDetailScreen(session: s)));
                if (booked == true) _load(reset: true);
              },
            ),
          );
        },
      ),
    );
  }
}