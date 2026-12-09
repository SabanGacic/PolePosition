import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../services/api.dart';
import '../widgets/common.dart';

const _monthNames = [
  'Januar', 'Februar', 'Mart', 'April', 'Maj', 'Juni',
  'Juli', 'August', 'Septembar', 'Oktobar', 'Novembar', 'Decembar'
];
const _weekdays = ['Pon', 'Uto', 'Sri', 'Čet', 'Pet', 'Sub', 'Ned'];

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selected = _day(DateTime.now());
  int? _trackId;
  List<SessionDto> _sessions = [];
  List<TrackDto> _tracks = [];
  List<SessionTypeDto> _types = [];
  List<KartDto> _karts = [];
  bool _loading = true;
  String? _error;

  DateTime get _gridStart {
    final first = DateTime(_month.year, _month.month, 1);
    return DateTime(first.year, first.month, 1 - (first.weekday - 1));
  }

  DateTime _cellDate(int index) {
    final s = _gridStart;
    return DateTime(s.year, s.month, s.day + index);
  }

  @override
  void initState() {
    super.initState();
    _loadLookups();
    _load();
  }

  Future<void> _loadLookups() async {
    try {
      final results = await Future.wait([
        Api.trackLookup(),
        Api.sessionTypeLookup(),
        Api.kartLookup(),
      ]);
      if (!mounted) return;
      setState(() {
        _tracks = results[0] as List<TrackDto>;
        _types = results[1] as List<SessionTypeDto>;
        _karts = results[2] as List<KartDto>;
      });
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
      final s = await Api.sessionsInRange(
        from: _cellDate(0),
        to: _cellDate(41),
        trackId: _trackId,
      );
      if (!mounted) return;
      setState(() => _sessions = s);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<SessionDto> _forDay(DateTime d) =>
      (_sessions.where((s) => _day(s.startTime) == d).toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime)));

  Color? _dayColor(DateTime d) {
    final active = _forDay(d).where((s) => s.status != 'Cancelled').toList();
    if (active.isEmpty) return null;
    final booked = active.where((s) => s.isBooked).length;
    if (booked == 0) return Colors.green;
    if (booked == active.length) return Colors.red;
    return Colors.amber;
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _selected = DateTime(_month.year, _month.month, 1);
    });
    _load();
  }

  void _goToday() {
    final now = DateTime.now();
    setState(() {
      _month = DateTime(now.year, now.month);
      _selected = _day(now);
    });
    _load();
  }

  Future<void> _openForm([SessionDto? session]) async {
    if (_tracks.isEmpty || _types.isEmpty || _karts.isEmpty) {
      showMessage(
          context,
          'Prije dodavanja termina potrebno je imati barem jednu stazu, tip sesije i kart.',
          error: true);
      return;
    }
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SessionFormDialog(
        session: session,
        date: _selected,
        tracks: _tracks,
        types: _types,
        karts: _karts,
      ),
    );
    if (saved == true && mounted) {
      showMessage(context,
          session == null ? 'Termin je uspješno dodan.' : 'Termin je uspješno izmijenjen.');
      _load();
    }
  }

  Future<void> _act({
    required String title,
    required String message,
    required String confirmLabel,
    required Future<void> Function() action,
    required String success,
  }) async {
    final ok = await confirmAction(context,
        title: title, message: message, confirmLabel: confirmLabel);
    if (!ok) return;
    try {
      await action();
      if (!mounted) return;
      showMessage(context, success);
      _load();
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _calendar()),
          const SizedBox(width: 24),
          SizedBox(width: 400, child: _sidePanel()),
        ],
      ),
    );
  }

  Widget _calendar() {
    return Column(
      children: [
        Row(
          children: [
            IconButton(
                tooltip: 'Prethodni mjesec',
                icon: const Icon(Icons.chevron_left),
                onPressed: () => _shiftMonth(-1)),
            SizedBox(
              width: 200,
              child: Text('${_monthNames[_month.month - 1]} ${_month.year}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge),
            ),
            IconButton(
                tooltip: 'Sljedeći mjesec',
                icon: const Icon(Icons.chevron_right),
                onPressed: () => _shiftMonth(1)),
            TextButton(onPressed: _goToday, child: const Text('Danas')),
            const Spacer(),
            FilterDropdown<int>(
              label: 'Staza',
              allLabel: 'Sve staze',
              value: _trackId,
              options: _tracks.map((t) => MapEntry(t.id, t.name)).toList(),
              onChanged: (v) {
                _trackId = v;
                _load();
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: const [
            _Legend(color: Colors.green, label: 'Slobodno'),
            _Legend(color: Colors.amber, label: 'Djelimično popunjeno'),
            _Legend(color: Colors.red, label: 'Zauzeto'),
            _Legend(color: Colors.grey, label: 'Nema termina'),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: _weekdays
              .map((d) => Expanded(
                  child: Center(
                      child: Text(d, style: const TextStyle(fontWeight: FontWeight.bold)))))
              .toList(),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: _error != null
              ? Center(child: Text(_error!))
              : Stack(
                  children: [
                    Column(
                      children: List.generate(
                        6,
                        (w) => Expanded(
                          child: Row(
                            children: List.generate(
                                7, (d) => Expanded(child: _cell(_cellDate(w * 7 + d)))),
                          ),
                        ),
                      ),
                    ),
                    if (_loading)
                      const Positioned.fill(
                          child: ColoredBox(
                              color: Color(0x55FFFFFF),
                              child: Center(child: CircularProgressIndicator()))),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _cell(DateTime d) {
    final inMonth = d.month == _month.month;
    final color = _dayColor(d);
    final count = _forDay(d).length;
    final selected = d == _selected;
    final today = d == _day(DateTime.now());
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => setState(() => _selected = d),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: (color ?? Colors.grey).withValues(alpha: color == null ? 0.08 : 0.3),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? scheme.primary : (today ? Colors.black54 : Colors.transparent),
              width: selected ? 2.5 : 1.2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${d.day}',
                  style: TextStyle(
                    fontWeight: today ? FontWeight.bold : FontWeight.normal,
                    color: inMonth ? Colors.black87 : Colors.black38,
                  )),
              const Spacer(),
              if (count > 0)
                Text('Termina: $count',
                    style: TextStyle(
                        fontSize: 12, color: inMonth ? Colors.black87 : Colors.black38)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sidePanel() {
    final sessions = _forDay(_selected);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(formatDate(_selected), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _openForm(),
                icon: const Icon(Icons.add),
                label: const Text('Novi termin'),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: sessions.isEmpty
                  ? const Center(child: Text('Nema termina za odabrani dan.'))
                  : ListView(children: sessions.map(_sessionCard).toList()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sessionCard(SessionDto s) {
    final pending = s.status == 'Pending';
    final confirmed = s.status == 'Confirmed';
    final open = pending || confirmed;
    return Card(
      color: Colors.grey.shade50,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.schedule, size: 18),
                const SizedBox(width: 6),
                Text('${formatTime(s.startTime)} - ${formatTime(s.endTime)}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const Spacer(),
                Chip(
                  label: Text(s.isBooked ? 'Rezervisan' : 'Slobodan'),
                  backgroundColor:
                      (s.isBooked ? Colors.red : Colors.green).withValues(alpha: 0.15),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            Text('${s.sessionTypeName} - ${s.trackName}'),
            Row(children: [
              const Icon(Icons.sports_motorsports, size: 16),
              const SizedBox(width: 6),
              Text('Kart ${s.kartCode}'),
              const SizedBox(width: 16),
              const Icon(Icons.payments, size: 16),
              const SizedBox(width: 6),
              Text(formatMoney(s.price)),
            ]),
            if (s.instructorName != null)
              Row(children: [
                const Icon(Icons.school, size: 16),
                const SizedBox(width: 6),
                Text(s.instructorName!),
              ]),
            Text('Status: ${statusLabel(s.status)}'),
            const SizedBox(height: 4),
            Wrap(
              children: [
                IconButton(
                  tooltip: pending
                      ? 'Potvrdi termin'
                      : 'Samo termin na čekanju može biti potvrđen.',
                  icon: const Icon(Icons.check_circle),
                  color: Colors.green,
                  onPressed: pending
                      ? () => _act(
                            title: 'Potvrda termina',
                            message: 'Potvrditi termin u ${formatTime(s.startTime)}?',
                            confirmLabel: 'Da, potvrdi',
                            action: () => Api.confirmSession(s.id),
                            success: 'Termin je potvrđen.',
                          )
                      : null,
                ),
                IconButton(
                  tooltip: confirmed
                      ? 'Označi kao završen'
                      : 'Samo potvrđen termin može biti završen.',
                  icon: const Icon(Icons.flag),
                  color: Colors.blue,
                  onPressed: confirmed
                      ? () => _act(
                            title: 'Završetak termina',
                            message:
                                'Označiti termin u ${formatTime(s.startTime)} kao završen?',
                            confirmLabel: 'Da, završi',
                            action: () => Api.completeSession(s.id),
                            success: 'Termin je završen.',
                          )
                      : null,
                ),
                IconButton(
                  tooltip: open
                      ? 'Otkaži termin'
                      : 'Termin u statusu "${statusLabel(s.status)}" nije moguće otkazati.',
                  icon: const Icon(Icons.event_busy),
                  onPressed: open
                      ? () => _act(
                            title: 'Otkazivanje termina',
                            message:
                                'Otkazati termin u ${formatTime(s.startTime)}? Postojeće rezervacije bit će otkazane.',
                            confirmLabel: 'Da, otkaži',
                            action: () => Api.cancelSession(s.id),
                            success: 'Termin je otkazan.',
                          )
                      : null,
                ),
                IconButton(
                  tooltip: 'Izmijeni',
                  icon: const Icon(Icons.edit),
                  onPressed: () => _openForm(s),
                ),
                IconButton(
                  tooltip: 'Obriši',
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () => _act(
                    title: 'Brisanje',
                    message: 'Da li ste sigurni da želite obrisati termin u ${formatTime(s.startTime)}?',
                    confirmLabel: 'Da, obriši',
                    action: () => Api.deleteSession(s.id),
                    success: 'Termin je uspješno obrisan.',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  const _Legend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Row(children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
              color: color.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 6),
        Text(label),
      ]),
    );
  }
}

class _SessionFormDialog extends StatefulWidget {
  final SessionDto? session;
  final DateTime date;
  final List<TrackDto> tracks;
  final List<SessionTypeDto> types;
  final List<KartDto> karts;

  const _SessionFormDialog({
    this.session,
    required this.date,
    required this.tracks,
    required this.types,
    required this.karts,
  });

  @override
  State<_SessionFormDialog> createState() => _SessionFormDialogState();
}

class _SessionFormDialogState extends State<_SessionFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late int? _trackId = widget.session?.trackId;
  late int? _typeId = widget.session?.sessionTypeId;
  late int? _kartId = widget.session?.kartId;
  late DateTime _date = widget.session == null
      ? widget.date
      : DateTime(widget.session!.startTime.year, widget.session!.startTime.month,
          widget.session!.startTime.day);
  late TimeOfDay? _start = widget.session == null
      ? null
      : TimeOfDay.fromDateTime(widget.session!.startTime);
  late TimeOfDay? _end =
      widget.session == null ? null : TimeOfDay.fromDateTime(widget.session!.endTime);
  late final _price = TextEditingController(
      text: widget.session?.price.toStringAsFixed(2));
  bool _timeError = false;
  String? _timeMessage;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  List<KartDto> get _kartOptions =>
      widget.karts.where((k) => k.trackId == _trackId).toList();

  double? _parsePrice(String? v) =>
      double.tryParse((v ?? '').trim().replaceAll(',', '.'));

  String _fmt(TimeOfDay? t) => t == null
      ? ''
      : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime(bool start) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: (start ? _start : _end) ?? const TimeOfDay(hour: 10, minute: 0),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _start = picked;
      } else {
        _end = picked;
      }
      _timeError = false;
    });
  }

  Future<void> _save() async {
    final valid = _formKey.currentState!.validate();
    String? timeMessage;
    if (_start == null || _end == null) {
      timeMessage = 'Odaberite vrijeme početka i završetka.';
    } else if (_end!.hour * 60 + _end!.minute <= _start!.hour * 60 + _start!.minute) {
      timeMessage = 'Vrijeme završetka mora biti nakon vremena početka.';
    }
    setState(() {
      _timeError = timeMessage != null;
      _timeMessage = timeMessage;
    });
    if (!valid || timeMessage != null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      DateTime at(TimeOfDay t) =>
          DateTime(_date.year, _date.month, _date.day, t.hour, t.minute);
      await Api.saveSession(widget.session?.id, {
        'trackId': _trackId,
        'sessionTypeId': _typeId,
        'kartId': _kartId,
        'instructorId': widget.session?.instructorId,
        'startTime': at(_start!).toIso8601String(),
        'endTime': at(_end!).toIso8601String(),
        'price': _parsePrice(_price.text),
      });
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _timeField(String label, TimeOfDay? value, bool start) {
    return Expanded(
      child: InkWell(
        onTap: () => _pickTime(start),
        child: InputDecorator(
          isEmpty: value == null,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.access_time, size: 18),
            errorText: _timeError ? '' : null,
            errorStyle: const TextStyle(height: 0, fontSize: 0),
          ),
          child: Text(_fmt(value)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.session != null;
    final karts = _kartOptions;
    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text(isEdit ? 'Izmjena termina' : 'Novi termin')),
          IconButton(
            tooltip: 'Zatvori',
            icon: const Icon(Icons.close),
            onPressed: _saving ? null : () => Navigator.pop(context, false),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: _trackId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'Staza', border: OutlineInputBorder()),
                  items: widget.tracks
                      .map((t) => DropdownMenuItem(value: t.id, child: Text(t.name)))
                      .toList(),
                  onChanged: (v) => setState(() {
                    _trackId = v;
                    if (!_kartOptions.any((k) => k.id == _kartId)) _kartId = null;
                  }),
                  validator: (v) => v == null ? 'Odaberite stazu.' : null,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  initialValue: _typeId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'Tip sesije', border: OutlineInputBorder()),
                  items: widget.types
                      .map((t) => DropdownMenuItem(value: t.id, child: Text(t.name)))
                      .toList(),
                  onChanged: (v) => _typeId = v,
                  validator: (v) => v == null ? 'Odaberite tip termina.' : null,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  key: ValueKey('kart-$_trackId'),
                  initialValue: _kartId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Kart',
                    border: const OutlineInputBorder(),
                    helperText: _trackId == null
                        ? 'Prvo odaberite stazu.'
                        : (karts.isEmpty ? 'Ova staza nema kartova.' : null),
                  ),
                  items: karts
                      .map((k) => DropdownMenuItem(
                          value: k.id, child: Text('${k.code} - ${k.model}')))
                      .toList(),
                  onChanged: (v) => _kartId = v,
                  validator: (v) => v == null ? 'Odaberite kart.' : null,
                ),
                const SizedBox(height: 16),
                DatePickerField(
                  label: 'Datum',
                  value: _date,
                  onChanged: (d) => setState(() => _date = d ?? _date),
                ),
                const SizedBox(height: 16),
                Row(children: [
                  _timeField('Početak', _start, true),
                  const SizedBox(width: 12),
                  _timeField('Kraj', _end, false),
                ]),
                if (_timeError && _timeMessage != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6, left: 12),
                      child: Text(_timeMessage!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error, fontSize: 12)),
                    ),
                  ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                      labelText: 'Cijena (KM)',
                      prefixIcon: Icon(Icons.payments),
                      border: OutlineInputBorder()),
                  validator: (v) {
                    final n = _parsePrice(v);
                    if (n == null || n < 0 || n > 1000) {
                      return 'Unesite cijenu između 0 i 1000 KM (npr. 25.00).';
                    }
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
              : const Text('Sačuvaj'),
        ),
      ],
    );
  }
}