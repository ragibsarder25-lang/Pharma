import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../db.dart';
import '../models.dart';
import '../ui.dart';
import 'product_form.dart';
import 'scan_stock_page.dart';
import 'stock_dialog.dart';

class StockScreen extends StatefulWidget {
  const StockScreen({super.key});

  @override
  State<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends State<StockScreen> {
  final _q = TextEditingController();
  String _filter = 'All';
  static const _filters = ['All', 'Low', 'Out', 'Expiring'];

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  List<Product> _visible(AppState s) {
    Iterable<Product> list = s.products;
    switch (_filter) {
      case 'Low':
        list = list.where((p) => p.stock > 0 && p.isLow);
      case 'Out':
        list = list.where((p) => p.stock <= 0);
      case 'Expiring':
        list = list.where((p) => p.stock > 0 && (p.isExpired || p.isExpiringSoon));
    }
    final q = _q.text.trim();
    if (q.isNotEmpty) {
      final found = s.search(q, limit: 500).map((p) => p.id).toSet();
      list = list.where((p) => found.contains(p.id));
    }
    return list.toList();
  }

  void _sheet(Product p) {
    final s = context.read<AppState>();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kPanel,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final sup = s.supplierById(p.supplierId);
        Widget kv(String k, String v, {Color? color}) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                SizedBox(width: 110, child: Text(k, style: const TextStyle(color: kMuted))),
                Expanded(child: Text(v, style: TextStyle(color: color, fontWeight: FontWeight.w600))),
              ]),
            );
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                if (p.generic.isNotEmpty) Text(p.generic, style: const TextStyle(color: kMuted)),
                const SizedBox(height: 8),
                Wrap(spacing: 6, children: [
                  Tag(p.category, color: kAccent),
                  if (p.rx) const Tag('Rx only', color: kAmber),
                  if (p.isExpired) const Tag('EXPIRED', color: kRed),
                  if (p.isExpiringSoon) Tag('Expires in ${p.daysToExpiry} days', color: kAmber),
                ]),
                const SizedBox(height: 12),
                kv('Barcode', p.barcode ?? '-'),
                kv('In stock', '${p.stock}  (alert at ${p.minStock})', color: p.isLow ? kAmber : null),
                kv('Buy / Sell', '${tk(p.buyPrice)}  /  ${tk(p.sellPrice)}'),
                kv('Margin', '${tk(p.margin)}  (${p.marginPct.toStringAsFixed(1)}%)', color: p.margin < 0 ? kRed : kGreen),
                kv('Expiry', p.expiry ?? '-'),
                kv('Supplier', sup?.name ?? '-'),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        showStockDialog(context, p, isIn: true);
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Stock IN'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        showStockDialog(context, p, isIn: false);
                      },
                      icon: const Icon(Icons.remove),
                      label: const Text('Stock OUT'),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        push<bool>(context, ProductFormPage(product: p));
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit'),
                    ),
                  ),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        final err = s.addToCart(p);
                        toast(context, err ?? 'Added ${p.name} to cart', error: err != null);
                      },
                      icon: const Icon(Icons.add_shopping_cart),
                      label: const Text('Sell'),
                    ),
                  ),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        final ok = await confirm(context, 'Delete ${p.name}?', 'Past sales keep their records.', yes: 'Delete');
                        if (!ok) return;
                        await Db.I.deleteProduct(p.id!);
                        await s.reload();
                      },
                      style: TextButton.styleFrom(foregroundColor: kRed),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete'),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _tile(Product p) {
    final Color stockColor = p.stock <= 0 ? kRed : (p.isLow ? kAmber : kMuted);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        onTap: () => _sheet(p),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
              const SizedBox(height: 2),
              Text(
                p.generic.isEmpty ? p.category : '${p.generic}  -  ${p.category}',
                style: const TextStyle(color: kMuted, fontSize: 12),
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 4, children: [
                if (p.rx) const Tag('Rx', color: kAmber),
                if (p.isExpired) const Tag('EXPIRED', color: kRed),
                if (p.isExpiringSoon) Tag('${p.daysToExpiry}d to expiry', color: kAmber),
                if (p.stock > 0 && p.isLow) const Tag('LOW', color: kAmber),
                if (p.stock <= 0) const Tag('OUT', color: kRed),
              ]),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(tk(p.sellPrice), style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('Stock ${p.stock}', style: TextStyle(color: stockColor, fontSize: 12)),
            Text('+${tk(p.margin)}', style: TextStyle(color: p.margin < 0 ? kRed : kGreen, fontSize: 11)),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final list = _visible(s);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Column(
        children: [
          TextField(
            controller: _q,
            onChanged: (_) => setState(() {}),
            decoration: dec(
              'Search name, generic or barcode',
              icon: Icons.search,
              suffix: _q.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(_q.clear),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => push<bool>(context, const ProductFormPage()),
                icon: const Icon(Icons.add),
                label: const Text('Add'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () => push<void>(context, const ScanStockPage(isIn: true)),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Scan IN'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => push<void>(context, const ScanStockPage(isIn: false)),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Scan OUT'),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: ChipPicker(options: _filters, selected: _filter, onSelected: (v) => setState(() => _filter = v)),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: s.products.isEmpty
                ? const Empty('No products yet.\nTap Add, or Scan IN to add stock by barcode.', icon: Icons.inventory_2_outlined)
                : list.isEmpty
                    ? const Empty('Nothing matches.', icon: Icons.search_off)
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 16),
                        itemCount: list.length,
                        itemBuilder: (_, i) => _tile(list[i]),
                      ),
          ),
        ],
      ),
    );
  }
}
