class Product {
  int? id;
  String name;
  String generic; // generic name + strength, e.g. "Paracetamol 500mg"
  String? barcode;
  String category;
  double buyPrice;
  double sellPrice;
  int stock;
  int minStock;
  String? expiry; // yyyy-MM-dd
  int? supplierId;
  bool rx; // prescription-only

  Product({
    this.id,
    required this.name,
    this.generic = '',
    this.barcode,
    this.category = 'Other',
    this.buyPrice = 0,
    this.sellPrice = 0,
    this.stock = 0,
    this.minStock = 5,
    this.expiry,
    this.supplierId,
    this.rx = false,
  });

  double get margin => sellPrice - buyPrice;
  double get marginPct => sellPrice <= 0 ? 0 : margin / sellPrice * 100;

  int? get daysToExpiry {
    final e = expiry == null ? null : DateTime.tryParse(expiry!);
    if (e == null) return null;
    final now = DateTime.now();
    return e.difference(DateTime(now.year, now.month, now.day)).inDays;
  }

  bool get isExpired {
    final d = daysToExpiry;
    return d != null && d < 0;
  }

  bool get isExpiringSoon {
    final d = daysToExpiry;
    return d != null && d >= 0 && d <= 90;
  }

  bool get isLow => stock <= minStock;

  Map<String, Object?> toMap() => {
        'name': name,
        'generic': generic,
        'barcode': barcode,
        'category': category,
        'buy_price': buyPrice,
        'sell_price': sellPrice,
        'stock': stock,
        'min_stock': minStock,
        'expiry': expiry,
        'supplier_id': supplierId,
        'rx': rx ? 1 : 0,
      };

  factory Product.fromMap(Map<String, Object?> m) => Product(
        id: m['id'] as int?,
        name: m['name'] as String,
        generic: (m['generic'] as String?) ?? '',
        barcode: m['barcode'] as String?,
        category: (m['category'] as String?) ?? 'Other',
        buyPrice: ((m['buy_price'] as num?) ?? 0).toDouble(),
        sellPrice: ((m['sell_price'] as num?) ?? 0).toDouble(),
        stock: ((m['stock'] as num?) ?? 0).toInt(),
        minStock: ((m['min_stock'] as num?) ?? 5).toInt(),
        expiry: m['expiry'] as String?,
        supplierId: m['supplier_id'] as int?,
        rx: ((m['rx'] as num?) ?? 0) != 0,
      );
}

class Supplier {
  int? id;
  String name;
  String phone;
  double due;
  Supplier({this.id, required this.name, this.phone = '', this.due = 0});

  factory Supplier.fromMap(Map<String, Object?> m) => Supplier(
        id: m['id'] as int?,
        name: m['name'] as String,
        phone: (m['phone'] as String?) ?? '',
        due: ((m['due'] as num?) ?? 0).toDouble(),
      );
}

class Expense {
  int? id;
  DateTime ts;
  String category;
  double amount;
  String note;
  Expense({this.id, required this.ts, required this.category, required this.amount, this.note = ''});

  factory Expense.fromMap(Map<String, Object?> m) => Expense(
        id: m['id'] as int?,
        ts: DateTime.fromMillisecondsSinceEpoch(m['ts'] as int),
        category: m['category'] as String,
        amount: ((m['amount'] as num?) ?? 0).toDouble(),
        note: (m['note'] as String?) ?? '',
      );
}

class CartLine {
  Product product;
  int qty;
  double price;
  CartLine({required this.product, required this.qty, required this.price});

  double get total => qty * price;
  double get profit => (price - product.buyPrice) * qty;
}

class DayPoint {
  final DateTime day;
  double revenue = 0;
  double profit = 0;
  DayPoint(this.day);
}

class TopItem {
  final String name;
  final int qty;
  final double profit;
  TopItem(this.name, this.qty, this.profit);
}

class SaleRow {
  final int id;
  final DateTime ts;
  final double total;
  final double cost;
  SaleRow(this.id, this.ts, this.total, this.cost);
  double get profit => total - cost;
}

class ReportData {
  final double revenue;
  final double cogs;
  final double expenses;
  final double writeOffs;
  final int salesCount;
  final List<DayPoint> days;
  final List<TopItem> top;
  final Map<String, double> expenseByCat;
  final List<SaleRow> recent;
  final double stockCost;
  final double stockRetail;
  final double supplierDue;

  ReportData({
    required this.revenue,
    required this.cogs,
    required this.expenses,
    required this.writeOffs,
    required this.salesCount,
    required this.days,
    required this.top,
    required this.expenseByCat,
    required this.recent,
    required this.stockCost,
    required this.stockRetail,
    required this.supplierDue,
  });

  double get gross => revenue - cogs;
  double get net => gross - expenses - writeOffs;
  double get marginPct => revenue <= 0 ? 0 : gross / revenue * 100;
  double get avgBasket => salesCount == 0 ? 0 : revenue / salesCount;
}
