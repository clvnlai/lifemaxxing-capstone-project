import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:lifemaxxing/screens/finance_widgets.dart';
import 'package:lifemaxxing/services/data_service.dart';

void showTxForm(
  BuildContext context, {
  FinTx? edit,
  required DateTime defaultDate,
  void Function(DateTime)? onSaved,
}) {
  final svc = DataService('transactions');
  final amountC =
      TextEditingController(text: edit == null ? '' : finShort(edit.amount));
  final noteC = TextEditingController(text: edit?.note ?? '');
  var income = edit?.income ?? false;
  var category = edit?.category ?? 'Food';
  var date = edit?.date ?? defaultDate;
  final today = finDay(DateTime.now());
  if (date.isAfter(today)) date = today;
  String? error;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final cats = income ? finIncomeCats : finExpenseCats;
        if (!cats.contains(category)) category = cats.first;
        return Padding(
          padding: EdgeInsets.fromLTRB(
              16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(edit == null ? 'New transaction' : 'Edit transaction',
                    style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Expense')),
                    ButtonSegment(value: true, label: Text('Income')),
                  ],
                  selected: {income},
                  onSelectionChanged: (s) => setSheet(() {
                    income = s.first;
                    category =
                        (income ? finIncomeCats : finExpenseCats).first;
                  }),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountC,
                  autofocus: edit == null,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                      labelText: 'Amount (RM)',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final c in cats)
                      ChoiceChip(
                        avatar: Icon(
                            finCatIcons[c] ?? Icons.category_outlined,
                            size: 16),
                        label: Text(c),
                        selected: category == c,
                        showCheckmark: false,
                        onSelected: (_) => setSheet(() => category = c),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteC,
                  decoration: const InputDecoration(
                      labelText: 'Note (optional)',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.event),
                  label: Text(
                      '${date.day} ${finMonthShort[date.month - 1]} ${date.year}'),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: date,
                      firstDate: DateTime(2024),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) setSheet(() => date = finDay(picked));
                  },
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!,
                      style:
                          TextStyle(color: Theme.of(ctx).colorScheme.error)),
                ],
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () async {
                    final a = double.tryParse(amountC.text.trim());
                    if (a == null || a <= 0 || a > 1000000) {
                      setSheet(() => error = 'Enter an amount above 0');
                      return;
                    }
                    final data = <String, dynamic>{
                      'type': income ? 'income' : 'expense',
                      'amount': a,
                      'category': category,
                      'note': noteC.text.trim(),
                      'date': Timestamp.fromDate(
                          DateTime(date.year, date.month, date.day, 12)),
                    };
                    if (edit == null) {
                      await svc.add(data);
                    } else {
                      await svc.update(edit.id, data);
                    }
                    onSaved?.call(date);
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('Save'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}