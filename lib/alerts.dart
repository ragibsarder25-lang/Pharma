import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'db.dart';
import 'models.dart';

/// Low-stock alarm. Uses Android's own notification + alarm services, so it keeps
/// working when the app is in the background or has been closed:
///  * the moment a medicine drops to its alert level (or runs out) an alarm fires,
///  * while anything is still low, a reminder alarm repeats every hour (scheduled in
///    Android's AlarmManager, so it does not need the app to be running).
class Alerts {
  Alerts._();
  static final Alerts I = Alerts._();

  static const _channelId = 'low_stock_alarm_v1';
  static const _summaryId = 2;
  static const _baseId = 1000; // per-product alarm id = _baseId + product id

  final FlutterLocalNotificationsPlugin _n = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  bool enabled = true;

  Int64List get _vibration => Int64List.fromList(<int>[0, 700, 350, 700, 350, 700]);

  AndroidNotificationChannel _channel() => AndroidNotificationChannel(
        _channelId,
        'Low stock alarm',
        description: 'Rings when a medicine reaches its alert level or runs out',
        importance: Importance.max,
        playSound: true,
        sound: const UriAndroidNotificationSound('content://settings/system/alarm_alert'),
        enableVibration: true,
        vibrationPattern: _vibration,
        audioAttributesUsage: AudioAttributesUsage.alarm,
      );

  NotificationDetails _details({required String body, required bool insistent}) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        'Low stock alarm',
        channelDescription: 'Rings when a medicine reaches its alert level or runs out',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        playSound: true,
        enableVibration: true,
        vibrationPattern: _vibration,
        visibility: NotificationVisibility.public,
        autoCancel: true,
        styleInformation: BigTextStyleInformation(body),
        // FLAG_INSISTENT: keep ringing until the notification is opened or swiped away
        additionalFlags: insistent ? Int32List.fromList(<int>[4]) : null,
      ),
    );
  }

  Future<void> init() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _n.initialize(
        const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
      );
      final a = _n.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await a?.createNotificationChannel(_channel());
      await a?.requestNotificationsPermission();
      enabled = (await Db.I.setting('low_alarm')) != '0';
      _ready = true;
    } catch (e) {
      debugPrint('Alerts.init failed: $e');
    }
  }

  Future<void> setEnabled(bool v, List<Product> products) async {
    enabled = v;
    try {
      await Db.I.setSetting('low_alarm', v ? '1' : '0');
      if (!_ready) return;
      if (v) {
        await _n.show(
          3,
          'Low-stock alarm is ON',
          'You will be alerted when a medicine reaches its alert level.',
          _details(body: 'You will be alerted when a medicine reaches its alert level.', insistent: false),
        );
        await sync(products);
      } else {
        await _n.cancelAll();
        await Db.I.setSetting('low_alerted', '');
      }
    } catch (e) {
      debugPrint('Alerts.setEnabled failed: $e');
    }
  }

  Future<Map<int, String>> _loadSeen() async {
    final raw = (await Db.I.setting('low_alerted')) ?? '';
    final out = <int, String>{};
    for (final part in raw.split(',')) {
      final kv = part.split(':');
      if (kv.length != 2) continue;
      final id = int.tryParse(kv[0]);
      if (id != null) out[id] = kv[1];
    }
    return out;
  }

  /// Call after every stock change. Fires an alarm for medicines that just became
  /// low (or just ran out) and keeps the hourly reminder up to date.
  Future<void> sync(List<Product> products) async {
    if (!_ready) return;
    try {
      if (!enabled) return;
      final low = products.where((p) => p.id != null && p.isLow).toList();
      final seen = await _loadSeen();
      final now = <int, String>{for (final p in low) p.id!: p.stock <= 0 ? 'O' : 'L'};

      for (final p in low) {
        final state = now[p.id!]!;
        final before = seen[p.id!];
        // alarm when newly low, or when a low item has now run out completely
        if (before == null || (before == 'L' && state == 'O')) {
          await _fire(p);
        }
      }
      for (final id in seen.keys) {
        if (!now.containsKey(id)) await _n.cancel(_baseId + id);
      }
      await Db.I.setSetting('low_alerted', now.entries.map((e) => '${e.key}:${e.value}').join(','));

      if (low.isEmpty) {
        await _n.cancel(_summaryId);
      } else {
        final names = low.take(4).map((p) => p.name).join(', ');
        final more = low.length > 4 ? ' and ${low.length - 4} more' : '';
        final body = '$names$more';
        await _n.periodicallyShow(
          _summaryId,
          '${low.length} medicine${low.length == 1 ? '' : 's'} need restocking',
          body,
          RepeatInterval.hourly,
          _details(body: body, insistent: false),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (e) {
      debugPrint('Alerts.sync failed: $e');
    }
  }

  Future<void> _fire(Product p) {
    final out = p.stock <= 0;
    final title = out ? 'OUT OF STOCK: ${p.name}' : 'Low stock: ${p.name}';
    final body = out ? '${p.name} has finished. Reorder now.' : 'Only ${p.stock} left (alert level ${p.minStock}).';
    return _n.show(_baseId + p.id!, title, body, _details(body: body, insistent: true));
  }
}
