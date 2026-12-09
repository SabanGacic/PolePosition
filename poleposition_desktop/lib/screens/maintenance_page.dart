import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/formatters.dart';
import '../models/models.dart';
import '../services/api.dart';
import '../widgets/common.dart';

class MaintenancePage extends StatefulWidget {
  const MaintenancePage({super.key});

  @override
  State<MaintenancePage> createState() => _MaintenancePageState();
}

class _MaintenancePageState extends State<MaintenancePage> {
  PagedResult<MaintenanceDto>? _result;
  List<KartDto> _karts = [];
  int? _kartId;
  bool? _completed;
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
      final r = await Api.maintenance(
        page: _page,
        kartId: _kartId,
        isCompleted: _completed,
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

  Future<void> _openForm([MaintenanceDto? item]) async {
    if (item == null && _karts.isEmpty) {
      showMessage(context, 'Prije planiranja održavanja potrebno je dodati barem jedan kart.',
          error: true);
      return;
    }
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _MaintenanceFormDialog(item: item, karts: _karts),
    );
    if (saved == true && mounted) {
      showMessage(
          context,
          item == null
              ? 'Održavanje je uspješno zakazano.'
              : 'Održavanje je uspješno izmijenjeno.');
      _reload();
    }
  }

  Future<void> _complete(MaintenanceDto m) async {
    final ok = await confirmAction(
      context,
      title: 'Završetak održavanja',
      message:
          'Označiti održavanje karta ${m.kartCode} kao završeno? Ova radnja se ne može poništiti.',
      confirmLabel: 'Da, završi',
    );
    if (!ok) return;
    try {
      await Api.completeMaintenance(m.id);
      if (!mounted) return;
      showMessage(context, 'Održavanje je označeno kao završeno.');
      _load();
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    }
  }

  Future<void> _delete(MaintenanceDto m) async {
    if (!await confirmDelete(context, 'održavanje karta ${m.kartCode}')) return;
    try {
      await Api.deleteMaintenance(m.id);
      if (!mounted) return;
      showMessage(context, 'Održavanje je uspješno obrisano.');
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
                    FilterDropdown<bool>(
                      label: 'Stanje',
                      allLabel: 'Sva stanja',
                      value: _completed,
                      options: const [
                        MapEntry(false, 'Planirano'),
                        MapEntry(true, 'Završeno'),
                      ],
                      onChanged: (v) {
                        _completed = v;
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
                label: const Text('Zakaži održavanje'),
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

  Widget _body(List<MaintenanceDto> items) {
    if (_loading && _result == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) return Center(child: Text(_error!));
    if (items.isEmpty) return const Center(child: Text('Nema pronađenih održavanja.'));
    return SingleChildScrollView(
      child: SizedBox(
        width: double.infinity,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Kart')),
            DataColumn(label: Text('Planirani datum')),
            DataColumn(label: Text('Završeno')),
            DataColumn(label: Text('Opis')),
            DataColumn(label: Text('Akcije')),
          ],
          rows: items
              .map((m) => DataRow(cells: [
                    DataCell(Text(m.kartCode)),
                    DataCell(Text(formatDate(m.scheduledDate))),
                    DataCell(m.isCompleted
                        ? Row(children: [
                            const Icon(Icons.check_circle,
                                color: Colors.green, size: 18),
                            const SizedBox(width: 6),
                            Text(formatDate(m.completedDate ?? m.scheduledDate)),
                          ])
                        : const Text('Planirano')),
                    DataCell(SizedBox(
                      width: 300,
                      child: Text(m.description, overflow: TextOverflow.ellipsis),
                    )),
                    DataCell(Row(children: [
                      IconButton(
                        tooltip: m.isCompleted
                            ? 'Održavanje je već završeno.'
                            : 'Označi kao završeno',
                        icon: const Icon(Icons.task_alt),
                        onPressed: m.isCompleted ? null : () => _complete(m),
                      ),
                      IconButton(
                        tooltip: m.isCompleted
                            ? 'Završeno održavanje se ne može mijenjati.'
                            : 'Izmijeni',
                        icon: const Icon(Icons.edit),
                        onPressed: m.isCompleted ? null : () => _openForm(m),
                      ),
                      IconButton(
                        tooltip: 'Obriši',
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _delete(m),
                      ),
                    ])),
                  ]))
              .toList(),
        ),
      ),
    );
  }
}

class _MaintenanceFormDialog extends StatefulWidget {
  final MaintenanceDto? item;
  final List<KartDto> karts;
  const _MaintenanceFormDialog({this.item, required this.karts});

  @override
  State<_MaintenanceFormDialog> createState() => _MaintenanceFormDialogState();
}

class _MaintenanceFormDialogState extends State<_MaintenanceFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _description = TextEditingController(text: widget.item?.description);
  late int? _kartId = widget.item?.kartId;
  late DateTime? _date = widget.item?.scheduledDate;
  bool _dateError = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final valid = _formKey.currentState!.validate();
    setState(() => _dateError = _date == null);
    if (!valid || _date == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final date = DateTime(_date!.year, _date!.month, _date!.day).toIso8601String();
      if (widget.item == null) {
        await Api.createMaintenance({
          'kartId': _kartId,
          'scheduledDate': date,
          'description': _description.text.trim(),
        });
      } else {
        await Api.updateMaintenance(widget.item!.id, {
          'scheduledDate': date,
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
          Expanded(child: Text(isEdit ? 'Izmjena održavanja' : 'Novo održavanje')),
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
                DatePickerField(
                  label: 'Planirani datum',
                  value: _date,
                  errorText: _dateError ? 'Odaberite datum održavanja.' : null,
                  onChanged: (d) => setState(() {
                    _date = d;
                    _dateError = false;
                  }),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _description,
                  maxLines: 3,
                  decoration: const InputDecoration(
                      labelText: 'Opis', border: OutlineInputBorder()),
                  validator: (v) {
                    final s = v?.trim() ?? '';
                    if (s.isEmpty) {
                      return 'Unesite opis održavanja (najviše 500 znakova).';
                    }
                    if (s.length > 500) return 'Opis može imati najviše 500 znakova.';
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