import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';

import '../app_state.dart';
import '../db.dart';
import '../models.dart';
import '../ui.dart';
import 'scan_once.dart';

/// Add a new product, or edit an existing one. Pops `true` when saved.
class ProductFormPage extends StatefulWidget {
  const ProductFormPage({super.key, this.product, this.barcode});
  final Product? product;
  final String? barcode;

  @override
  State<ProductFormPage> createState() => _ProductFormPageState();
}

class _ProductFormPageState extends State<ProductFormPage> {
  late final TextEditingController _name;
  late final TextEditingController _generic;
  late final TextEditingController _barcode;
  late final TextEditingController _buy;
  late final TextEditingController _sell;
  late final TextEditingController _stock;
  late final TextEditingController _min;
  String _category = 'Tablet';
  String? _expiry;
  int? _supplierId;
  bool _rx = false;
  bool _saving = false;

  bool get _edit => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _name = TextEditingController(text: p?.name ?? '');
    _generic = TextEditingController(text: p?.generic ?? '');
    _barcode = TextEditingController(text: p?.barcode ?? widget.barcode ?? '');
    _buy = TextEditingController(text: p == null ? '' : plain(p.buyPrice));
    _sell = TextEditingController(text: p == null ? '' : plain(p.sellPrice));
    _stock = TextEditingController(text: p == null ? '0' : p.stock.toString());
    _min = TextEditingController(text: p == null ? '5' : p.minStock.toString());
    _category = p?.category ?? 'Tablet';
    _expiry = p?.expiry;
    _supplierId = p?.supplierId;
    _rx = p?.rx ?? false;
  }

  @override
  void dispose() {
    for (final c in [_name, _generic, _barcode, _buy, _sell, _stock, _min]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _scan() async {
    final code = await push<String>(context, const ScanOncePage());
    if (code != null && mounted) setState(() => _barcode.text = code);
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

  Future<void> _save() async {
    final name = _name.text.trim();
    final buy = double.tryParse(_buy.text.trim()) ?? 0;
    final sell = double.tryParse(_sell.text.trim()) ?? 0;
    if (name.isEmpty) {
      toast(context, 'Enter the product name', error: true);
      return;
    }
    if (sell <= 0) {
      toast(context, 'Enter a selling price', error: true);
      return;
    }
    if (sell < buy) {
      final ok = await confirm(
        context,
        'Selling below cost',
        'The selling price is lower than the buying price, so every sale loses money. Save anyway?',
        yes: 'Save anyway',
      );
      if (!ok) return;
    }
    if (!mounted) return;

    setState(() => _saving = true);
    final barcode = _barcode.text.trim();
    final p = Product(
      id: widget.product?.id,
      name: name,
      generic: _generic.text.trim(),
      barcode: barcode.isEmpty ? null : barcode,
      category: _category,
      buyPrice: buy,
      sellPrice: sell,
      stock: int.tryParse(_stock.text.trim()) ?? 0,
      minStock: int.tryParse(_min.text.trim()) ?? 5,
      expiry: _expiry,
      supplierId: _supplierId,
      rx: _rx,
    );
    final state = context.read<AppState>();
    try {
      if (_edit) {
        await Db.I.updateProduct(p);
      } else {
        await Db.I.insertProduct(p);
      }
    } on DatabaseException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      toast(
        context,
        e.isUniqueConstraintError() ? 'That barcode already belongs to another product' : 'Could not save: $e',
        error: true,
      );
      return;
    }
    await state.reload();
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final suppliers = context.watch<AppState>().suppliers;
    final buy = double.tryParse(_buy.text.trim()) ?? 0;
    final sell = double.tryParse(_sell.text.trim()) ?? 0;
    final margin = sell - buy;
    final pct = sell <= 0 ? 0.0 : margin / sell * 100;

    return Scaffold(
      appBar: AppBar(title: Text(_edit ? 'Edit product' : 'New product')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: dec('Brand / product name')),
          const SizedBox(height: 12),
          TextField(
            controller: _generic,
            decoration: dec('Generic name + strength', hint: 'e.g. Paracetamol 500mg'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _barcode,
            decoration: dec(
              'Barcode (optional)',
              icon: Icons.qr_code_2,
              suffix: IconButton(icon: const Icon(Icons.qr_code_scanner), onPressed: _scan),
            ),
          ),
          const SectionTitle('Category'),
          ChipPicker(options: kCategories, selected: _category, onSelected: (v) => setState(() => _category = v)),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _buy,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: dec('Buy price', prefix: '৳'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _sell,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: dec('Sell price', prefix: '৳'),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Text(
            sell <= 0 ? 'Margin appears here' : 'Margin ${tk(margin)} per unit  (${pct.toStringAsFixed(1)}%)',
            style: TextStyle(color: margin < 0 ? kRed : kGreen, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _stock,
                enabled: !_edit,
                keyboardType: TextInputType.number,
                decoration: dec(_edit ? 'Stock (use IN/OUT)' : 'Opening stock'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _min,
                keyboardType: TextInputType.number,
                decoration: dec('Low-stock alert at'),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.event_outlined),
            label: Text(_expiry == null ? 'Set expiry date' : 'Expiry: $_expiry'),
          ),
          const SectionTitle('Supplier'),
          if (suppliers.isEmpty)
            const Text('No suppliers yet. Add them from the truck icon at the top.', style: TextStyle(color: kMuted))
          else
            Wrap(spacing: 8, runSpacing: 4, children: [
              ChoiceChip(
                label: const Text('None'),
                selected: _supplierId == null,
                onSelected: (_) => setState(() => _supplierId = null),
              ),
              for (final s in suppliers)
                ChoiceChip(
                  label: Text(s.name),
                  selected: _supplierId == s.id,
                  onSelected: (_) => setState(() => _supplierId = s.id),
                ),
            ]),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Prescription only (Rx)'),
            subtitle: const Text('The Advisor will never suggest this item on its own'),
            value: _rx,
            onChanged: (v) => setState(() => _rx = v),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(_edit ? 'Save changes' : 'Add product'),
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
          ),
        ],
      ),
    );
  }
}
