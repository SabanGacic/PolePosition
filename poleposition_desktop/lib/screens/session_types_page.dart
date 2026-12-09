import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../models/models.dart';
import '../services/api.dart';
import '../widgets/common.dart';

class SessionTypesPage extends StatefulWidget {
  const SessionTypesPage({super.key});

  @override
  State<SessionTypesPage> createState() => _SessionTypesPageState();
}

class _SessionTypesPageState extends State<SessionTypesPage> {
  final _search = TextEditingController();
  Timer? _debounce;
  PagedResult<SessionTypeDto>? _result;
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
      final r = await Api.sessionTypes(page: _page, name: _search.text.trim());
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

  Future<void> _openForm([SessionTypeDto? item]) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SessionTypeFormDialog(item: item),
    );
    if (saved == true && mounted) {
      showMessage(
          context,
          item == null
              ? 'Tip sesije je uspješno dodan.'
              : 'Tip sesije je uspješno izmijenjen.');
      _page = 1;
      _load();
    }
  }

  Future<void> _delete(SessionTypeDto item) async {
    if (!await confirmDelete(context, 'tip sesije "${item.name}"')) return;
    try {
      await Api.deleteSessionType(item.id);
      if (!mounted) return;
      showMessage(context, 'Tip sesije je uspješno obrisan.');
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
                label: const Text('Dodaj tip sesije'),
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

  Widget _body(List<SessionTypeDto> items) {
    if (_loading && _result == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) return Center(child: Text(_error!));
    if (items.isEmpty) {
      return const Center(child: Text('Nema pronađenih tipova sesija.'));
    }
    return SingleChildScrollView(
      child: SizedBox(
        width: double.infinity,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Naziv')),
            DataColumn(label: Text('Opis')),
            DataColumn(label: Text('Akcije')),
          ],
          rows: items
              .map((t) => DataRow(cells: [
                    DataCell(Text(t.name)),
                    DataCell(SizedBox(
                      width: 420,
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

class _SessionTypeFormDialog extends StatefulWidget {
  final SessionTypeDto? item;
  const _SessionTypeFormDialog({this.item});

  @override
  State<_SessionTypeFormDialog> createState() => _SessionTypeFormDialogState();
}

class _SessionTypeFormDialogState extends State<_SessionTypeFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.item?.name);
  late final _description = TextEditingController(text: widget.item?.description);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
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
      final description = _description.text.trim();
      await Api.saveSessionType(widget.item?.id, {
        'name': _name.text.trim(),
        'description': description.isEmpty ? null : description,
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
    final isEdit = widget.item != null;
    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text(isEdit ? 'Izmjena tipa sesije' : 'Novi tip sesije')),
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
                    if (s.isEmpty) {
                      return 'Unesite naziv tipa sesije (najviše 100 znakova).';
                    }
                    if (s.length > 100) {
                      return 'Naziv tipa sesije može imati najviše 100 znakova.';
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