import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lifemaxxing/screens/finance_form.dart';
import 'package:lifemaxxing/screens/finance_widgets.dart';
import 'package:lifemaxxing/screens/health_widgets.dart';
import 'package:lifemaxxing/services/data_service.dart';

const _red = Color(0xFFB5453A);

List<double> _cumulative(List<FinTx> list, int days) {
  final daily = List<double>.filled(days, 0);
  for (final t in list) {
    if (!t.income && t.date.day <= days) daily[t.date.day - 1] += t.amount;
  }
  final out = <double>[];
  var run = 0.0;
  for (final d in daily) {
    run += d;
    out.add(run);
  }
  return out;
}

class FinanceScreen extends StatefulWidget {
  const FinanceScreen({super.key});

  @override
  State<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends State<FinanceScreen> {
  final _svc = DataService('transactions');
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream =
      _svc.streamAll();
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month, 1);

  bool get _isCurrent {
    final n = DateTime.now();
    return _month.year == n.year && _month.month == n.month;
  }

  DateTime get _defaultDate => _isCurrent
      ? finDay(DateTime.now())
      : DateTime(_month.year, _month.month + 1, 0);

  void _shift(int d) =>
      setState(() => _month = DateTime(_month.year, _month.month + d, 1));

  void _jumpTo(DateTime d) {
    if (mounted) setState(() => _month = DateTime(d.year, d.month, 1));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: hBg,
      floatingActionButton: FloatingActionButton(
        backgroundColor: hInk,
        foregroundColor: Colors.white,
        onPressed: () => showTxForm(context,
            defaultDate: _defaultDate, onSaved: _jumpTo),
        child: const Icon(Icons.add),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Error: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final all = snap.data!.docs.map(FinTx.from).toList();
          return _content(context, all);
        },
      ),
    );
  }

  // ---------------------------------------------------------------------
  // Page
  // ---------------------------------------------------------------------

  Widget _content(BuildContext context, List<FinTx> all) {
    final now = finDay(DateTime.now());
    final prev = DateTime(_month.year, _month.month - 1, 1);
    bool inMonth(FinTx t, DateTime m) =>
        t.date.year == m.year && t.date.month == m.month;

    final cur = all.where((t) => inMonth(t, _month)).toList();
    final old = all.where((t) => inMonth(t, prev)).toList();

    final daysIn = DateTime(_month.year, _month.month + 1, 0).day;
    final daysPrev = DateTime(prev.year, prev.month + 1, 0).day;
    final elapsed = _isCurrent ? now.day : daysIn;

    double sum(Iterable<FinTx> l) => l.fold<double>(0, (s, t) => s + t.amount);

    final incomes = cur.where((t) => t.income).toList();
    final expenses = cur.where((t) => !t.income).toList();
    final income = sum(incomes);
    final spent = sum(expenses);

    final prevToDate =
        sum(old.where((t) => !t.income && t.date.day <= elapsed));
    final double? change =
        prevToDate > 0 ? (spent - prevToDate) / prevToDate * 100 : null;

    final curLine = _cumulative(cur, daysIn).sublist(0, elapsed);
    final prevLine = _cumulative(old, daysPrev);
    final hasSpend = spent > 0 || old.any((t) => !t.income);

    final byCat = <String, double>{};
    for (final t in expenses) {
      byCat[t.category] = (byCat[t.category] ?? 0) + t.amount;
    }
    final cats = byCat.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    cur.sort((a, b) {
      final c = b.date.compareTo(a.date);
      return c != 0 ? c : b.created.compareTo(a.created);
    });
    final groups = <DateTime, List<FinTx>>{};
    for (final t in cur) {
      groups.putIfAbsent(t.date, () => []).add(t);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      children: [
        _monthRow(),
        FinHeroCard(
          balance: income - spent,
          changePct: change,
          period: _isCurrent
              ? 'This month'
              : '${finMonthNames[_month.month - 1]} ${_month.year}',
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: FinStatCard(
                  icon: Icons.south_west,
                  label: 'Income',
                  value: finMoney(income),
                  sub: '${incomes.length} ${incomes.length == 1 ? 'entry' : 'entries'}',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FinStatCard(
                  icon: Icons.north_east,
                  label: 'Spent',
                  value: finMoney(spent),
                  sub: '${finMoney(spent / elapsed)} / day',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _quickCard(context, all),
        if (hasSpend) ...[
          const SizedBox(height: 12),
          FinTrendCard(current: curLine, previous: prevLine, days: daysIn),
        ],
        if (cats.isNotEmpty) ...[
          const SizedBox(height: 12),
          FinCategoryCard(entries: cats),
        ],
        const SizedBox(height: 20),
        const Text('Transactions',
            style: TextStyle(
                color: hInk, fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        if (cur.isEmpty)
          const HCard(
            padding: EdgeInsets.symmetric(vertical: 24, horizontal: 14),
            child: Center(
              child: Text('Nothing logged this month. Use Quick add or tap +.',
                  style: TextStyle(color: hMuted)),
            ),
          )
        else
          for (final e in groups.entries) ...[
            _dayHeader(e.key, e.value),
            for (final t in e.value) _tile(context, t),
          ],
      ],
    );
  }

  Widget _monthRow() => Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left, color: hInk),
            onPressed: () => _shift(-1),
          ),
          Expanded(
            child: Center(
              child: Text(
                '${finMonthNames[_month.month - 1]} ${_month.year}',
                style: const TextStyle(
                    color: hInk, fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.chevron_right,
                color: _isCurrent ? hBorder : hInk),
            onPressed: _isCurrent ? null : () => _shift(1),
          ),
        ],
      );

  // ---------------------------------------------------------------------
  // Quick add
  // ---------------------------------------------------------------------

  Widget _quickCard(BuildContext context, List<FinTx> all) {
    return HCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Quick add', style: finTitle),
          const SizedBox(height: 2),
          const Text('One tap logs an expense for today', style: finSub),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final q in finQuick)
                ActionChip(
                  label: Text('${q.$1} · RM${finShort(q.$2)}'),
                  backgroundColor: hBg,
                  side: const BorderSide(color: hBorder),
                  onPressed: () => _addNow(context, q.$1, q.$2, q.$3),
                ),
              ActionChip(
                avatar: const Icon(Icons.replay, size: 16, color: hInk),
                label: const Text('Repeat last'),
                backgroundColor: hBg,
                side: const BorderSide(color: hBorder),
                onPressed: () => _repeatLast(context, all),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _addNow(BuildContext context, String note, double amount,
      String category) async {
    HapticFeedback.selectionClick();
    final messenger = ScaffoldMessenger.of(context);
    final id = 'q_${DateTime.now().microsecondsSinceEpoch}';
    final t = finDay(DateTime.now());
    await _svc.set(id, {
      'type': 'expense',
      'amount': amount,
      'category': category,
      'note': note,
      'date': Timestamp.fromDate(DateTime(t.year, t.month, t.day, 12)),
      'createdAt': Timestamp.now(),
    });
    if (!_isCurrent) _jumpTo(t);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text('Added ${finMoney(amount)} · $category'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => _svc.delete(id),
        ),
      ),
    );
  }

  void _repeatLast(BuildContext context, List<FinTx> all) {
    final ex = all.where((t) => !t.income).toList()
      ..sort((a, b) {
        final c = b.date.compareTo(a.date);
        return c != 0 ? c : b.created.compareTo(a.created);
      });
    if (ex.isEmpty) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
            const SnackBar(content: Text('No expense to repeat yet')));
      return;
    }
    final l = ex.first;
    _addNow(context, l.note, l.amount, l.category);
  }

  String _dayLabel(DateTime d) {
    final diff = finDay(DateTime.now()).difference(d).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return '${finWeekShort[d.weekday - 1]}, ${d.day} ${finMonthShort[d.month - 1]}';
  }

  Widget _dayHeader(DateTime d, List<FinTx> list) {
    final spent = list
        .where((t) => !t.income)
        .fold<double>(0, (s, t) => s + t.amount);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(_dayLabel(d),
                style: const TextStyle(
                    color: hMuted, fontSize: 13, fontWeight: FontWeight.w600)),
          ),
          if (spent > 0)
            Text('-${finMoney(spent)}',
                style: const TextStyle(color: hMuted, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, FinTx t) {
    return Dismissible(
      key: ValueKey(t.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.only(right: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: _red,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      onDismissed: (_) => _delete(context, t),
      child: GestureDetector(
        onTap: () => showTxForm(context,
            edit: t, defaultDate: _defaultDate, onSaved: _jumpTo),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: hCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: hBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: hBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: hBorder),
                ),
                child: Icon(
                    finCatIcons[t.category] ?? Icons.category_outlined,
                    size: 19,
                    color: hInk),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.category,
                        style: const TextStyle(
                            color: hInk,
                            fontSize: 14,
                            fontWeight: FontWeight.w600)),
                    if (t.note.isNotEmpty)
                      Text(t.note,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: finSub),
                  ],
                ),
              ),
              Text(
                '${t.income ? '+' : '-'}${finMoney(t.amount)}',
                style: TextStyle(
                  color: t.income ? hNavy : hInk,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _delete(BuildContext context, FinTx t) {
    _svc.delete(t.id);
    final m = ScaffoldMessenger.of(context);
    m.clearSnackBars();
    m.showSnackBar(
      SnackBar(
        content: const Text('Transaction deleted'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => _svc.set(t.id, t.raw),
        ),
      ),
    );
  }
}