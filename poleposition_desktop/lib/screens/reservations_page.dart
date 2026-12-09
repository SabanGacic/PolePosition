import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../services/api.dart';
import '../widgets/common.dart';

const _statuses = ['Pending', 'Confirmed', 'Cancelled', 'Completed'];

Color _statusColor(String s) {
  switch (s) {
    case 'Pending':
      return Colors.orange;
    case 'Confirmed':
      return Colors.green;
    case 'Cancelled':
      return Colors.red;
    case 'Completed':
      return Colors.blue;
    default:
      return Colors.grey;
  }
}

class ReservationsPage extends StatefulWidget {
  const ReservationsPage({super.key});

  @override
  State<ReservationsPage> createState() => _ReservationsPageState();
}

class _ReservationsPageState extends State<ReservationsPage> {
  final _search = TextEditingController();
  Timer? _debounce;
  PagedResult<ReservationDto>? _result;
  List<SessionTypeDto> _sessionTypes = [];
  String? _status;
  int? _sessionTypeId;
  DateTime? _from;
  DateTime? _to;
  int _page = 1;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSessionTypes();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadSessionTypes() async {
    try {
      final t = await Api.sessionTypeLookup();
      if (mounted) setState(() => _sessionTypes = t);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Api.reservations(
        page: _page,
        status: _status,
        sessionTypeId: _sessionTypeId,
        search: _search.text.trim(),
        from: _from,
        to: _to,
      );
      if (!mounted) return;
      setState(() => _result = r);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _reload() {
    _page = 1;
    _load();
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _reload);
  }

  Future<void> _approve(ReservationDto r) async {
    final ok = await confirmAction(
      context,
      title: 'Odobravanje rezervacije',
      message: 'Odobriti rezervaciju vozača ${r.driverName} za ${formatDateTime(r.sessionStart)}?',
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

  Future<void> _reject(ReservationDto r) async {
    final done = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RejectDialog(reservation: r),
    );
    if (done == true && mounted) {
      showMessage(context, 'Rezervacija je odbijena, vozač će biti obaviješten.');
      _load();
    }
  }

  Future<void> _cancel(ReservationDto r) async {
    final ok = await confirmAction(
      context,
      title: 'Otkazivanje rezervacije',
      message:
          'Otkazati rezervaciju vozača ${r.driverName} za ${formatDateTime(r.sessionStart)}?'
          '${r.isPaid ? ' Plaćeni iznos bit će vraćen vozaču.' : ''}',
      confirmLabel: 'Da, otkaži',
    );
    if (!ok) return;
    try {
      await Api.cancelReservation(r.id);
      if (!mounted) return;
      showMessage(context, 'Rezervacija je otkazana.');
      _load();
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    }
  }

  void _details(ReservationDto r) {
    showDialog(context: context, builder: (_) => _DetailsDialog(reservation: r));
  }

  @override
  Widget build(BuildContext context) {
    final items = _result?.items ?? [];
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: 260,
                child: TextField(
                  controller: _search,
                  onChanged: _onSearchChanged,
                  decoration: const InputDecoration(
                    labelText: 'Pretraga po vozaču',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              FilterDropdown<String>(
                label: 'Status',
                allLabel: 'Svi statusi',
                value: _status,
                options: _statuses.map((s) => MapEntry(s, statusLabel(s))).toList(),
                onChanged: (v) {
                  _status = v;
                  _reload();
                },
              ),
              FilterDropdown<int>(
                label: 'Tip sesije',
                allLabel: 'Svi tipovi',
                value: _sessionTypeId,
                options: _sessionTypes.map((t) => MapEntry(t.id, t.name)).toList(),
                onChanged: (v) {
                  _sessionTypeId = v;
                  _reload();
                },
              ),
              DatePickerField(
                label: 'Od datuma',
                width: 200,
                value: _from,
                clearable: true,
                onChanged: (d) {
                  setState(() => _from = d);
                  _reload();
                },
              ),
              DatePickerField(
                label: 'Do datuma',
                width: 200,
                value: _to,
                clearable: true,
                onChanged: (d) {
                  setState(() => _to = d);
                  _reload();
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(child: _body(items)),
          if (_result != null)
            PaginationBar(
              page: _result!.page,
              totalPages: _result!.totalPages,
              totalCount: _result!.totalCount,
              onPage: (p) {
                _page = p;
                _load();
              },
            ),
        ],
      ),
    );
  }

  Widget _body(List<ReservationDto> items) {
    if (_loading && _result == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) return Center(child: Text(_error!));
    if (items.isEmpty) return const Center(child: Text('Nema pronađenih rezervacija.'));
    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SizedBox(
        width: double.infinity,
        child: DataTable(
          columnSpacing: 20,
          columns: const [
            DataColumn(label: Text('Vozač')),
            DataColumn(label: Text('Termin')),
            DataColumn(label: Text('Staza / tip')),
            DataColumn(label: Text('Kart')),
            DataColumn(label: Text('Cijena'), numeric: true),
            DataColumn(label: Text('Status')),
            DataColumn(label: Text('Plaćanje')),
            DataColumn(label: Text('Akcije')),
          ],
          rows: items.map(_row).toList(),
        ),
      ),
    );
  }

  DataRow _row(ReservationDto r) {
    final pending = r.status == 'Pending';
    final cancellable = r.status == 'Pending' || r.status == 'Confirmed';
    final color = _statusColor(r.status);
    return DataRow(cells: [
      DataCell(Text(r.driverName)),
      DataCell(Text(formatDateTime(r.sessionStart))),
      DataCell(Text('${r.trackName}\n${r.sessionTypeName}')),
      DataCell(Text(r.kartCode)),
      DataCell(Text(formatMoney(r.totalPrice))),
      DataCell(Chip(
        label: Text(statusLabel(r.status)),
        backgroundColor: color.withValues(alpha: 0.15),
        side: BorderSide(color: color),
      )),
      DataCell(Text(r.isPaid ? 'Plaćeno' : (r.paymentStatus ?? '-'))),
      DataCell(Row(children: [
        IconButton(
          tooltip: 'Detalji',
          icon: const Icon(Icons.info_outline),
          onPressed: () => _details(r),
        ),
        IconButton(
          tooltip: pending
              ? 'Odobri'
              : 'Samo rezervacije na čekanju mogu biti odobrene.',
          icon: const Icon(Icons.check_circle),
          color: Colors.green,
          onPressed: pending ? () => _approve(r) : null,
        ),
        IconButton(
          tooltip: pending
              ? 'Odbij'
              : 'Samo rezervacije na čekanju mogu biti odbijene.',
          icon: const Icon(Icons.cancel),
          color: Colors.red,
          onPressed: pending ? () => _reject(r) : null,
        ),
        IconButton(
          tooltip: cancellable
              ? 'Otkaži'
              : 'Rezervaciju u statusu "${statusLabel(r.status)}" nije moguće otkazati.',
          icon: const Icon(Icons.event_busy),
          onPressed: cancellable ? () => _cancel(r) : null,
        ),
      ])),
    ]);
  }
}

class _RejectDialog extends StatefulWidget {
  final ReservationDto reservation;
  const _RejectDialog({required this.reservation});

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await Api.rejectReservation(widget.reservation.id, _reason.text.trim());
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          const Expanded(child: Text('Odbijanje rezervacije')),
          IconButton(
            tooltip: 'Zatvori',
            icon: const Icon(Icons.close),
            onPressed: _saving ? null : () => Navigator.pop(context, false),
          ),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  'Vozač: ${widget.reservation.driverName}\nTermin: ${formatDateTime(widget.reservation.sessionStart)}'),
              const SizedBox(height: 16),
              TextFormField(
                controller: _reason,
                maxLines: 3,
                decoration: const InputDecoration(
                    labelText: 'Razlog odbijanja', border: OutlineInputBorder()),
                validator: (v) {
                  final s = v?.trim() ?? '';
                  if (s.isEmpty) return 'Unesite razlog odbijanja (najviše 500 znakova).';
                  if (s.length > 500) return 'Razlog može imati najviše 500 znakova.';
                  return null;
                },
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Odustani'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Odbij rezervaciju'),
        ),
      ],
    );
  }
}

class _DetailsDialog extends StatelessWidget {
  final ReservationDto reservation;
  const _DetailsDialog({required this.reservation});

  Widget _row(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Colors.grey.shade700),
          const SizedBox(width: 10),
          SizedBox(
              width: 140,
              child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = reservation;
    final equipment = r.equipment.isEmpty
        ? 'Bez dodatne opreme'
        : r.equipment
            .map((e) => '${e.name} (${formatMoney(e.additionalPrice)})')
            .join('\n');
    return AlertDialog(
      title: Row(
        children: [
          const Expanded(child: Text('Detalji rezervacije')),
          IconButton(
            tooltip: 'Zatvori',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _row(Icons.person, 'Vozač', '${r.driverName}\n${r.driverEmail}'),
              _row(Icons.flag, 'Staza', r.trackName),
              _row(Icons.category, 'Tip sesije', r.sessionTypeName),
              _row(Icons.schedule, 'Termin',
                  '${formatDateTime(r.sessionStart)} - ${formatTime(r.sessionEnd)}'),
              _row(Icons.sports_motorsports, 'Kart', r.kartCode),
              _row(Icons.checkroom, 'Oprema', equipment),
              _row(Icons.payments, 'Ukupna cijena', formatMoney(r.totalPrice)),
              _row(Icons.credit_card, 'Plaćanje',
                  r.isPaid ? 'Plaćeno' : (r.paymentStatus ?? 'Nije plaćeno')),
              _row(Icons.info, 'Status', statusLabel(r.status)),
              _row(Icons.edit_calendar, 'Kreirano', formatDateTime(r.createdAt)),
              if (r.reviewedByName != null)
                _row(Icons.verified_user, 'Obradio/la',
                    '${r.reviewedByName}${r.reviewedAt != null ? '\n${formatDateTime(r.reviewedAt!)}' : ''}'),
              if (r.rejectionReason != null)
                _row(Icons.comment, 'Razlog odbijanja', r.rejectionReason!),
            ],
          ),
        ),
      ),
    );
  }
}