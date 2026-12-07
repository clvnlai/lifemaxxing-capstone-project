import 'package:flutter/material.dart';
import 'package:lifemaxxing/screens/finance_widgets.dart';
import 'package:lifemaxxing/screens/health_widgets.dart';
import 'package:lifemaxxing/services/magic_service.dart';

const _labels = {
  MagicKind.expense: ('Expense', Icons.north_east),
  MagicKind.income: ('Income', Icons.south_west),
  MagicKind.task: ('Task', Icons.check_circle_outline),
  MagicKind.assignment: ('Assignment', Icons.menu_book_outlined),
  MagicKind.health: ('Health log', Icons.favorite_outline),
  MagicKind.habit: ('Habit done', Icons.task_alt),
};

String _fmt(num? n) =>
    n == null ? '' : (n % 1 == 0 ? n.toInt().toString() : n.toString());

/// One proposed entry. Edits are written straight back into [entry].
class MagicEntryCard extends StatefulWidget {
  final MagicEntry entry;
  final Map<String, String> habits;
  final VoidCallback onRemove;

  const MagicEntryCard({
    super.key,
    required this.entry,
    required this.habits,
    required this.onRemove,
  });

  @override
  State<MagicEntryCard> createState() => _MagicEntryCardState();
}

class _MagicEntryCardState extends State<MagicEntryCard> {
  late final MagicEntry e = widget.entry;
  late final _amount = TextEditingController(text: _fmt(e.amount));
  late final _sleep = TextEditingController(text: _fmt(e.sleepHours));
  late final _minutes = TextEditingController(text: _fmt(e.minutes));
  late final _title = TextEditingController(text: e.title);
  late final _subject = TextEditingController(text: e.subject);

  @override
  void dispose() {
    for (final c in [_amount, _sleep, _minutes, _title, _subject]) {
      c.dispose();
    }
    super.dispose();
  }

  InputDecoration _dec(String label) => InputDecoration(
        labelText: label,
        isDense: true,
        border: const OutlineInputBorder(),
      );

  Widget _numField(TextEditingController c, String label,
          void Function(String) onChanged) =>
      TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: _dec(label),
        onChanged: onChanged,
      );

  Widget _textField(TextEditingController c, String label,
          void Function(String) onChanged) =>
      TextField(controller: c, decoration: _dec(label), onChanged: onChanged);

  Widget _drop<T>(String label, T? value, Map<T, String> items,
          void Function(T?) onChanged) =>
      DropdownButtonFormField<T>(
        initialValue: value,
        isExpanded: true,
        decoration: _dec(label),
        items: [
          for (final i in items.entries)
            DropdownMenuItem(value: i.key, child: Text(i.value)),
        ],
        onChanged: (v) => setState(() => onChanged(v)),
      );

  Widget _dateButton() {
    final log = magicIsLog(e.kind);
    final d = e.date;
    final text = d == null
        ? 'No due date'
        : '${log ? '' : 'Due '}${d.day} ${finMonthShort[d.month - 1]} ${d.year}';
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            icon: const Icon(Icons.event, size: 18),
            label: Text(text),
            style: OutlinedButton.styleFrom(foregroundColor: hInk),
            onPressed: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: d ?? finDay(now),
                firstDate: DateTime(2024),
                lastDate: log ? now : DateTime(now.year + 3),
              );
              if (picked != null) setState(() => e.date = finDay(picked));
            },
          ),
        ),
        if (!log && d != null)
          IconButton(
            tooltip: 'Clear due date',
            icon: const Icon(Icons.close, size: 18, color: hMuted),
            onPressed: () => setState(() => e.date = null),
          ),
      ],
    );
  }

  List<Widget> _fields() {
    switch (e.kind) {
      case MagicKind.expense:
      case MagicKind.income:
        final cats =
            e.kind == MagicKind.income ? finIncomeCats : finExpenseCats;
        return [
          Row(children: [
            Expanded(
              child: _numField(_amount, 'Amount (RM)',
                  (v) => e.amount = double.tryParse(v.trim())),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _drop<String>('Category', e.category,
                  {for (final c in cats) c: c}, (v) => e.category = v!),
            ),
          ]),
          _textField(_title, 'Note (optional)', (v) => e.title = v),
        ];
      case MagicKind.task:
      case MagicKind.assignment:
        return [
          _textField(_title, 'Title', (v) => e.title = v),
          if (e.kind == MagicKind.assignment)
            _textField(_subject, 'Subject', (v) => e.subject = v),
        ];
      case MagicKind.health:
        return [
          Row(children: [
            Expanded(
              child: _numField(_sleep, 'Sleep (h)', (v) {
                e.sleepHours = v.trim().isEmpty ? null : double.tryParse(v);
              }),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _numField(_minutes, 'Exercise (min)', (v) {
                e.minutes = v.trim().isEmpty ? null : double.tryParse(v)?.round();
              }),
            ),
          ]),
          Row(children: [
            Expanded(
              child: _drop<String>('Exercise type', e.category,
                  {for (final t in magicExTypes) t: t}, (v) => e.category = v!),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _drop<int?>('Mood', e.mood,
                  {null: 'Not set', for (var i = 1; i <= 5; i++) i: '$i / 5'},
                  (v) => e.mood = v),
            ),
          ]),
        ];
      case MagicKind.habit:
        return [
          _drop<String>('Habit', e.habitId, widget.habits, (v) => e.habitId = v),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final (label, icon) = _labels[e.kind]!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: HCard(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: hInk),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(label,
                      style: const TextStyle(
                          color: hInk, fontSize: 14, fontWeight: FontWeight.w700)),
                ),
                IconButton(
                  tooltip: 'Remove',
                  icon: const Icon(Icons.delete_outline, color: hMuted),
                  onPressed: widget.onRemove,
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final f in [..._fields(), _dateButton()]) ...[
                    f,
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
