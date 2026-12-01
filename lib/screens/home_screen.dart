import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../db.dart';
import '../models.dart';
import '../ui.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tick = -1;
  Future<List<ReportData>>? _f;

  Future<List<ReportData>> _load() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final monthStart = DateTime(now.year, now.month, 1);
    return Future.wait([Db.I.report(today, tomorrow), Db.I.report(monthStart, tomorrow)]);
  }

  Widget _pair(Widget a, Widget b) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: b)]),
      );

  Widget _alertRow(Product p, String right, Color color, AppState s) {
    return InkWell(
      onTap: () => s.goTo(2),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Expanded(child: Text(p.name, overflow: TextOverflow.ellipsis)),
          Text(right, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 13)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (_f == null || _tick != s.tick) {
      _tick = s.tick;
      _f = _load();
    }

    final low = s.products.where((p) => p.isLow).toList()..sort((a, b) => a.stock.compareTo(b.stock));
    final exp = s.products.where((p) => p.stock > 0 && (p.isExpired || p.isExpiringSoon)).toList()
      ..sort((a, b) => (a.daysToExpiry ?? 0).compareTo(b.daysToExpiry ?? 0));

    return FutureBuilder<List<ReportData>>(
      future: _f,
      builder: (context, snap) {
        final today = snap.data?[0];
        final month = snap.data?[1];
        String v(double? x) => x == null ? '-' : tk(x);

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.shopName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  Text(DateFormat('EEEE, d MMMM').format(DateTime.now()), style: const TextStyle(color: kMuted)),
                ]),
              ),
              IconButton(
                tooltip: 'Rename shop',
                icon: const Icon(Icons.edit_outlined, size: 20),
                onPressed: () async {
                  final n = await askText(context, 'Shop name', initial: s.shopName);
                  if (n != null && n.isNotEmpty) await s.setShopName(n);
                },
              ),
            ]),
            const SizedBox(height: 14),
            if (s.products.isEmpty)
              Panel(
                color: kPanel2,
                onTap: () => s.goTo(2),
                child: const Row(children: [
                  Icon(Icons.rocket_launch_outlined, color: kAccent),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text('Start here: open the Stock tab and add your first medicines (or Scan IN to add by barcode).'),
                  ),
                ]),
              ),
            if (s.products.isEmpty) const SizedBox(height: 12),
            _pair(
              StatTile(label: 'Sales today', value: v(today?.revenue), icon: Icons.point_of_sale, color: kAccent, sub: '${today?.salesCount ?? 0} bills'),
              StatTile(label: 'Profit today', value: v(today?.gross), icon: Icons.trending_up, color: kGreen, sub: 'before expenses'),
            ),
            _pair(
              StatTile(label: 'Revenue this month', value: v(month?.revenue), icon: Icons.calendar_month_outlined),
              StatTile(
                label: 'Net profit this month',
                value: v(month?.net),
                icon: Icons.account_balance_wallet_outlined,
                color: (month?.net ?? 0) < 0 ? kRed : kGreen,
                sub: 'after rent & expenses',
              ),
            ),
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => s.goTo(1),
                  icon: const Icon(Icons.point_of_sale),
                  label: const Text('New sale'),
                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => s.goTo(3),
                  icon: const Icon(Icons.lightbulb_outline),
                  label: const Text('Advisor'),
                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                ),
              ),
            ]),
            SectionTitle(
              'Running low',
              trailing: low.isEmpty ? null : Tag('${low.length}', color: kAmber),
            ),
            Panel(
              child: low.isEmpty
                  ? const Text('Everything is above its alert level.', style: TextStyle(color: kMuted))
                  : Column(children: [
                      for (final p in low.take(5))
                        _alertRow(p, p.stock <= 0 ? 'OUT' : '${p.stock} left', p.stock <= 0 ? kRed : kAmber, s),
                    ]),
            ),
            SectionTitle(
              'Expiring or expired',
              trailing: exp.isEmpty ? null : Tag('${exp.length}', color: kRed),
            ),
            Panel(
              child: exp.isEmpty
                  ? const Text('Nothing expires in the next 90 days.', style: TextStyle(color: kMuted))
                  : Column(children: [
                      for (final p in exp.take(5))
                        _alertRow(
                          p,
                          p.isExpired ? 'EXPIRED (${p.stock})' : '${p.daysToExpiry}d  (${p.stock})',
                          p.isExpired ? kRed : kAmber,
                          s,
                        ),
                    ]),
            ),
          ],
        );
      },
    );
  }
}
