import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/kart_status.dart';
import '../models/models.dart';
import '../services/api.dart';
import '../widgets/common.dart';

class KartsPage extends StatefulWidget {
  const KartsPage({super.key});

  @override
  State<KartsPage> createState() => _KartsPageState();
}

class _KartsPageState extends State<KartsPage> {
  final _search = TextEditingController();
  Timer? _debounce;
  PagedResult<KartDto>? _result;
  List<TrackDto> _tracks = [];
  int? _trackId;
  String? _status;
  int _page = 1;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadTracks();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadTracks() async {
    try {
      final t = await Api.trackLookup();
      if (mounted) setState(() => _tracks = t);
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
      final r = await Api.karts(
        page: _page,
        search: _search.text.trim(),
        trackId: _trackId,
        status: _status,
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

  Future<void> _openForm([KartDto? kart]) async {
    if (_tracks.isEmpty) {
      showMessage(context,
          'Prije dodavanja karta potrebno je dodati barem jednu stazu u šifrarnicima.',
          error: true);
      return;
    }
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _KartFormDialog(kart: kart, tracks: _tracks),
    );
    if (saved == true && mounted) {
      showMessage(context,
          kart == null ? 'Kart je uspješno dodan.' : 'Kart je uspješno izmijenjen.');
      _reload();
    }
  }

  Future<void> _delete(KartDto k) async {
    if (!await confirmDelete(context, 'kart "${k.code}"')) return;
    try {
      await Api.deleteKart(k.id);
      if (!mounted) return;
      showMessage(context, 'Kart je uspješno obrisan.');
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: 260,
                      child: TextField(
                        controller: _search,
                        onChanged: _onSearchChanged,
                        decoration: const InputDecoration(
                          labelText: 'Pretraga po šifri ili modelu',
                          prefixIcon: Icon(Icons.search),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    FilterDropdown<int>(
                      label: 'Staza',
                      allLabel: 'Sve staze',
                      value: _trackId,
                      options: _tracks.map((t) => MapEntry(t.id, t.name)).toList(),
                      onChanged: (v) {
                        _trackId = v;
                        _reload();
                      },
                    ),
                    FilterDropdown<String>(
                      label: 'Status',
                      allLabel: 'Svi statusi',
                      value: _status,
                      options: KartStatus.all
                          .map((s) => MapEntry(s, KartStatus.label(s)))
                          .toList(),
                      onChanged: (v) {
                        _status = v;
                        _reload();
                      },
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => _openForm(),
                icon: const Icon(Icons.add),
                label: const Text('Dodaj kart'),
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

  Widget _body(List<KartDto> items) {
    if (_loading && _result == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) return Center(child: Text(_error!));
    if (items.isEmpty) return const Center(child: Text('Nema pronađenih kartova.'));
    return SingleChildScrollView(
      child: SizedBox(
        width: double.infinity,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Šifra')),
            DataColumn(label: Text('Model')),
            DataColumn(label: Text('Staza')),
            DataColumn(label: Text('Status')),
            DataColumn(label: Text('Akcije')),
          ],
          rows: items
              .map((k) => DataRow(cells: [
                    DataCell(Text(k.code)),
                    DataCell(Text(k.model)),
                    DataCell(Text(k.trackName)),
                    DataCell(Chip(
                      label: Text(KartStatus.label(k.status)),
                      backgroundColor:
                          KartStatus.color(k.status).withValues(alpha: 0.15),
                      side: BorderSide(color: KartStatus.color(k.status)),
                    )),
                    DataCell(Row(children: [
                      IconButton(
                        tooltip: 'Izmijeni',
                        icon: const Icon(Icons.edit),
                        onPressed: () => _openForm(k),
                      ),
                      IconButton(
                        tooltip: 'Obriši',
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _delete(k),
                      ),
                    ])),
                  ]))
              .toList(),
        ),
      ),
    );
  }
}

class _KartFormDialog extends StatefulWidget {
  final KartDto? kart;
  final List<TrackDto> tracks;
  const _KartFormDialog({this.kart, required this.tracks});

  @override
  State<_KartFormDialog> createState() => _KartFormDialogState();
}

class _KartFormDialogState extends State<_KartFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _code = TextEditingController(text: widget.kart?.code);
  late final _model = TextEditingController(text: widget.kart?.model);
  late int? _trackId = widget.kart?.trackId;
  late String _status = widget.kart?.status ?? KartStatus.available;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await Api.saveKart(widget.kart?.id, {
        'code': _code.text.trim(),
        'model': _model.text.trim(),
        'trackId': _trackId,
        'status': _status,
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
    final isEdit = widget.kart != null;
    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text(isEdit ? 'Izmjena karta' : 'Novi kart')),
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
                  controller: _code,
                  decoration: const InputDecoration(
                      labelText: 'Šifra (npr. K-01)', border: OutlineInputBorder()),
                  validator: (v) {
                    final s = v?.trim() ?? '';
                    if (s.isEmpty) {
                      return 'Unesite šifru karta u formatu K-01 (najviše 20 znakova).';
                    }
                    if (s.length > 20) {
                      return 'Šifra karta može imati najviše 20 znakova.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _model,
                  decoration: const InputDecoration(
                      labelText: 'Model', border: OutlineInputBorder()),
                  validator: (v) {
                    final s = v?.trim() ?? '';
                    if (s.isEmpty) return 'Unesite model karta (najviše 100 znakova).';
                    if (s.length > 100) {
                      return 'Model karta može imati najviše 100 znakova.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  initialValue: _trackId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'Staza', border: OutlineInputBorder()),
                  items: widget.tracks
                      .map((t) => DropdownMenuItem(value: t.id, child: Text(t.name)))
                      .toList(),
                  onChanged: (v) => _trackId = v,
                  validator: (v) => v == null ? 'Odaberite stazu.' : null,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _status,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'Status', border: OutlineInputBorder()),
                  items: KartStatus.all
                      .map((s) => DropdownMenuItem(
                          value: s, child: Text(KartStatus.label(s))))
                      .toList(),
                  onChanged: (v) => _status = v ?? _status,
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