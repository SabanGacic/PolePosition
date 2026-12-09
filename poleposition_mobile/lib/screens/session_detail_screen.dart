import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../services/api.dart';

class SessionDetailScreen extends StatefulWidget {
  final SessionDto session;
  const SessionDetailScreen({super.key, required this.session});

  @override
  State<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<SessionDetailScreen> {
  List<EquipmentTypeDto> _equipment = [];
  final Set<int> _selected = {};
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Api.equipmentTypes().then((e) {
      if (mounted) setState(() {
        _equipment = e;
        _loading = false;
      });
    }).catchError((e) {
      if (mounted) setState(() {
        _error = e.toString();
        _loading = false;
      });
    });
  }

  double get _total =>
      widget.session.price +
      _equipment
          .where((e) => _selected.contains(e.id))
          .fold(0.0, (sum, e) => sum + e.additionalPrice);

  Future<void> _book() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Potvrda rezervacije'),
        content: Text('Rezervisati termin za ${formatMoney(_total)}?'),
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
    setState(() => _saving = true);
    try {
      await Api.createReservation(widget.session.id, _selected.toList());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Rezervacija poslana. Čeka odobrenje.')));
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    return Scaffold(
      appBar: AppBar(title: const Text('Detalji termina')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('${s.sessionTypeName} - ${s.trackName}',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text('Početak: ${formatDateTime(s.startTime)}'),
                Text('Kraj: ${formatDateTime(s.endTime)}'),
                Text('Kart: ${s.kartCode}'),
                if (s.instructorName != null) Text('Instruktor: ${s.instructorName}'),
                Text('Cijena termina: ${formatMoney(s.price)}'),
                const Divider(height: 32),
                Text('Dodatna oprema', style: Theme.of(context).textTheme.titleMedium),
                ..._equipment.map((e) => CheckboxListTile(
                      value: _selected.contains(e.id),
                      title: Text(e.name),
                      subtitle: Text('+ ${formatMoney(e.additionalPrice)}'),
                      onChanged: (v) => setState(() {
                        v == true ? _selected.add(e.id) : _selected.remove(e.id);
                      }),
                    )),
                const Divider(height: 32),
                Text('Ukupno: ${formatMoney(_total)}',
                    style: Theme.of(context).textTheme.titleLarge),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: (_saving || s.isBooked) ? null : _book,
                  child: _saving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(s.isBooked ? 'Termin je zauzet' : 'Rezerviši'),
                ),
              ],
            ),
    );
  }
}