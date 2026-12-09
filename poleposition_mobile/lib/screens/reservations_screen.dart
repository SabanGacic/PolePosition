import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../services/api.dart';

class ReservationsScreen extends StatefulWidget {
  const ReservationsScreen({super.key});

  @override
  State<ReservationsScreen> createState() => _ReservationsScreenState();
}

class _ReservationsScreenState extends State<ReservationsScreen> {
  final List<ReservationDto> _items = [];
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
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
      final r = await Api.reservations(page: _page);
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

  Future<void> _cancel(ReservationDto r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Otkazivanje'),
        content: const Text('Da li ste sigurni da želite otkazati rezervaciju?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Ne')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Da')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.cancelReservation(r.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Rezervacija otkazana.')));
      _load(reset: true);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'Confirmed':
        return Colors.green;
      case 'Cancelled':
        return Colors.red;
      case 'Completed':
        return Colors.blueGrey;
      default:
        return Colors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(_error!),
        TextButton(onPressed: () => _load(reset: true), child: const Text('Pokušaj ponovo')),
      ]));
    }
    if (_items.isEmpty && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_items.isEmpty) {
      return const Center(child: Text('Nemate rezervacija.'));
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
          final r = _items[i];
          final canCancel = r.status == 'Pending' || r.status == 'Confirmed';
          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                          child: Text('${r.sessionTypeName} - ${r.trackName}',
                              style: Theme.of(context).textTheme.titleMedium)),
                      Chip(
                        label: Text(statusLabel(r.status),
                            style: const TextStyle(color: Colors.white)),
                        backgroundColor: _statusColor(r.status),
                      ),
                    ],
                  ),
                  Text(formatDateTime(r.sessionStart)),
                  Text('Kart: ${r.kartCode}'),
                  if (r.equipment.isNotEmpty) Text('Oprema: ${r.equipment.join(', ')}'),
                  Text('Ukupno: ${formatMoney(r.totalPrice)}'),
                  Text(r.isPaid ? 'Plaćeno' : 'Neplaćeno'),
                  if (r.status == 'Cancelled' && r.rejectionReason != null)
                    Text('Razlog: ${r.rejectionReason}',
                        style: const TextStyle(color: Colors.red)),
                  if (canCancel)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                          onPressed: () => _cancel(r), child: const Text('Otkaži')),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}