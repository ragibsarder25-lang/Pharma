import 'package:flutter/foundation.dart';

import 'db.dart';
import 'models.dart';

class AppState extends ChangeNotifier {
  List<Product> products = [];
  List<Supplier> suppliers = [];
  final List<CartLine> cart = [];
  double discount = 0;

  int tab = 0;
  int tick = 0; // bumped on every data change so report screens reload
  bool ready = false;
  String shopName = 'My Pharmacy';
  double monthlyRent = 0;

  Future<void> init() async {
    await reload();
    ready = true;
    notifyListeners();
  }

  Future<void> reload() async {
    products = await Db.I.products();
    suppliers = await Db.I.suppliers();
    shopName = await Db.I.setting('shop_name') ?? 'My Pharmacy';
    monthlyRent = double.tryParse(await Db.I.setting('monthly_rent') ?? '') ?? 0;

    // keep cart lines pointing at fresh product rows; drop deleted products
    cart.removeWhere((l) => !products.any((p) => p.id == l.product.id));
    for (final l in cart) {
      l.product = products.firstWhere((p) => p.id == l.product.id);
    }
    tick++;
    notifyListeners();
  }

  void goTo(int i) {
    tab = i;
    notifyListeners();
  }

  Future<void> setShopName(String name) async {
    await Db.I.setSetting('shop_name', name);
    await reload();
  }

  Future<void> setMonthlyRent(double v) async {
    await Db.I.setSetting('monthly_rent', v.toString());
    await reload();
  }

  // ------------------------------------------------------------------ lookup
  Product? byBarcode(String code) {
    final c = code.trim();
    for (final p in products) {
      if (p.barcode != null && p.barcode == c) return p;
    }
    return null;
  }

  Supplier? supplierById(int? id) {
    if (id == null) return null;
    for (final s in suppliers) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Search by name, generic name or barcode (partial match, case-insensitive).
  List<Product> search(String q, {int limit = 40}) {
    final s = q.trim().toLowerCase();
    if (s.isEmpty) return const [];
    final starts = <Product>[];
    final contains = <Product>[];
    for (final p in products) {
      final n = p.name.toLowerCase();
      final g = p.generic.toLowerCase();
      final b = (p.barcode ?? '').toLowerCase();
      if (b == s || n.startsWith(s)) {
        starts.add(p);
      } else if (n.contains(s) || g.contains(s) || b.contains(s)) {
        contains.add(p);
      }
    }
    return [...starts, ...contains].take(limit).toList();
  }

  // -------------------------------------------------------------------- cart
  /// Returns an error message, or null if the item was added.
  String? addToCart(Product p, {int qty = 1}) {
    if (p.isExpired) return '${p.name} expired on ${p.expiry} - cannot sell';
    final existing = cart.where((l) => l.product.id == p.id).toList();
    final have = existing.isEmpty ? 0 : existing.first.qty;
    if (have + qty > p.stock) {
      return p.stock <= 0 ? '${p.name} is out of stock' : 'Only ${p.stock} of ${p.name} in stock';
    }
    if (existing.isEmpty) {
      cart.add(CartLine(product: p, qty: qty, price: p.sellPrice));
    } else {
      existing.first.qty += qty;
    }
    notifyListeners();
    return null;
  }

  void changeQty(CartLine l, int delta) {
    final q = l.qty + delta;
    if (q <= 0) {
      cart.remove(l);
    } else if (q <= l.product.stock) {
      l.qty = q;
    }
    notifyListeners();
  }

  void removeLine(CartLine l) {
    cart.remove(l);
    notifyListeners();
  }

  void clearCart() {
    cart.clear();
    discount = 0;
    notifyListeners();
  }

  void setDiscount(double v) {
    discount = v < 0 ? 0 : v;
    notifyListeners();
  }

  double get subtotal => cart.fold(0.0, (a, l) => a + l.total);
  double get cartCost => cart.fold(0.0, (a, l) => a + l.product.buyPrice * l.qty);
  double get discountApplied => discount > subtotal ? subtotal : discount;
  double get total => subtotal - discountApplied;
  double get cartProfit => total - cartCost;
  int get cartCount => cart.fold(0, (a, l) => a + l.qty);

  /// Returns an error message, or null on success.
  Future<String?> checkout() async {
    if (cart.isEmpty) return 'Cart is empty';
    try {
      await Db.I.checkout(cart, discount);
    } on StockException catch (e) {
      return e.message;
    }
    cart.clear();
    discount = 0;
    await reload();
    return null;
  }
}
