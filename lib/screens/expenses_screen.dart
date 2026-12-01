import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../db.dart';
import '../models.dart';
import '../ui.dart';

const _expenseCategories = ['Rent', 'Salary', 'Electricity', 'Transport', 'Marketing', 'Other'];

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  int _tick = -1;
  Future<List<Expense>>? _f;

  Future<List<Expense>> _load() {
    final now = DateTime.now();
    return Db.I.expensesBetween(DateTime(now.year, now.month, 1), DateTime(now.year, now.month + 1, 1));
  }

  Future<void> _add() async {
    final amount = TextEditingController();
    final note = TextEditingController();
    String category = 'Other';
    final state = context.read<AppState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Add expense'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              ChipPicker(options: _expenseCategories, selected: category, onSelected: (v) => setD(() => category = v)),
              const SizedBox(height: 14),
              TextField(
                controller: amount,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: dec('Amount', prefix: '৳'),
              ),
              const SizedBox(height: 10),
              TextField(controller: note, decoration: dec('Note (optional)')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    final v = double.tryParse(amount.text.trim());
    if (ok != true || v == null || v <= 0) return;
    await Db.I.addExpense(Expense(ts: DateTime.now(), category: category, amount: v, note: note.text.trim()));
    await state.reload();
  }

  Future<void> _recordRent(List<Expense> month) async {
    final s = context.read<AppState>();
    if (s.monthlyRent <= 0) {
      toast(context, 'Set your monthly rent first', error: true);
      return;
    }
    if (month.any((e) => e.category == 'Rent')) {
      final ok = await confirm(context, 'Rent already recorded', 'This month already has a rent entry. Add another?', yes: 'Add again');
      if (!ok) return;
    }
    await Db.I.addExpense(Expense(ts: DateTime.now(), category: 'Rent', amount: s.monthlyRent, note: 'Monthly rent'));
    await s.reload();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (_f == null || _tick != s.tick) {
      _tick = s.tick;
      _f = _load();
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Expenses & rent')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('Expense'),
      ),
      body: FutureBuilder<List<Expense>>(
        future: _f,
        builder: (context, snap) {
          final list = snap.data;
          if (list == null) return const Center(child: CircularProgressIndicator());
          final total = list.fold(0.0, (a, e) => a + e.amount);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
            children: [
              Row(children: [
                Expanded(
                  child: StatTile(
                    label: DateFormat('MMMM yyyy').format(DateTime.now()),
                    value: tk(total),
                    icon: Icons.money_off_csred_outlined,
                    color: kAmber,
                    sub: 'spent so far',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Panel(
                    onTap: () async {
                      final v = await askNumber(context, 'Monthly shop rent', initial: s.monthlyRent == 0 ? null : s.monthlyRent);
                      if (v != null) await s.setMonthlyRent(v);
                    },
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Row(children: [
                        Icon(Icons.home_work_outlined, size: 16, color: kMuted),
                        SizedBox(width: 6),
                        Text('Monthly rent', style: TextStyle(color: kMuted, fontSize: 12)),
                      ]),
                      const SizedBox(height: 8),
                      Text(
                        s.monthlyRent == 0 ? 'Tap to set' : tk(s.monthlyRent),
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                      ),
                    ]),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _recordRent(list),
                icon: const Icon(Icons.check),
                label: Text('Record ${DateFormat('MMM').format(DateTime.now())} rent'),
              ),
              const SectionTitle('This month'),
              if (list.isEmpty)
                const Empty('No expenses recorded this month.', icon: Icons.receipt_long_outlined)
              else
                for (final e in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Panel(
                      padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(e.category, style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text(
                              '${DateFormat('d MMM').format(e.ts)}${e.note.isEmpty ? '' : '  -  ${e.note}'}',
                              style: const TextStyle(color: kMuted, fontSize: 12),
                            ),
                          ]),
                        ),
                        Text(tk(e.amount), style: const TextStyle(fontWeight: FontWeight.w700, color: kAmber)),
                        IconButton(
                          tooltip: 'Delete',
                          icon: const Icon(Icons.delete_outline, size: 20, color: kMuted),
                          onPressed: () async {
                            final ok = await confirm(
                              context,
                              'Delete this entry?',
                              '${e.category}  ${tk(e.amount)}',
                              yes: 'Delete',
                            );
                            if (!ok) return;
                            await Db.I.deleteExpense(e.id!);
                            await s.reload();
                          },
                        ),
                      ]),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}
