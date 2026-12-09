import 'package:flutter/material.dart';

import '../core/formatters.dart';

void showMessage(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(message),
    backgroundColor: error ? Theme.of(context).colorScheme.error : Colors.green.shade700,
  ));
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Ne')),
        FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirmLabel)),
      ],
    ),
  );
  return ok == true;
}

Future<bool> confirmDelete(BuildContext context, String what) => confirmAction(
      context,
      title: 'Brisanje',
      message: 'Da li ste sigurni da želite obrisati $what?',
      confirmLabel: 'Da, obriši',
    );

class PaginationBar extends StatelessWidget {
  final int page;
  final int totalPages;
  final int totalCount;
  final ValueChanged<int> onPage;

  const PaginationBar({
    super.key,
    required this.page,
    required this.totalPages,
    required this.totalCount,
    required this.onPage,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text('Ukupno: $totalCount'),
          const SizedBox(width: 16),
          IconButton(
            tooltip: 'Prethodna stranica',
            icon: const Icon(Icons.chevron_left),
            onPressed: page > 1 ? () => onPage(page - 1) : null,
          ),
          Text('Stranica $page / $totalPages'),
          IconButton(
            tooltip: 'Sljedeća stranica',
            icon: const Icon(Icons.chevron_right),
            onPressed: page < totalPages ? () => onPage(page + 1) : null,
          ),
        ],
      ),
    );
  }
}

class FilterDropdown<T> extends StatelessWidget {
  final String label;
  final String allLabel;
  final T? value;
  final List<MapEntry<T, String>> options;
  final ValueChanged<T?> onChanged;
  final double width;

  const FilterDropdown({
    super.key,
    required this.label,
    required this.allLabel,
    required this.value,
    required this.options,
    required this.onChanged,
    this.width = 220,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: DropdownButtonFormField<T?>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        items: [
          DropdownMenuItem<T?>(value: null, child: Text(allLabel)),
          ...options.map(
              (o) => DropdownMenuItem<T?>(value: o.key, child: Text(o.value))),
        ],
        onChanged: onChanged,
      ),
    );
  }
}

class DatePickerField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final String? errorText;
  final bool clearable;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final double? width;

  const DatePickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.errorText,
    this.clearable = false,
    this.firstDate,
    this.lastDate,
    this.width,
  });

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: value ?? now,
      firstDate: firstDate ?? DateTime(now.year - 5),
      lastDate: lastDate ?? DateTime(now.year + 5),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final field = InkWell(
      onTap: () => _pick(context),
      child: InputDecorator(
        isEmpty: value == null,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
          errorText: errorText,
          prefixIcon: const Icon(Icons.calendar_today, size: 18),
          suffixIcon: clearable && value != null
              ? IconButton(
                  tooltip: 'Očisti',
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: () => onChanged(null),
                )
              : null,
        ),
        child: Text(value == null ? '' : formatDate(value!)),
      ),
    );
    return width == null ? field : SizedBox(width: width, child: field);
  }
}