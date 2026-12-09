import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../models/models.dart';
import '../services/api.dart';
import '../widgets/common.dart';

class TracksPage extends StatefulWidget {
  const TracksPage({super.key});

  @override
  State<TracksPage> createState() => _TracksPageState();
}

class _TracksPageState extends State<TracksPage> {
  final _search = TextEditingController();
  Timer? _debounce;
  PagedResult<TrackDto>? _result;
  int _page = 1;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Api.tracks(page: _page, name: _search.text.trim());
      if (!mounted) return;
      setState(() => _result = r);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _page = 1;
      _load();
    });
  }

  Future<void> _openForm([TrackDto? track]) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _TrackFormDialog(track: track),
    );
    if (saved == true && mounted) {
      showMessage(context,
          track == null ? 'Staza je uspješno dodana.' : 'Staza je uspješno izmijenjena.');
      _page = 1;
      _load();
    }
  }

  Future<void> _delete(TrackDto t) async {
    if (!await confirmDelete(context, 'stazu "${t.name}"')) return;
    try {
      await Api.deleteTrack(t.id);
      if (!mounted) return;
      showMessage(context, 'Staza je uspješno obrisana.');
      _load();
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _result?.items ?? [];
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 320,
                child: TextField(
                  controller: _search,
                  onChanged: _onSearchChanged,
                  decoration: const InputDecoration(
                    labelText: 'Pretraga po nazivu',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: () => _openForm(),
                icon: const Icon(Icons.add),
                label: const Text('Dodaj stazu'),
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

  Widget _body(List<TrackDto> items) {
    if (_loading && _result == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) return Center(child: Text(_error!));
    if (items.isEmpty) return const Center(child: Text('Nema pronađenih staza.'));
    return SingleChildScrollView(
      child: SizedBox(
        width: double.infinity,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Naziv')),
            DataColumn(label: Text('Lokacija')),
            DataColumn(label: Text('Dužina (m)'), numeric: true),
            DataColumn(label: Text('Opis')),
            DataColumn(label: Text('Akcije')),
          ],
          rows: items
              .map((t) => DataRow(cells: [
                    DataCell(Text(t.name)),
                    DataCell(Text(t.location)),
                    DataCell(Text(t.lengthMeters.toStringAsFixed(0))),
                    DataCell(SizedBox(
                      width: 280,
                      child: Text(t.description ?? '-',
                          overflow: TextOverflow.ellipsis),
                    )),
                    DataCell(Row(children: [
                      IconButton(
                        tooltip: 'Izmijeni',
                        icon: const Icon(Icons.edit),
                        onPressed: () => _openForm(t),
                      ),
                      IconButton(
                        tooltip: 'Obriši',
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _delete(t),
                      ),
                    ])),
                  ]))
              .toList(),
        ),
      ),
    );
  }
}

class _TrackFormDialog extends StatefulWidget {
  final TrackDto? track;
  const _TrackFormDialog({this.track});

  @override
  State<_TrackFormDialog> createState() => _TrackFormDialogState();
}

class _TrackFormDialogState extends State<_TrackFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.track?.name);
  late final _location = TextEditingController(text: widget.track?.location);
  late final _length = TextEditingController(
      text: widget.track?.lengthMeters.toStringAsFixed(0));
  late final _description = TextEditingController(text: widget.track?.description);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _location.dispose();
    _length.dispose();
    _description.dispose();
    super.dispose();
  }

  double? _parseLength(String? v) =>
      double.tryParse((v ?? '').trim().replaceAll(',', '.'));

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final description = _description.text.trim();
      await Api.saveTrack(widget.track?.id, {
        'name': _name.text.trim(),
        'location': _location.text.trim(),
        'description': description.isEmpty ? null : description,
        'lengthMeters': _parseLength(_length.text),
      });
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.track != null;
    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text(isEdit ? 'Izmjena staze' : 'Nova staza')),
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
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(
                      labelText: 'Naziv', border: OutlineInputBorder()),
                  validator: (v) {
                    final s = v?.trim() ?? '';
                    if (s.isEmpty) return 'Unesite naziv staze (najviše 100 znakova).';
                    if (s.length > 100) return 'Naziv može imati najviše 100 znakova.';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _location,
                  decoration: const InputDecoration(
                      labelText: 'Lokacija', border: OutlineInputBorder()),
                  validator: (v) {
                    final s = v?.trim() ?? '';
                    if (s.isEmpty) return 'Unesite lokaciju staze (najviše 150 znakova).';
                    if (s.length > 150) return 'Lokacija može imati najviše 150 znakova.';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _length,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Dužina (m)', border: OutlineInputBorder()),
                  validator: (v) {
                    final n = _parseLength(v);
                    if (n == null || n < 50 || n > 5000) {
                      return 'Unesite dužinu staze između 50 i 5000 metara.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _description,
                  maxLines: 3,
                  decoration: const InputDecoration(
                      labelText: 'Opis (opcionalno)', border: OutlineInputBorder()),
                  validator: (v) => (v ?? '').trim().length > 500
                      ? 'Opis može imati najviše 500 znakova.'
                      : null,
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