import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../db.dart';
import '../models.dart';
import '../ui.dart';

/// Stock IN / OUT dialog. Returns a short log line (e.g. "+10  Napa 500") or null if cancelled.
Future<String?> showStockDialog(BuildContext context, Product p, {required bool isIn}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _StockDialog(product: p, isIn: isIn),
  );
}

class _StockDialog extends StatefulWidget {
  const _StockDialog({required this.product, required this.isIn});
  final Product product;
  final bool isIn;

  @override
  State<_StockDialog> createState() => _StockDialogState();
}

class _StockDialogState extends State<_StockDialog> {
  late final TextEditingController _qty = TextEditingController(text: '1');
  late final TextEditingController _buy = TextEditingController(text: plain(widget.product.buyPrice));
  String? _expiry;
  int? _supplierId;
  bool _credit = false;
  String _reason = 'Damaged';
  String? _err;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _expiry = widget.product.expiry;
    _supplierId = widget.product.supplierId;
  }

  @override
  void dispose() {
    _qty.dispose();
    _buy.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = (_expiry == null ? null : DateTime.tryParse(_expiry!)) ?? DateTime(now.year + 1, now.month, now.day);
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _expiry = DateFormat('yyyy-MM-dd').format(d));
  }

  Future<void> _apply() async {
    final qty = int.tryParse(_qty.text.trim()) ?? 0;
    if (qty <= 0) {
      setState(() => _err = 'Enter a quantity above 0');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    final state = context.read<AppState>();
    final p = widget.product;
    try {
      if (widget.isIn) {
        await Db.I.stockIn(
          productId: p.id!,
          qty: qty,
          buyPrice: double.tryParse(_buy.text.trim()),
          expiry: _expiry,
          supplierId: _supplierId,
          onCredit: _credit && _supplierId != null,
        );
      } else {
        await Db.I.stockOut(productId: p.id!, qty: qty, reason: _reason.toLowerCase());
      }
      await state.reload();
      if (!mounted) return;
      final sign = widget.isIn ? '+' : '-';
      Navigator.pop(context, '$sign$qty  ${p.name}');
    } on StockException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _err = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final suppliers = context.read<AppState>().suppliers;
    return AlertDialog(
      title: Text(widget.isIn ? 'Stock IN' : 'Stock OUT'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            Text('In stock now: ${p.stock}', style: const TextStyle(color: kMuted)),
            const SizedBox(height: 14),
            TextField(
              controller: _qty,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: dec('Quantity'),
            ),
            if (widget.isIn) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _buy,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: dec('Buying price (per unit)', prefix: '৳'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.event_outlined),
                label: Text(_expiry == null ? 'Set expiry date' : 'Expiry: $_expiry'),
              ),
              if (suppliers.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text('Supplier', style: TextStyle(color: kMuted, fontSize: 12)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    ChoiceChip(
                      label: const Text('None'),
                      selected: _supplierId == null,
                      onSelected: (_) => setState(() {
                        _supplierId = null;
                        _credit = false;
                      }),
                    ),
                    for (final s in suppliers)
                      ChoiceChip(
                        label: Text(s.name),
                        selected: _supplierId == s.id,
                        onSelected: (_) => setState(() => _supplierId = s.id),
                      ),
                  ],
                ),
                if (_supplierId != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Bought on credit'),
                    subtitle: const Text('Adds the cost to this supplier\'s due'),
                    value: _credit,
                    onChanged: (v) => setState(() => _credit = v),
                  ),
              ],
            ] else ...[
              const SizedBox(height: 12),
              const Text('Reason', style: TextStyle(color: kMuted, fontSize: 12)),
              const SizedBox(height: 4),
              ChipPicker(
                options: const ['Damaged', 'Expired', 'Returned', 'Other'],
                selected: _reason,
                onSelected: (v) => setState(() => _reason = v),
              ),
              const SizedBox(height: 6),
              const Text(
                'Damaged and Expired are counted as a loss in your reports.',
                style: TextStyle(color: kMuted, fontSize: 11),
              ),
            ],
            if (_err != null) ...[
              const SizedBox(height: 10),
              Text(_err!, style: const TextStyle(color: kRed)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: _busy ? null : _apply,
          child: Text(widget.isIn ? 'Add stock' : 'Remove stock'),
        ),
      ],
    );
  }
}
