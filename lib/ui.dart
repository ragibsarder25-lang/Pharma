import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import 'models.dart';

const kBg = Color(0xFF0B0F14);
const kPanel = Color(0xFF151A22);
const kPanel2 = Color(0xFF1C2330);
const kBorder = Color(0xFF273142);
const kAccent = Color(0xFF2DD4BF);
const kGreen = Color(0xFF34D399);
const kAmber = Color(0xFFFBBF24);
const kRed = Color(0xFFF87171);
const kMuted = Color(0xFF8B98AB);

const kCategories = [
  'Tablet',
  'Capsule',
  'Syrup',
  'Injection',
  'Ointment',
  'Drops',
  'Supplement',
  'Device',
  'Other',
];

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: kAccent, brightness: Brightness.dark).copyWith(
    primary: kAccent,
    onPrimary: const Color(0xFF00201C),
    surface: kPanel,
    onSurface: const Color(0xFFE6EDF3),
    error: kRed,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: kBg,
    appBarTheme: const AppBarTheme(
      backgroundColor: kBg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
  );
}

String tk(num v) {
  final whole = (v - v.roundToDouble()).abs() < 0.005;
  final f = whole ? NumberFormat('#,##0') : NumberFormat('#,##0.00');
  return '${v < 0 ? '-' : ''}৳${f.format(v.abs())}';
}

String plain(num v) => (v - v.roundToDouble()).abs() < 0.005 ? v.round().toString() : v.toStringAsFixed(2);

InputDecoration dec(String label, {String? hint, IconData? icon, String? prefix, Widget? suffix}) {
  OutlineInputBorder b(Color c, double w) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c, width: w),
      );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    prefixIcon: icon == null ? null : Icon(icon, size: 20),
    prefixText: prefix,
    suffixIcon: suffix,
    filled: true,
    fillColor: kPanel2,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: b(Colors.transparent, 0),
    enabledBorder: b(Colors.transparent, 0),
    focusedBorder: b(kAccent, 1.2),
  );
}

void toast(BuildContext c, String msg, {bool error = false, String? actionLabel, VoidCallback? onAction}) {
  final m = ScaffoldMessenger.of(c);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    content: Text(msg),
    backgroundColor: error ? const Color(0xFF7F1D1D) : kPanel2,
    behavior: SnackBarBehavior.floating,
    duration: Duration(seconds: error ? 4 : 2),
    action: actionLabel == null ? null : SnackBarAction(label: actionLabel, onPressed: onAction ?? () {}),
  ));
}

Future<T?> push<T>(BuildContext c, Widget page) =>
    Navigator.of(c).push<T>(MaterialPageRoute<T>(builder: (_) => page));

Future<bool> confirm(BuildContext c, String title, String body, {String yes = 'Yes'}) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(yes)),
      ],
    ),
  );
  return r ?? false;
}

Future<double?> askNumber(BuildContext c, String title, {double? initial, String? prefix = '৳'}) {
  final ctl = TextEditingController(text: initial == null ? '' : plain(initial));
  return showDialog<double>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctl,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: dec('Amount', prefix: prefix),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, double.tryParse(ctl.text.trim())),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

Future<String?> askText(BuildContext c, String title, {String? initial}) {
  final ctl = TextEditingController(text: initial ?? '');
  return showDialog<String>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: ctl, autofocus: true, decoration: dec('Name')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text.trim()), child: const Text('Save')),
      ],
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.onTap, this.color});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(14);
    return Material(
      color: color ?? kPanel,
      borderRadius: r,
      child: InkWell(
        onTap: onTap,
        borderRadius: r,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(borderRadius: r, border: Border.all(color: kBorder)),
          child: child,
        ),
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.color, this.icon, this.sub});
  final String label;
  final String value;
  final Color? color;
  final IconData? icon;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            if (icon != null) Icon(icon, size: 16, color: color ?? kMuted),
            if (icon != null) const SizedBox(width: 6),
            Expanded(
              child: Text(label, style: const TextStyle(color: kMuted, fontSize: 12), overflow: TextOverflow.ellipsis),
            ),
          ]),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: color)),
          ),
          if (sub != null) Text(sub!, style: const TextStyle(color: kMuted, fontSize: 11)),
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Row(children: [
        Expanded(child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

class Empty extends StatelessWidget {
  const Empty(this.text, {super.key, this.icon = Icons.inbox_outlined});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 40, color: kMuted),
          const SizedBox(height: 10),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: kMuted)),
        ]),
      ),
    );
  }
}

class ChipPicker extends StatelessWidget {
  const ChipPicker({super.key, required this.options, required this.selected, required this.onSelected});
  final List<String> options;
  final String? selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final o in options)
          ChoiceChip(
            label: Text(o),
            selected: selected == o,
            selectedColor: kAccent.withValues(alpha: 0.25),
            onSelected: (_) => onSelected(o),
          ),
      ],
    );
  }
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.color = kMuted});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text, style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w600)),
    );
  }
}

/// Revenue (teal) with profit (green) overlaid, one slot per day.
class BarChartPainter extends CustomPainter {
  BarChartPainter(this.pts);
  final List<DayPoint> pts;

  void _text(Canvas c, String t, Offset o, {Color color = kMuted, double size = 10}) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: TextStyle(color: color, fontSize: size)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, o);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final n = pts.length;
    if (n == 0) return;
    const bottom = 18.0;
    final h = size.height - bottom;
    final w = size.width;

    double maxV = 1;
    for (final p in pts) {
      if (p.revenue > maxV) maxV = p.revenue;
    }

    final base = Paint()
      ..color = kBorder
      ..strokeWidth = 1;
    final faint = Paint()
      ..color = kBorder.withValues(alpha: 0.5)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, h), Offset(w, h), base);
    canvas.drawLine(Offset(0, h / 2), Offset(w, h / 2), faint);
    canvas.drawLine(const Offset(0, 0), Offset(w, 0), faint);
    _text(canvas, tk(maxV), const Offset(2, 2));

    final slot = w / n;
    final bw = (slot * 0.62).clamp(3.0, 28.0).toDouble();
    final revPaint = Paint()..color = kAccent.withValues(alpha: 0.35);
    final profPaint = Paint()..color = kGreen;
    final step = (n / 6).ceil();

    for (var i = 0; i < n; i++) {
      final p = pts[i];
      final x = i * slot + (slot - bw) / 2;
      final rh = p.revenue / maxV * h;
      final ph = (p.profit < 0 ? 0 : p.profit) / maxV * h;
      if (rh > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, h - rh, bw, rh), const Radius.circular(3)),
          revPaint,
        );
      }
      if (ph > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x + bw * 0.2, h - ph, bw * 0.6, ph), const Radius.circular(2)),
          profPaint,
        );
      }
      if (i % step == 0 || i == n - 1) {
        _text(canvas, '${p.day.day}', Offset(x, h + 4));
      }
    }
  }

  @override
  bool shouldRepaint(covariant BarChartPainter old) => old.pts != pts;
}
