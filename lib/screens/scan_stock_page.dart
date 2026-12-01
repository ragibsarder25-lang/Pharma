import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../ui.dart';
import '../widgets/scanner_view.dart';
import 'product_form.dart';
import 'stock_dialog.dart';

/// Scan (or search) products one after another and add / remove stock.
class ScanStockPage extends StatefulWidget {
  const ScanStockPage({super.key, required this.isIn});
  final bool isIn;

  @override
  State<ScanStockPage> createState() => _ScanStockPageState();
}

class _ScanStockPageState extends State<ScanStockPage> {
  final _q = TextEditingController();
  final List<String> _log = [];
  bool _busy = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _handle(Product p) async {
    if (_busy) return;
    setState(() => _busy = true);
    final res = await showStockDialog(context, p, isIn: widget.isIn);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res != null) _log.insert(0, res);
      _q.clear();
    });
  }

  Future<void> _onCode(String code) async {
    if (_busy) return;
    final p = context.read<AppState>().byBarcode(code);
    if (p != null) {
      await _handle(p);
      return;
    }
    if (!widget.isIn) {
      toast(context, 'No product with barcode $code', error: true);
      return;
    }
    setState(() => _busy = true);
    final ok = await confirm(context, 'New barcode', 'No product has barcode $code yet. Create it now?', yes: 'Create');
    if (!mounted) return;
    if (ok) await push<bool>(context, ProductFormPage(barcode: code));
    if (!mounted) return;
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final results = s.search(_q.text, limit: 6);
    final label = widget.isIn ? 'Stock IN' : 'Stock OUT';

    return Scaffold(
      appBar: AppBar(title: Text('Scan  -  $label')),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          children: [
            ScannerView(height: 230, paused: _busy, onCode: _onCode),
            const SizedBox(height: 12),
            TextField(
              controller: _q,
              onChanged: (_) => setState(() {}),
              decoration: dec('Or type name / barcode', icon: Icons.search),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                children: [
                  for (final p in results)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(p.name),
                      subtitle: Text('${p.generic.isEmpty ? p.category : p.generic}  -  stock ${p.stock}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _handle(p),
                    ),
                  if (_log.isNotEmpty) ...[
                    const SectionTitle('Done this session'),
                    for (final l in _log)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text(l, style: TextStyle(color: l.startsWith('+') ? kGreen : kAmber)),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
