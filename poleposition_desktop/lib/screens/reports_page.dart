import 'dart:io';

import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../models/models.dart';
import '../services/api.dart';
import '../widgets/common.dart';

String _stamp(DateTime d) =>
    '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

Future<String> _savePdf(List<int> bytes, String name) async {
  final home = Platform.environment['USERPROFILE'];
  var dir = Directory.systemTemp;
  if (home != null) {
    final downloads = Directory('$home\\Downloads');
    if (await downloads.exists()) dir = downloads;
  }
  final file = File('${dir.path}\\$name');
  await file.writeAsBytes(bytes, flush: true);
  await Process.run('explorer.exe', [file.path]);
  return file.path;
}

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  DateTime? _revFrom = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime? _revTo = DateTime.now();
  String? _revError;
  bool _revLoading = false;

  List<TrackDto> _tracks = [];
  int? _trackId;
  DateTime? _lapFrom;
  DateTime? _lapTo;
  String? _lapError;
  bool _lapLoading = false;

  @override
  void initState() {
    super.initState();
    _loadTracks();
  }

  Future<void> _loadTracks() async {
    try {
      final t = await Api.trackLookup();
      if (mounted) setState(() => _tracks = t);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    }
  }

  Future<void> _revenue() async {
    if (_revFrom == null || _revTo == null) {
      setState(() => _revError = 'Odaberite period izvještaja.');
      return;
    }
    if (_revFrom!.isAfter(_revTo!)) {
      setState(() => _revError = 'Datum "Od" ne može biti nakon datuma "Do".');
      return;
    }
    setState(() {
      _revError = null;
      _revLoading = true;
    });
    try {
      final bytes = await Api.revenueReport(_revFrom!, _revTo!);
      final path = await _savePdf(
          bytes, 'prihod_${_stamp(_revFrom!)}_${_stamp(_revTo!)}.pdf');
      if (mounted) showMessage(context, 'Izvještaj je sačuvan: $path');
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _revLoading = false);
    }
  }

  Future<void> _bestLaps() async {
    if (_lapFrom != null && _lapTo != null && _lapFrom!.isAfter(_lapTo!)) {
      setState(() => _lapError = 'Datum "Od" ne može biti nakon datuma "Do".');
      return;
    }
    setState(() {
      _lapError = null;
      _lapLoading = true;
    });
    try {
      final bytes = await Api.bestLapsReport(
          trackId: _trackId, from: _lapFrom, to: _lapTo);
      final path = await _savePdf(bytes, 'najbolja_vremena.pdf');
      if (mounted) showMessage(context, 'Izvještaj je sačuvan: $path');
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _lapLoading = false);
    }
  }

  Widget _card({
    required String title,
    required String subtitle,
    required List<Widget> fields,
    required String? error,
    required bool loading,
    required VoidCallback onGenerate,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(subtitle),
            const SizedBox(height: 16),
            Wrap(spacing: 12, runSpacing: 12, children: fields),
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: loading ? null : onGenerate,
              icon: loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.picture_as_pdf),
              label: Text(loading ? 'Generisanje...' : 'Generiši PDF'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          _card(
            title: 'Izvještaj o prihodu',
            subtitle:
                'Broj uplata, bruto, refundirani i neto iznos po tipu sesije za odabrani period.',
            error: _revError,
            loading: _revLoading,
            onGenerate: _revenue,
            fields: [
              DatePickerField(
                label: 'Od datuma',
                width: 200,
                value: _revFrom,
                onChanged: (d) => setState(() => _revFrom = d),
              ),
              DatePickerField(
                label: 'Do datuma',
                width: 200,
                value: _revTo,
                onChanged: (d) => setState(() => _revTo = d),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _card(
            title: 'Najbolja vremena krugova',
            subtitle: 'Rang lista najboljih vremena, po želji za jednu stazu i period.',
            error: _lapError,
            loading: _lapLoading,
            onGenerate: _bestLaps,
            fields: [
              FilterDropdown<int>(
                label: 'Staza',
                allLabel: 'Sve staze',
                value: _trackId,
                options: _tracks.map((t) => MapEntry(t.id, t.name)).toList(),
                onChanged: (v) => setState(() => _trackId = v),
              ),
              DatePickerField(
                label: 'Od datuma',
                width: 200,
                value: _lapFrom,
                clearable: true,
                onChanged: (d) => setState(() => _lapFrom = d),
              ),
              DatePickerField(
                label: 'Do datuma',
                width: 200,
                value: _lapTo,
                clearable: true,
                onChanged: (d) => setState(() => _lapTo = d),
              ),
            ],
          ),
        ],
      ),
    );
  }
}