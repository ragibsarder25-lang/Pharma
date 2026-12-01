import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../db.dart';
import '../models.dart';
import '../ui.dart';

class SuppliersScreen extends StatelessWidget {
  const SuppliersScreen({super.key});

  Future<void> _edit(BuildContext context, {Supplier? existing}) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final phone = TextEditingController(text: existing?.phone ?? '');
    final state = context.read<AppState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'New supplier' : 'Edit supplier'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, autofocus: true, textCapitalization: TextCapitalization.words, decoration: dec('Supplier / company name')),
          const SizedBox(height: 10),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: dec('Phone (optional)', icon: Icons.phone_outlined)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    await Db.I.saveSupplier(Supplier(
      id: existing?.id,
      name: name.text.trim(),
      phone: phone.text.trim(),
      due: existing?.due ?? 0,
    ));
    await state.reload();
  }

  void _sheet(BuildContext context, Supplier sp) {
    final state = context.read<AppState>();
    final items = state.products.where((p) => p.supplierId == sp.id).length;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kPanel,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(sp.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          if (sp.phone.isNotEmpty) Text(sp.phone, style: const TextStyle(color: kMuted)),
          const SizedBox(height: 10),
          Text('$items product${items == 1 ? '' : 's'} linked', style: const TextStyle(color: kMuted)),
          const SizedBox(height: 4),
          Text(
            sp.due > 0 ? 'You owe ${tk(sp.due)}' : 'Nothing owed',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: sp.due > 0 ? kAmber : kGreen),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: sp.due <= 0
                    ? null
                    : () async {
                        Navigator.pop(ctx);
                        final v = await askNumber(context, 'Payment to ${sp.name}', initial: sp.due);
                        if (v == null || v <= 0) return;
                        await Db.I.paySupplier(sp.id!, v);
                        await state.reload();
                      },
                icon: const Icon(Icons.payments_outlined),
                label: const Text('Pay due'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: 'Edit',
              onPressed: () {
                Navigator.pop(ctx);
                _edit(context, existing: sp);
              },
              icon: const Icon(Icons.edit_outlined),
            ),
            const SizedBox(width: 4),
            IconButton.outlined(
              tooltip: 'Delete',
              color: kRed,
              onPressed: () async {
                Navigator.pop(ctx);
                final ok = await confirm(context, 'Delete ${sp.name}?', 'Linked products will have no supplier.', yes: 'Delete');
                if (!ok) return;
                await Db.I.deleteSupplier(sp.id!);
                await state.reload();
              },
              icon: const Icon(Icons.delete_outline),
            ),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final totalDue = s.suppliers.fold(0.0, (a, x) => a + x.due);

    return Scaffold(
      appBar: AppBar(title: const Text('Suppliers')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context),
        icon: const Icon(Icons.add),
        label: const Text('Supplier'),
      ),
      body: s.suppliers.isEmpty
          ? const Empty('No suppliers yet.\nAdd the companies you buy from, then pick them when you stock in.', icon: Icons.local_shipping_outlined)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
              children: [
                StatTile(
                  label: 'Total owed to suppliers',
                  value: tk(totalDue),
                  icon: Icons.account_balance_outlined,
                  color: totalDue > 0 ? kAmber : kGreen,
                ),
                const SizedBox(height: 12),
                for (final sp in s.suppliers)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Panel(
                      onTap: () => _sheet(context, sp),
                      child: Row(children: [
                        const Icon(Icons.storefront_outlined, color: kMuted),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(sp.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                            if (sp.phone.isNotEmpty) Text(sp.phone, style: const TextStyle(color: kMuted, fontSize: 12)),
                          ]),
                        ),
                        Text(
                          sp.due > 0 ? tk(sp.due) : 'Clear',
                          style: TextStyle(color: sp.due > 0 ? kAmber : kGreen, fontWeight: FontWeight.w700),
                        ),
                      ]),
                    ),
                  ),
              ],
            ),
    );
  }
}
