import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../db.dart';
import '../models.dart';
import '../ui.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  static const _labels = ['Today', '7 days', '30 days', 'This month'];
  int _period = 1;
  int _tick = -1;
  Future<ReportData>? _f;

  Future<ReportData> _load() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final end = DateTime(now.year, now.month, now.day + 1);
    final from = switch (_period) {
      0 => today,
      1 => DateTime(now.year, now.month, now.day - 6),
      2 => DateTime(now.year, now.month, now.day - 29),
      _ => DateTime(now.year, now.month, 1),
    };
    return Db.I.report(from, end);
  }

  Widget _row(String label, double v, {Color? color, bool bold = false, String sign = ''}) {
    final style = TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w500, color: color, fontSize: bold ? 16 : 14);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(child: Text(label, style: style)),
        Text('$sign${tk(v)}', style: style),
      ]),
    );
  }

  Widget _pair(Widget a, Widget b) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: b)]),
      );

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (_f == null || _tick != s.tick) {
      _tick = s.tick;
      _f = _load();
    }
    final lowCount = s.products.where((p) => p.stock > 0 && p.isLow).length;
    final outCount = s.products.where((p) => p.stock <= 0).length;
    final expCount = s.products.where((p) => p.stock > 0 && (p.isExpired || p.isExpiringSoon)).length;

    return FutureBuilder<ReportData>(
      future: _f,
      builder: (context, snap) {
        if (snap.hasError) {
          return Empty('Could not load report.\n${snap.error}', icon: Icons.error_outline);
        }
        final r = snap.data;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            ChipPicker(
              options: _labels,
              selected: _labels[_period],
              onSelected: (v) => setState(() {
                _period = _labels.indexOf(v);
                _f = _load();
              }),
            ),
            const SizedBox(height: 12),
            if (r == null)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else ...[
              _pair(
                StatTile(label: 'Revenue', value: tk(r.revenue), icon: Icons.payments_outlined, color: kAccent),
                StatTile(label: 'Gross profit', value: tk(r.gross), icon: Icons.trending_up, color: kGreen, sub: '${r.marginPct.toStringAsFixed(1)}% margin'),
              ),
              _pair(
                StatTile(
                  label: 'Net profit',
                  value: tk(r.net),
                  icon: Icons.account_balance_wallet_outlined,
                  color: r.net < 0 ? kRed : kGreen,
                  sub: 'after rent & expenses',
                ),
                StatTile(label: 'Sales', value: '${r.salesCount}', icon: Icons.receipt_outlined, sub: 'avg ${tk(r.avgBasket)}'),
              ),
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Expanded(child: Text('Daily revenue & profit', style: TextStyle(fontWeight: FontWeight.w700))),
                    Container(width: 10, height: 10, decoration: BoxDecoration(color: kAccent.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(3))),
                    const SizedBox(width: 4),
                    const Text('Revenue', style: TextStyle(color: kMuted, fontSize: 11)),
                    const SizedBox(width: 10),
                    Container(width: 10, height: 10, decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(3))),
                    const SizedBox(width: 4),
                    const Text('Profit', style: TextStyle(color: kMuted, fontSize: 11)),
                  ]),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 170,
                    width: double.infinity,
                    child: CustomPaint(painter: BarChartPainter(r.days)),
                  ),
                ]),
              ),
              const SectionTitle('Profit breakdown'),
              Panel(
                child: Column(children: [
                  _row('Revenue', r.revenue),
                  _row('Cost of medicines sold', r.cogs, color: kMuted, sign: '- '),
                  const Divider(color: kBorder),
                  _row('Gross profit', r.gross, color: kGreen, bold: true),
                  _row('Rent & expenses', r.expenses, color: kMuted, sign: '- '),
                  _row('Damaged / expired stock', r.writeOffs, color: kMuted, sign: '- '),
                  const Divider(color: kBorder),
                  _row('Net profit', r.net, color: r.net < 0 ? kRed : kGreen, bold: true),
                ]),
              ),
              if (r.expenseByCat.isNotEmpty) ...[
                const SectionTitle('Where the expenses went'),
                Panel(
                  child: Column(children: [
                    for (final e in r.expenseByCat.entries)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(child: Text(e.key)),
                            Text(tk(e.value), style: const TextStyle(fontWeight: FontWeight.w600)),
                          ]),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: r.expenses <= 0 ? 0 : e.value / r.expenses,
                              minHeight: 6,
                              backgroundColor: kPanel2,
                              color: kAmber,
                            ),
                          ),
                        ]),
                      ),
                  ]),
                ),
              ],
              const SectionTitle('Top products by profit'),
              if (r.top.isEmpty)
                const Panel(child: Text('No sales in this period yet.', style: TextStyle(color: kMuted)))
              else
                Panel(
                  child: Column(children: [
                    for (var i = 0; i < r.top.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(children: [
                          SizedBox(width: 24, child: Text('${i + 1}', style: const TextStyle(color: kMuted))),
                          Expanded(child: Text(r.top[i].name, overflow: TextOverflow.ellipsis)),
                          Text('${r.top[i].qty} sold', style: const TextStyle(color: kMuted, fontSize: 12)),
                          const SizedBox(width: 12),
                          Text(tk(r.top[i].profit), style: const TextStyle(color: kGreen, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                  ]),
                ),
              const SectionTitle('Inventory & suppliers'),
              Panel(
                child: Column(children: [
                  _row('Stock value (at cost)', r.stockCost),
                  _row('Stock value (at selling price)', r.stockRetail),
                  _row('Profit locked in stock', r.stockRetail - r.stockCost, color: kGreen),
                  const Divider(color: kBorder),
                  _row('Owed to suppliers', r.supplierDue, color: r.supplierDue > 0 ? kAmber : null),
                  const Divider(color: kBorder),
                  Row(children: [
                    Expanded(child: Text('$lowCount low  -  $outCount out  -  $expCount expiring', style: const TextStyle(color: kMuted))),
                  ]),
                ]),
              ),
              const SectionTitle('Recent sales'),
              if (r.recent.isEmpty)
                const Panel(child: Text('Nothing sold in this period.', style: TextStyle(color: kMuted)))
              else
                Panel(
                  child: Column(children: [
                    for (final x in r.recent)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(children: [
                          Expanded(child: Text('#${x.id}  ${DateFormat('d MMM, h:mm a').format(x.ts)}', style: const TextStyle(color: kMuted, fontSize: 13))),
                          Text(tk(x.total), style: const TextStyle(fontWeight: FontWeight.w600)),
                          SizedBox(
                            width: 70,
                            child: Text('+${tk(x.profit)}', textAlign: TextAlign.right, style: const TextStyle(color: kGreen, fontSize: 12)),
                          ),
                        ]),
                      ),
                  ]),
                ),
            ],
          ],
        );
      },
    );
  }
}
