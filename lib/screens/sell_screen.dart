import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../ui.dart';
import '../widgets/smart_scanner.dart';
import 'product_form.dart';

class SellScreen extends StatefulWidget {
  const SellScreen({super.key});

  @override
  State<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends State<SellScreen> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _onCode(String code) {
    final s = context.read<AppState>();
    final p = s.byBarcode(code);
    if (p == null) {
      toast(
        context,
        'Unknown barcode $code',
        error: true,
        actionLabel: 'ADD',
        onAction: () => push<bool>(context, ProductFormPage(barcode: code)),
      );
      return;
    }
    final err = s.addToCart(p);
    toast(context, err ?? 'Added ${p.name}', error: err != null);
  }

  /// Enter pressed: works with USB / Bluetooth barcode scanners that "type" the code.
  void _submit(String text) {
    final s = context.read<AppState>();
    final exact = s.byBarcode(text);
    final results = s.search(text);
    final p = exact ?? (results.length == 1 ? results.first : null);
    if (p == null) return;
    final err = s.addToCart(p);
    toast(context, err ?? 'Added ${p.name}', error: err != null);
    setState(_q.clear);
    FocusScope.of(context).unfocus();
  }

  Future<void> _checkout() async {
    final s = context.read<AppState>();
    final total = s.total;
    final profit = s.cartProfit;
    final err = await s.checkout();
    if (!mounted) return;
    if (err != null) {
      toast(context, err, error: true);
    } else {
      toast(context, 'Sale saved  -  ${tk(total)}  (profit ${tk(profit)})');
    }
  }

  Widget _resultTile(Product p, AppState s) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        onTap: () {
          final err = s.addToCart(p);
          toast(context, err ?? 'Added ${p.name}', error: err != null);
          if (err == null) {
            setState(_q.clear);
            FocusScope.of(context).unfocus();
          }
        },
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(
                p.generic.isEmpty ? p.category : p.generic,
                style: const TextStyle(color: kMuted, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Wrap(spacing: 6, children: [
                if (p.rx) const Tag('Rx', color: kAmber),
                if (p.isExpired) const Tag('EXPIRED', color: kRed),
                if (p.stock <= 0) const Tag('OUT', color: kRed),
              ]),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(tk(p.sellPrice), style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('Stock ${p.stock}', style: TextStyle(color: p.stock <= 0 ? kRed : kMuted, fontSize: 12)),
          ]),
          const SizedBox(width: 8),
          const Icon(Icons.add_circle, color: kAccent),
        ]),
      ),
    );
  }

  Widget _cartTile(CartLine l, AppState s) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.product.name, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text('${tk(l.price)} each', style: const TextStyle(color: kMuted, fontSize: 12)),
            ]),
          ),
          IconButton(
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: () => s.changeQty(l, -1),
          ),
          SizedBox(
            width: 26,
            child: Text('${l.qty}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () {
              final before = l.qty;
              s.changeQty(l, 1);
              if (l.qty == before) toast(context, 'No more stock of ${l.product.name}', error: true);
            },
          ),
          SizedBox(
            width: 64,
            child: Text(tk(l.total), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }

  Widget _bar(AppState s) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: kPanel,
        border: Border(top: BorderSide(color: kBorder)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const Text('Subtotal', style: TextStyle(color: kMuted)),
          const Spacer(),
          Text(tk(s.subtotal)),
        ]),
        InkWell(
          onTap: () async {
            final v = await askNumber(context, 'Discount', initial: s.discount == 0 ? null : s.discount);
            if (v != null) s.setDiscount(v);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              const Text('Discount', style: TextStyle(color: kMuted)),
              const SizedBox(width: 4),
              const Icon(Icons.edit, size: 13, color: kMuted),
              const Spacer(),
              Text(s.discountApplied == 0 ? '-' : '-${tk(s.discountApplied)}', style: const TextStyle(color: kAmber)),
            ]),
          ),
        ),
        Row(children: [
          const Text('Total', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const Spacer(),
          Text(tk(s.total), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: kAccent)),
        ]),
        Row(children: [
          Text('Profit on this sale', style: TextStyle(color: kMuted.withValues(alpha: 0.9), fontSize: 12)),
          const Spacer(),
          Text(tk(s.cartProfit), style: TextStyle(color: s.cartProfit < 0 ? kRed : kGreen, fontSize: 12)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          OutlinedButton(onPressed: s.cart.isEmpty ? null : s.clearCart, child: const Text('Clear')),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              onPressed: s.cart.isEmpty ? null : _checkout,
              icon: const Icon(Icons.check_circle_outline),
              label: Text('Checkout  (${s.cartCount})'),
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
            ),
          ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final typing = _q.text.trim().isNotEmpty;
    final results = s.search(_q.text);
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;

    final Widget body;
    if (typing) {
      body = results.isEmpty
          ? const Empty('No product found.', icon: Icons.search_off)
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              itemCount: results.length,
              itemBuilder: (_, i) => _resultTile(results[i], s),
            );
    } else if (s.cart.isEmpty) {
      if (s.products.isEmpty) {
        body = const Empty('Add products in the Stock tab first.', icon: Icons.shopping_cart_outlined);
      } else {
        final all = [...s.products]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        body = ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          itemCount: all.length + 1,
          itemBuilder: (_, i) => i == 0
              ? const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('Scan a box, or tap a medicine to add it to the bill.', style: TextStyle(color: kMuted, fontSize: 12)),
                )
              : _resultTile(all[i - 1], s),
        );
      }
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        children: [for (final l in s.cart) _cartTile(l, s)],
      );
    }

    return Column(
      children: [
        // the camera sleeps until the phone is moved; hidden while the keyboard is open
        if (!keyboardOpen)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SmartScanner(height: 170, onCode: _onCode),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, keyboardOpen ? 4 : 0, 16, 8),
          child: TextField(
            controller: _q,
            onChanged: (_) => setState(() {}),
            onSubmitted: _submit,
            textInputAction: TextInputAction.search,
            decoration: dec(
              'Search name, generic or barcode',
              icon: Icons.search,
              suffix: typing ? IconButton(icon: const Icon(Icons.close), onPressed: () => setState(_q.clear)) : null,
            ),
          ),
        ),
        Expanded(child: body),
        if (!keyboardOpen) _bar(s),
      ],
    );
  }
}
