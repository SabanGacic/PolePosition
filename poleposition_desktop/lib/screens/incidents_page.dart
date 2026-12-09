import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../services/api.dart';
import '../widgets/common.dart';

class IncidentsPage extends StatefulWidget {
  const IncidentsPage({super.key});

  @override
  State<IncidentsPage> createState() => _IncidentsPageState();
}

class _IncidentsPageState extends State<IncidentsPage> {
  PagedResult<IncidentDto>? _result;
  List<KartDto> _karts = [];
  int? _kartId;
  DateTime? _from;
  DateTime? _to;
  int _page = 1;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadKarts();
    _load();
  }

  Future<void> _loadKarts() async {
    try {
      final k = await Api.kartLookup();
      if (mounted) setState(() => _karts = k);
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
      final r = await Api.incidents(
          page: _page, kartId: _kartId, from: _from, to: _to);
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

  Future<void> _openForm([IncidentDto? item]) async {
    if (item == null && _karts.isEmpty) {
      showMessage(context, 'Prije prijave incidenta potrebno je dodati barem jedan kart.',
          error: true);
      return;
    }
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _IncidentFormDialog(item: item, karts: _karts),
    );
    if (saved == true && mounted) {
      showMessage(
          context,
          item == null
              ? 'Incident je uspješno prijavljen.'
              : 'Incident je uspješno izmijenjen.');
      _reload();
    }
  }

  Future<void> _delete(IncidentDto i) async {
    if (!await confirmDelete(context, 'incident za kart ${i.kartCode}')) return;
    try {
      await Api.deleteIncident(i.id);
      if (!mounted) return;
      showMessage(context, 'Incident je uspješno obrisan.');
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
                    FilterDropdown<int>(
                      label: 'Kart',
                      allLabel: 'Svi kartovi',
                      value: _kartId,
                      options: _karts.map((k) => MapEntry(k.id, k.code)).toList(),
                      onChanged: (v) {
                        _kartId = v;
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
              ),
              FilledButton.icon(
                onPressed: () => _openForm(),
                icon: const Icon(Icons.add),
                label: const Text('Prijavi incident'),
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

  Widget _body(List<IncidentDto> items) {
    if (_loading && _result == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) return Center(child: Text(_error!));
    if (items.isEmpty) return const Center(child: Text('Nema pronađenih incidenata.'));
    return SingleChildScrollView(
      child: SizedBox(
        width: double.infinity,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Kart')),
            DataColumn(label: Text('Prijavljeno')),
            DataColumn(label: Text('Opis')),
            DataColumn(label: Text('Akcije')),
          ],
          rows: items
              .map((i) => DataRow(cells: [
                    DataCell(Text(i.kartCode)),
                    DataCell(Text(formatDateTime(i.reportedAt))),
                    DataCell(SizedBox(
                      width: 420,
                      child: Text(i.description, overflow: TextOverflow.ellipsis),
                    )),
                    DataCell(Row(children: [
                      IconButton(
                        tooltip: 'Izmijeni',
                        icon: const Icon(Icons.edit),
                        onPressed: () => _openForm(i),
                      ),
                      IconButton(
                        tooltip: 'Obriši',
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _delete(i),
                      ),
                    ])),
                  ]))
              .toList(),
        ),
      ),
    );
  }
}

class _IncidentFormDialog extends StatefulWidget {
  final IncidentDto? item;
  final List<KartDto> karts;
  const _IncidentFormDialog({this.item, required this.karts});

  @override
  State<_IncidentFormDialog> createState() => _IncidentFormDialogState();
}

class _IncidentFormDialogState extends State<_IncidentFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _description = TextEditingController(text: widget.item?.description);
  int? _kartId;
  bool _outOfService = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (widget.item == null) {
        await Api.createIncident({
          'kartId': _kartId,
          'description': _description.text.trim(),
          'markKartOutOfService': _outOfService,
        });
      } else {
        await Api.updateIncident(widget.item!.id, {
          'description': _description.text.trim(),
        });
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.item != null;
    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text(isEdit ? 'Izmjena incidenta' : 'Prijava incidenta')),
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
                if (isEdit)
                  TextFormField(
                    enabled: false,
                    initialValue: widget.item!.kartCode,
                    decoration: const InputDecoration(
                        labelText: 'Kart', border: OutlineInputBorder()),
                  )
                else
                  DropdownButtonFormField<int>(
                    initialValue: _kartId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                        labelText: 'Kart', border: OutlineInputBorder()),
                    items: widget.karts
                        .map((k) => DropdownMenuItem(
                            value: k.id, child: Text('${k.code} - ${k.model}')))
                        .toList(),
                    onChanged: (v) => _kartId = v,
                    validator: (v) => v == null ? 'Odaberite kart.' : null,
                  ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _description,
                  maxLines: 4,
                  decoration: const InputDecoration(
                      labelText: 'Opis incidenta', border: OutlineInputBorder()),
                  validator: (v) {
                    final s = v?.trim() ?? '';
                    if (s.isEmpty) {
                      return 'Unesite opis incidenta (najviše 1000 znakova).';
                    }
                    if (s.length > 1000) {
                      return 'Opis može imati najviše 1000 znakova.';
                    }
                    return null;
                  },
                ),
                if (!isEdit)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text('Označi kart kao van upotrebe'),
                    value: _outOfService,
                    onChanged: (v) => setState(() => _outOfService = v ?? false),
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