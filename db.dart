import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

class StockException implements Exception {
  final String message;
  StockException(this.message);
  @override
  String toString() => message;
}

double _d(Object? v) => (v as num?)?.toDouble() ?? 0;

class Db {
  Db._();
  static final Db I = Db._();

  Database? _db;

  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final path = p.join(await getDatabasesPath(), 'pharma_pos.db');
    return openDatabase(path, version: 1, onCreate: _create);
  }

  Future<void> _create(Database d, int version) async {
    await d.execute("""
      CREATE TABLE suppliers(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        due REAL NOT NULL DEFAULT 0)
    """);
    await d.execute("""
      CREATE TABLE products(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        generic TEXT NOT NULL DEFAULT '',
        barcode TEXT,
        category TEXT NOT NULL DEFAULT 'Other',
        buy_price REAL NOT NULL DEFAULT 0,
        sell_price REAL NOT NULL DEFAULT 0,
        stock INTEGER NOT NULL DEFAULT 0,
        min_stock INTEGER NOT NULL DEFAULT 5,
        expiry TEXT,
        supplier_id INTEGER,
        rx INTEGER NOT NULL DEFAULT 0)
    """);
    await d.execute('CREATE UNIQUE INDEX idx_products_barcode ON products(barcode)');
    await d.execute("""
      CREATE TABLE sales(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        ts INTEGER NOT NULL,
        subtotal REAL NOT NULL,
        discount REAL NOT NULL DEFAULT 0,
        total REAL NOT NULL,
        cost REAL NOT NULL)
    """);
    await d.execute('CREATE INDEX idx_sales_ts ON sales(ts)');
    await d.execute("""
      CREATE TABLE sale_items(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sale_id INTEGER NOT NULL,
        product_id INTEGER,
        name TEXT NOT NULL,
        qty INTEGER NOT NULL,
        price REAL NOT NULL,
        cost REAL NOT NULL)
    """);
    await d.execute("""
      CREATE TABLE stock_moves(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id INTEGER,
        ts INTEGER NOT NULL,
        qty INTEGER NOT NULL,
        type TEXT NOT NULL,
        unit_cost REAL NOT NULL DEFAULT 0,
        note TEXT)
    """);
    await d.execute("""
      CREATE TABLE expenses(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        ts INTEGER NOT NULL,
        category TEXT NOT NULL,
        amount REAL NOT NULL,
        note TEXT)
    """);
    await d.execute('CREATE INDEX idx_expenses_ts ON expenses(ts)');
    await d.execute('CREATE TABLE settings(k TEXT PRIMARY KEY, v TEXT)');
  }

  // ---------------------------------------------------------------- settings
  Future<String?> setting(String key) async {
    final d = await db;
    final rows = await d.query('settings', where: 'k = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['v'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    final d = await db;
    await d.insert('settings', {'k': key, 'v': value}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---------------------------------------------------------------- products
  Future<List<Product>> products() async {
    final d = await db;
    final rows = await d.query('products', orderBy: 'name COLLATE NOCASE');
    return rows.map(Product.fromMap).toList();
  }

  Future<int> insertProduct(Product pr) async {
    final d = await db;
    return d.transaction<int>((t) async {
      final id = await t.insert('products', pr.toMap());
      if (pr.stock > 0) {
        await t.insert('stock_moves', {
          'product_id': id,
          'ts': DateTime.now().millisecondsSinceEpoch,
          'qty': pr.stock,
          'type': 'in',
          'unit_cost': pr.buyPrice,
          'note': 'Opening stock',
        });
      }
      return id;
    });
  }

  Future<void> updateProduct(Product pr) async {
    final d = await db;
    await d.update('products', pr.toMap(), where: 'id = ?', whereArgs: [pr.id]);
  }

  Future<void> deleteProduct(int id) async {
    final d = await db;
    await d.delete('products', where: 'id = ?', whereArgs: [id]);
  }

  // ------------------------------------------------------------- stock in/out
  Future<void> stockIn({
    required int productId,
    required int qty,
    double? buyPrice,
    String? expiry,
    int? supplierId,
    bool onCredit = false,
  }) async {
    final d = await db;
    await d.transaction((t) async {
      final rows = await t.query('products', where: 'id = ?', whereArgs: [productId]);
      if (rows.isEmpty) throw StockException('Product not found');
      final cur = Product.fromMap(rows.first);
      final price = buyPrice ?? cur.buyPrice;
      await t.update(
        'products',
        {
          'stock': cur.stock + qty,
          'buy_price': price,
          if (expiry != null) 'expiry': expiry,
          if (supplierId != null) 'supplier_id': supplierId,
        },
        where: 'id = ?',
        whereArgs: [productId],
      );
      await t.insert('stock_moves', {
        'product_id': productId,
        'ts': DateTime.now().millisecondsSinceEpoch,
        'qty': qty,
        'type': 'in',
        'unit_cost': price,
        'note': onCredit ? 'On credit' : '',
      });
      if (onCredit && supplierId != null) {
        await t.rawUpdate('UPDATE suppliers SET due = due + ? WHERE id = ?', [qty * price, supplierId]);
      }
    });
  }

  /// [reason]: damaged | expired | returned | other. Damaged/expired count as a loss.
  Future<void> stockOut({required int productId, required int qty, required String reason}) async {
    final d = await db;
    await d.transaction((t) async {
      final rows = await t.query('products', where: 'id = ?', whereArgs: [productId]);
      if (rows.isEmpty) throw StockException('Product not found');
      final cur = Product.fromMap(rows.first);
      if (cur.stock < qty) throw StockException('Only ${cur.stock} in stock');
      await t.update('products', {'stock': cur.stock - qty}, where: 'id = ?', whereArgs: [productId]);
      await t.insert('stock_moves', {
        'product_id': productId,
        'ts': DateTime.now().millisecondsSinceEpoch,
        'qty': -qty,
        'type': reason,
        'unit_cost': cur.buyPrice,
        'note': '',
      });
    });
  }

  // ------------------------------------------------------------------- sales
  Future<int> checkout(List<CartLine> lines, double discount) async {
    final d = await db;
    return d.transaction<int>((t) async {
      double subtotal = 0, cost = 0;
      final fresh = <int, Product>{};
      for (final l in lines) {
        final rows = await t.query('products', where: 'id = ?', whereArgs: [l.product.id]);
        if (rows.isEmpty) throw StockException('${l.product.name} no longer exists');
        final cur = Product.fromMap(rows.first);
        if (cur.stock < l.qty) throw StockException('Only ${cur.stock} of ${cur.name} in stock');
        if (cur.isExpired) throw StockException('${cur.name} is expired');
        fresh[cur.id!] = cur;
        subtotal += l.price * l.qty;
        cost += cur.buyPrice * l.qty;
      }
      final disc = discount.clamp(0, subtotal).toDouble();
      final now = DateTime.now().millisecondsSinceEpoch;
      final saleId = await t.insert('sales', {
        'ts': now,
        'subtotal': subtotal,
        'discount': disc,
        'total': subtotal - disc,
        'cost': cost,
      });
      for (final l in lines) {
        final cur = fresh[l.product.id]!;
        await t.insert('sale_items', {
          'sale_id': saleId,
          'product_id': cur.id,
          'name': cur.name,
          'qty': l.qty,
          'price': l.price,
          'cost': cur.buyPrice,
        });
        await t.update('products', {'stock': cur.stock - l.qty}, where: 'id = ?', whereArgs: [cur.id]);
        await t.insert('stock_moves', {
          'product_id': cur.id,
          'ts': now,
          'qty': -l.qty,
          'type': 'sale',
          'unit_cost': cur.buyPrice,
          'note': 'Sale #$saleId',
        });
      }
      return saleId;
    });
  }

  /// product id -> units sold in the last [days] days
  Future<Map<int, int>> soldQty(int days) async {
    final d = await db;
    final since = DateTime.now().subtract(Duration(days: days)).millisecondsSinceEpoch;
    final rows = await d.rawQuery(
      """SELECT si.product_id AS pid, SUM(si.qty) AS q
         FROM sale_items si JOIN sales s ON s.id = si.sale_id
         WHERE s.ts >= ? AND si.product_id IS NOT NULL
         GROUP BY si.product_id""",
      [since],
    );
    return {for (final r in rows) (r['pid'] as int): ((r['q'] as num?) ?? 0).toInt()};
  }

  // --------------------------------------------------------------- suppliers
  Future<List<Supplier>> suppliers() async {
    final d = await db;
    final rows = await d.query('suppliers', orderBy: 'name COLLATE NOCASE');
    return rows.map(Supplier.fromMap).toList();
  }

  Future<void> saveSupplier(Supplier s) async {
    final d = await db;
    final m = {'name': s.name, 'phone': s.phone};
    if (s.id == null) {
      await d.insert('suppliers', {...m, 'due': s.due});
    } else {
      await d.update('suppliers', m, where: 'id = ?', whereArgs: [s.id]);
    }
  }

  Future<void> deleteSupplier(int id) async {
    final d = await db;
    await d.update('products', {'supplier_id': null}, where: 'supplier_id = ?', whereArgs: [id]);
    await d.delete('suppliers', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> paySupplier(int id, double amount) async {
    final d = await db;
    await d.rawUpdate('UPDATE suppliers SET due = MAX(0, due - ?) WHERE id = ?', [amount, id]);
  }

  // ---------------------------------------------------------------- expenses
  Future<List<Expense>> expensesBetween(DateTime from, DateTime to) async {
    final d = await db;
    final rows = await d.query(
      'expenses',
      where: 'ts >= ? AND ts < ?',
      whereArgs: [from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
      orderBy: 'ts DESC',
    );
    return rows.map(Expense.fromMap).toList();
  }

  Future<void> addExpense(Expense e) async {
    final d = await db;
    await d.insert('expenses', {
      'ts': e.ts.millisecondsSinceEpoch,
      'category': e.category,
      'amount': e.amount,
      'note': e.note,
    });
  }

  Future<void> deleteExpense(int id) async {
    final d = await db;
    await d.delete('expenses', where: 'id = ?', whereArgs: [id]);
  }

  // ----------------------------------------------------------------- reports
  Future<ReportData> report(DateTime from, DateTime to) async {
    final d = await db;
    final a = from.millisecondsSinceEpoch;
    final b = to.millisecondsSinceEpoch;

    final sales = await d.query('sales', where: 'ts >= ? AND ts < ?', whereArgs: [a, b], orderBy: 'ts DESC');
    final exps = await d.query('expenses', where: 'ts >= ? AND ts < ?', whereArgs: [a, b]);
    final topRows = await d.rawQuery(
      """SELECT si.name AS name, SUM(si.qty) AS qty, SUM(si.qty * (si.price - si.cost)) AS profit
         FROM sale_items si JOIN sales s ON s.id = si.sale_id
         WHERE s.ts >= ? AND s.ts < ?
         GROUP BY si.product_id, si.name
         ORDER BY profit DESC LIMIT 8""",
      [a, b],
    );
    final wo = await d.rawQuery(
      """SELECT COALESCE(SUM(-qty * unit_cost), 0) AS v FROM stock_moves
         WHERE ts >= ? AND ts < ? AND type IN ('damaged', 'expired')""",
      [a, b],
    );
    final inv = await d.rawQuery(
      'SELECT COALESCE(SUM(stock * buy_price), 0) AS c, COALESCE(SUM(stock * sell_price), 0) AS r FROM products',
    );
    final due = await d.rawQuery('SELECT COALESCE(SUM(due), 0) AS v FROM suppliers');

    // one point per day in range, so empty days still show on the chart
    final byDay = <DateTime, DayPoint>{};
    for (var day = from; day.isBefore(to); day = DateTime(day.year, day.month, day.day + 1)) {
      byDay[day] = DayPoint(day);
    }

    double revenue = 0, cogs = 0;
    final recent = <SaleRow>[];
    for (final s in sales) {
      final ts = DateTime.fromMillisecondsSinceEpoch(s['ts'] as int);
      final total = _d(s['total']);
      final cost = _d(s['cost']);
      revenue += total;
      cogs += cost;
      final dp = byDay[DateTime(ts.year, ts.month, ts.day)];
      if (dp != null) {
        dp.revenue += total;
        dp.profit += total - cost;
      }
      if (recent.length < 10) recent.add(SaleRow(s['id'] as int, ts, total, cost));
    }

    double expenses = 0;
    final byCat = <String, double>{};
    for (final e in exps) {
      final amt = _d(e['amount']);
      expenses += amt;
      final cat = e['category'] as String;
      byCat[cat] = (byCat[cat] ?? 0) + amt;
    }
    final sortedCats = Map<String, double>.fromEntries(
      byCat.entries.toList()..sort((x, y) => y.value.compareTo(x.value)),
    );

    return ReportData(
      revenue: revenue,
      cogs: cogs,
      expenses: expenses,
      writeOffs: _d(wo.first['v']),
      salesCount: sales.length,
      days: byDay.values.toList(),
      top: topRows
          .map((r) => TopItem(r['name'] as String, ((r['qty'] as num?) ?? 0).toInt(), _d(r['profit'])))
          .toList(),
      expenseByCat: sortedCats,
      recent: recent,
      stockCost: _d(inv.first['c']),
      stockRetail: _d(inv.first['r']),
      supplierDue: _d(due.first['v']),
    );
  }
}
