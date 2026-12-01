import 'dart:typed_data';

import 'models.dart';

class AdvisorLine {
  final Product product;
  int qty;
  AdvisorLine(this.product, this.qty);

  double get total => product.sellPrice * qty;
  double get cost => product.buyPrice * qty;
  double get profit => product.margin * qty;
}

class AdvisorResult {
  final String title;
  final String note;
  final List<AdvisorLine> lines;
  AdvisorResult(this.title, this.note, this.lines);

  double get total => lines.fold(0.0, (a, l) => a + l.total);
  double get cost => lines.fold(0.0, (a, l) => a + l.cost);
  double get profit => lines.fold(0.0, (a, l) => a + l.profit);
  double get marginPct => total <= 0 ? 0 : profit / total * 100;
}

class _Copy {
  final int idx;
  final int w;
  final int v;
  _Copy(this.idx, this.w, this.v);
}

/// Budget basket builder.
///
/// Both strategies solve a bounded knapsack: spend at most the customer's budget and
/// take at most 3 of any product (never more than stock).
///
///  * maxProfit  - maximises total profit in taka (true optimum under those limits).
///  * balanced   - mixes margin, how fast the item sells, and near-expiry stock, and
///                 values repeat copies of one product less so the basket is varied.
///
/// Prescription-only (Rx) and expired products are NEVER added automatically.
/// Anything in [locked] (what the customer actually asked for) is always kept.
class Advisor {
  static const _maxQty = 3;

  static AdvisorResult build({
    required List<Product> products,
    required double budget,
    required List<AdvisorLine> locked,
    required Map<int, int> popularity,
    required bool maxProfit,
  }) {
    final title = maxProfit ? 'Max profit' : 'Balanced';
    final note = maxProfit
        ? 'Highest total profit that fits the budget.'
        : 'Spread across more items: margin, fast sellers and near-expiry stock.';

    final lines = <AdvisorLine>[for (final l in locked) AdvisorLine(l.product, l.qty)];
    final lockedIds = <int?>{for (final l in locked) l.product.id};
    double lockedTotal = 0;
    for (final l in lines) {
      lockedTotal += l.total;
    }

    final remaining = (budget - lockedTotal).clamp(0, 20000).toDouble();
    if (remaining < 1) return AdvisorResult(title, note, lines);

    final cands = products
        .where((p) =>
            p.stock > 0 &&
            p.margin > 0 &&
            p.sellPrice <= remaining &&
            !p.rx &&
            !p.isExpired &&
            !lockedIds.contains(p.id))
        .toList();
    if (cands.isEmpty) return AdvisorResult(title, note, lines);

    double maxMargin = 0.01;
    int maxPop = 1;
    for (final p in cands) {
      if (p.margin > maxMargin) maxMargin = p.margin;
      final pop = popularity[p.id] ?? 0;
      if (pop > maxPop) maxPop = pop;
    }

    double unitValue(Product p) {
      if (maxProfit) return p.margin;
      final profitN = (p.margin / maxMargin).clamp(0.0, 1.0);
      final popN = (popularity[p.id] ?? 0) / maxPop;
      final d = p.daysToExpiry;
      final expN = (d != null && d <= 90) ? 1.0 : 0.0;
      return 0.4 * profitN + 0.4 * popN + 0.2 * expN;
    }

    final scale = maxProfit ? 100.0 : 1000.0;

    // Max profit: every unit counts fully, so this is the true profit optimum.
    // Balanced: repeat copies of one product are worth less, which spreads the basket.
    final decay = maxProfit ? const [1.0, 1.0, 1.0] : const [1.0, 0.5, 0.25];

    // keep the DP small: best 150 by value-per-taka
    cands.sort((a, b) => (unitValue(b) / b.sellPrice).compareTo(unitValue(a) / a.sellPrice));
    final pool = cands.take(150).toList();

    // Work in 0.1-taka units (0.5 for very large budgets to keep memory small).
    // Prices round UP, so the basket can never exceed the budget.
    final unitsPerTaka = remaining <= 3000 ? 10 : 2;
    final cap = (remaining * unitsPerTaka).floor();
    final copies = <_Copy>[];
    for (var i = 0; i < pool.length; i++) {
      final p = pool[i];
      final w = (p.sellPrice * unitsPerTaka - 1e-9).ceil();
      if (w > cap) continue;
      final maxQ = p.stock < _maxQty ? p.stock : _maxQty;
      for (var k = 0; k < maxQ; k++) {
        final v = (unitValue(p) * scale * decay[k]).round();
        if (v <= 0) continue;
        copies.add(_Copy(i, w, v));
      }
    }

    final best = List<int>.filled(cap + 1, 0);
    final take = <Uint8List>[];
    for (final c in copies) {
      final t = Uint8List(cap + 1);
      for (var j = cap; j >= c.w; j--) {
        final v = best[j - c.w] + c.v;
        if (v > best[j]) {
          best[j] = v;
          t[j] = 1;
        }
      }
      take.add(t);
    }

    final counts = <int, int>{};
    var j = cap;
    for (var idx = copies.length - 1; idx >= 0; idx--) {
      if (take[idx][j] == 1) {
        counts[copies[idx].idx] = (counts[copies[idx].idx] ?? 0) + 1;
        j -= copies[idx].w;
      }
    }

    final picked = <AdvisorLine>[
      for (final e in counts.entries) AdvisorLine(pool[e.key], e.value),
    ]..sort((a, b) => b.profit.compareTo(a.profit));

    return AdvisorResult(title, note, [...lines, ...picked]);
  }

  /// Same generic (name + strength), in stock, earning more per unit than [p].
  static List<Product> alternatives(Product p, List<Product> all) {
    final g = p.generic.trim().toLowerCase();
    if (g.isEmpty) return const [];
    final out = all
        .where((x) =>
            x.id != p.id &&
            x.stock > 0 &&
            !x.isExpired &&
            x.generic.trim().toLowerCase() == g &&
            x.margin > p.margin)
        .toList()
      ..sort((a, b) => b.margin.compareTo(a.margin));
    return out.take(3).toList();
  }
}
