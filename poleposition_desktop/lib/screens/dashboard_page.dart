import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../services/api.dart';
import '../widgets/common.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  bool _loading = true;
  String? _error;
  PagedResult<ReservationDto>? _pending;
  int _confirmedCount = 0;
  List<SessionDto> _today = [];
  int _kartCount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final pending = await Api.reservations(status: 'Pending');
      final confirmed = await Api.reservations(status: 'Confirmed');
      final sessions = await Api.sessionsInRange(from: today, to: today);
      final karts = await Api.kartLookup();
      if (!mounted) return;
      setState(() {
        _pending = pending;
        _confirmedCount = confirmed.totalCount;
        _today = sessions.where((s) => s.status != 'Cancelled').toList()
          ..sort((a, b) => a.startTime.compareTo(b.startTime));
        _kartCount = karts.length;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _approve(ReservationDto r) async {
    final ok = await confirmAction(
      context,
      title: 'Odobravanje rezervacije',
      message:
          'Odobriti rezervaciju vozača ${r.driverName} za ${formatDateTime(r.sessionStart)}?',
      confirmLabel: 'Da, odobri',
    );
    if (!ok) return;
    try {
      await Api.approveReservation(r.id);
      if (!mounted) return;
      showMessage(context, 'Rezervacija je odobrena.');
      _load();
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    }
  }

  Widget _stat(IconData icon, Color color, String label, String value) {
    return SizedBox(
      width: 250,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.15),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(value, style: Theme.of(context).textTheme.headlineSmall),
                    Text(label),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _pending == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Pokušaj ponovo')),
          ],
        ),
      );
    }
    final pending = _pending!;
    final booked = _today.where((s) => s.isBooked).length;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Kontrolna tabla', style: Theme.of(context).textTheme.headlineSmall),
              const Spacer(),
              IconButton(
                tooltip: 'Osvježi',
                icon: const Icon(Icons.refresh),
                onPressed: _loading ? null : _load,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              _stat(Icons.hourglass_top, Colors.orange, 'Rezervacije na čekanju',
                  '${pending.totalCount}'),
              _stat(Icons.check_circle, Colors.green, 'Potvrđene rezervacije',
                  '$_confirmedCount'),
              _stat(Icons.today, Colors.blue, 'Termini danas (rezervisano)',
                  '$booked / ${_today.length}'),
              _stat(Icons.sports_motorsports, Colors.red, 'Kartovi u sistemu',
                  '$_kartCount'),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _pendingCard(pending)),
              const SizedBox(width: 16),
              Expanded(child: _todayCard()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pendingCard(PagedResult<ReservationDto> pending) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Čekaju odobrenje', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (pending.items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('Nema rezervacija na čekanju.')),
              )
            else
              ...pending.items.take(8).map((r) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(r.driverName),
                    subtitle: Text(
                        '${formatDateTime(r.sessionStart)} - ${r.trackName}, ${r.sessionTypeName}'),
                    trailing: IconButton(
                      tooltip: 'Odobri',
                      icon: const Icon(Icons.check_circle, color: Colors.green),
                      onPressed: () => _approve(r),
                    ),
                  )),
            if (pending.totalCount > 8)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                    'I još ${pending.totalCount - 8} na čekanju (modul Rezervacije).'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _todayCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Današnji termini', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (_today.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('Danas nema termina.')),
              )
            else
              ..._today.map((s) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.circle,
                      size: 14,
                      color: s.isBooked ? Colors.red : Colors.green,
                    ),
                    title: Text(
                        '${formatTime(s.startTime)} - ${formatTime(s.endTime)}  ${s.sessionTypeName}'),
                    subtitle: Text('${s.trackName}, kart ${s.kartCode}'),
                    trailing: Text(s.isBooked ? 'Rezervisan' : 'Slobodan'),
                  )),
          ],
        ),
      ),
    );
  }
}