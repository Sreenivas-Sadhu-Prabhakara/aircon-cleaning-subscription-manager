import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/dates.dart';
import '../domain/money.dart';

/// Opens a form as a sheet that can be scrolled with the keyboard up.
Future<T?> showFormSheet<T>({
  required BuildContext context,
  required String title,
  required Widget Function(BuildContext) builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (sheetContext) => Padding(
    padding: EdgeInsets.only(
      bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
    ),
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(sheetContext).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  icon: const Icon(Icons.close),
                  tooltip: 'Close',
                ),
              ],
            ),
            const SizedBox(height: 8),
            builder(sheetContext),
          ],
        ),
      ),
    ),
  ),
);

/// A plain text field with a label and an optional hint under it.
class TextFieldRow extends StatelessWidget {
  const TextFieldRow({
    required this.controller,
    required this.label,
    this.hint,
    this.help,
    this.keyboardType,
    this.maxLines = 1,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? help;
  final TextInputType? keyboardType;
  final int maxLines;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          decoration: InputDecoration(labelText: label, hintText: hint),
        ),
        if (help != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              help!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    ),
  );
}

/// A peso amount. Keeps the unit on screen and refuses anything that is not
/// an amount; see [parsePesos].
class MoneyFieldRow extends StatelessWidget {
  const MoneyFieldRow({
    required this.controller,
    required this.label,
    this.help,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final String? help;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          decoration: InputDecoration(
            labelText: label,
            prefixText: 'PHP ',
            helperText: help ?? 'Pesos and centavos, e.g. 2400 or 2400.50',
          ),
        ),
      ],
    ),
  );
}

/// A whole number, for counts and day intervals.
class CountFieldRow extends StatelessWidget {
  const CountFieldRow({
    required this.controller,
    required this.label,
    this.help,
    this.suffix,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final String? help;
  final String? suffix;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.digitsOnly,
      ],
      decoration: InputDecoration(
        labelText: label,
        helperText: help,
        helperMaxLines: 3,
        suffixText: suffix,
      ),
    ),
  );
}

/// A day, picked from a calendar. Shows what it will record, in words.
class DateFieldRow extends StatelessWidget {
  const DateFieldRow({
    required this.label,
    required this.value,
    required this.onChanged,
    this.help,
    this.firstDate,
    this.lastDate,
    super.key,
  });

  final String label;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final String? help;
  final DateTime? firstDate;
  final DateTime? lastDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          OutlinedButton.icon(
            onPressed: () async {
              final today = todayLocal();
              final picked = await showDatePicker(
                context: context,
                initialDate: value,
                firstDate: firstDate ?? DateTime.utc(today.year - 5),
                lastDate: lastDate ?? DateTime.utc(today.year + 5),
              );
              if (picked != null) onChanged(civilDate(picked));
            },
            icon: const Icon(Icons.event),
            label: Align(
              alignment: Alignment.centerLeft,
              child: Text('$label: ${formatDateHuman(value)}'),
            ),
            style: OutlinedButton.styleFrom(
              alignment: Alignment.centerLeft,
              minimumSize: const Size(double.infinity, 48),
            ),
          ),
          if (help != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                help!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A dropdown over a fixed list. Every item carries its own value, so nothing
/// can submit its own label text.
class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.help,
    super.key,
  });

  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T> onChanged;
  final String? help;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: DropdownButtonFormField<T>(
      initialValue: value,
      items: items,
      isExpanded: true,
      onChanged: (next) {
        if (next != null) onChanged(next);
      },
      decoration: InputDecoration(
        labelText: label,
        helperText: help,
        helperMaxLines: 4,
      ),
    ),
  );
}

/// The button at the bottom of every form, plus the message when the form
/// will not submit.
class SubmitRow extends StatelessWidget {
  const SubmitRow({
    required this.label,
    required this.onPressed,
    this.problem,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? problem;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      if (problem != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            problem!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      SizedBox(
        width: double.infinity,
        child: FilledButton(onPressed: onPressed, child: Text(label)),
      ),
    ],
  );
}
