import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../advisor.dart';
import '../app_state.dart';
import '../db.dart';
import '../models.dart';
import '../ui.dart';

/// "Customer has ৳500 - what do I give them?"
///
/// Shows two baskets side by side (max profit vs balanced) so the owner sees what
/// each choice is worth, and decides.
class AdvisorScreen extends StatefulWidget {
  const AdvisorScreen({super.key});

  @override
  State<AdvisorScreen> createState() => _AdvisorScreenState();
}

class _AdvisorScreenState extends State<AdvisorScreen> {
  final _budget = TextEditingController(text: '500');
  final _find = TextEditingController();
  final List<AdvisorLine> _needs = [];
  AdvisorResult? _max;
  AdvisorResult? _bal;
  bool _busy = false;

  @override
  void dispose() {
    _budget.dispose();
    _find.dispose();
    super.dispose();
  }

  double get _budgetValue => double.tryParse(_budget.text.trim()) ?? 0;

  void _addNeed(Product p) {
    final i = _needs.indexWhere((l) => l.product.id == p.id);
    setState(() {
      if (i >= 0) {
        if (_needs[i].qty < p.stock) _needs[i].qty++;
      } else {
        _needs.add(AdvisorLine(p, 1));
      }
      _find.clear();
      _max = null;
      _bal = null;
    });
  }

  void _swapNeed(AdvisorLine line, Product alt) {
    setState(() {
      final i = _needs.indexOf(line);
      if (i >= 0) _needs[i] = AdvisorLine(alt, line.qty > alt.stock ? alt.stock : line.qty);
      _max = null;
      _bal = null;
    });
  }

  Future<void> _suggest() async {
    final budget = _budgetValue;
    if (budget <= 0) {
      toast(context, 'Enter the customer\'s budget', error: true);
      return;
    }
    final s = context.read<AppState>();
    setState(() => _busy = true);
    final pop = await Db.I.soldQty(30);
    if (!mounted) return;
    final a = Advisor.build(products: s.products, budget: budget, locked: _needs, popularity: pop, maxProfit: true);
    final b = Advisor.build(products: s.products, budget: budget, locked: _needs, popularity: pop, maxProfit: false);
    setState(() {
      _max = a;
      _bal = b;
      _busy = false;
    });
  }

  void _addToCart(AdvisorResult r) {
    final s = context.read<AppState>();
    final errors = <String>[];
    for (final l in r.lines) {
      final e = s.addToCart(l.product, qty: l.qty);
      if (e != null) errors.add(e);
    }
    if (errors.isNotEmpty) {
      toast(context, errors.first, error: true);
    } else {
      toast(context, 'Basket added to cart');
    }
    s.goTo(1);
  }

  Widget _needsPanel(AppState s) {
    final results = s.search(_find.text, limit: 5);
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('What the customer asked for', style: TextStyle(fontWeight: FontWeight.w700)),
        const Text('Optional. These are always kept in the basket.', style: TextStyle(color: kMuted, fontSize: 12)),
        const SizedBox(height: 10),
        TextField(
          controller: _find,
          onChanged: (_) => setState(() {}),
          decoration: dec('Search a medicine to add', icon: Icons.search),
        ),
        for (final p in results)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(p.name),
            subtitle: Text('${tk(p.sellPrice)}  -  stock ${p.stock}${p.rx ? '  -  Rx' : ''}'),
            trailing: const Icon(Icons.add_circle, color: kAccent),
            onTap: p.stock > 0 ? () => _addNeed(p) : null,
          ),
        for (final l in List<AdvisorLine>.of(_needs)) ...[
          const Divider(height: 18, color: kBorder),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.product.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('${tk(l.product.sellPrice)} each', style: const TextStyle(color: kMuted, fontSize: 12)),
              ]),
            ),
            IconButton(
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: () => setState(() {
                l.qty--;
                if (l.qty <= 0) _needs.remove(l);
                _max = null;
                _bal = null;
              }),
            ),
            Text('${l.qty}', style: const TextStyle(fontWeight: FontWeight.w700)),
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () => setState(() {
                if (l.qty < l.product.stock) l.qty++;
                _max = null;
                _bal = null;
              }),
            ),
          ]),
          for (final alt in Advisor.alternatives(l.product, s.products))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: InkWell(
                onTap: () => _swapNeed(l, alt),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    const Icon(Icons.swap_horiz, size: 16, color: kGreen),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Same generic: ${alt.name} ${tk(alt.sellPrice)}  (+${tk(alt.margin - l.product.margin)} profit/unit)',
                        style: const TextStyle(color: kGreen, fontSize: 12),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
        ],
      ]),
    );
  }

  Widget _resultCard(AdvisorResult r, {required Color color, required IconData icon}) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 8),
            Text(r.title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: color)),
          ]),
          const SizedBox(height: 2),
          Text(r.note, style: const TextStyle(color: kMuted, fontSize: 12)),
          const SizedBox(height: 10),
          if (r.lines.isEmpty)
            const Text('Nothing in stock fits this budget.', style: TextStyle(color: kMuted))
          else
            for (final l in r.lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Expanded(child: Text('${l.qty} x ${l.product.name}')),
                  Text(tk(l.total)),
                  SizedBox(
                    width: 62,
                    child: Text(
                      '+${tk(l.profit)}',
                      textAlign: TextAlign.right,
                      style: const TextStyle(color: kGreen, fontSize: 12),
                    ),
                  ),
                ]),
              ),
          const Divider(height: 20, color: kBorder),
          Row(children: [
            Expanded(child: _mini('Customer pays', tk(r.total))),
            Expanded(child: _mini('Your profit', tk(r.profit), color: kGreen)),
            Expanded(child: _mini('Margin', '${r.marginPct.toStringAsFixed(0)}%')),
          ]),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: r.lines.isEmpty ? null : () => _addToCart(r),
              icon: const Icon(Icons.add_shopping_cart),
              label: const Text('Use this basket'),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _mini(String k, String v, {Color? color}) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(k, style: const TextStyle(color: kMuted, fontSize: 11)),
          Text(v, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: color)),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final a = _max;
    final b = _bal;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Customer budget', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            TextField(
              controller: _budget,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {
                _max = null;
                _bal = null;
              }),
              decoration: dec('Amount the customer wants to spend', prefix: '৳'),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              for (final v in const [200, 500, 1000, 2000])
                ActionChip(
                  label: Text('৳$v'),
                  onPressed: () => setState(() {
                    _budget.text = '$v';
                    _max = null;
                    _bal = null;
                  }),
                ),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        _needsPanel(s),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _busy || s.products.isEmpty ? null : _suggest,
          icon: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.auto_awesome),
          label: const Text('Suggest baskets'),
          style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
        ),
        if (s.products.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text('Add products first so there is stock to suggest from.', style: TextStyle(color: kMuted)),
          ),
        if (a != null && b != null) ...[
          _resultCard(a, color: kAccent, icon: Icons.trending_up),
          _resultCard(b, color: kAmber, icon: Icons.balance),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Panel(
              color: kPanel2,
              child: Text(
                a.profit > b.profit
                    ? 'Max profit earns ${tk(a.profit - b.profit)} more on this sale than Balanced.'
                    : 'Both baskets earn about the same on this budget.',
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        const Text(
          'Prescription-only (Rx) and expired items are never added automatically. '
          'The customer decides what they buy; this only shows what each choice is worth to you.',
          style: TextStyle(color: kMuted, fontSize: 12),
        ),
      ],
    );
  }
}
