import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../ui.dart';
import 'scanner_view.dart';

/// Camera that sleeps until you pick the phone up.
///  * move the phone (or tap the panel)  -> camera wakes
///  * nothing scanned for [idleSeconds]  -> camera sleeps again
///  * after a scan, camera stays on [afterScanSeconds] for the next item, then sleeps
class SmartScanner extends StatefulWidget {
  const SmartScanner({
    super.key,
    required this.onCode,
    this.height = 170,
    this.idleSeconds = 5,
    this.afterScanSeconds = 7,
  });

  final void Function(String code) onCode;
  final double height;
  final int idleSeconds;
  final int afterScanSeconds;

  @override
  State<SmartScanner> createState() => _SmartScannerState();
}

class _SmartScannerState extends State<SmartScanner> {
  static const double _motionThreshold = 2.2; // m/s^2, gravity removed

  StreamSubscription<UserAccelerometerEvent>? _sub;
  Timer? _timer;
  Timer? _tick;
  bool _awake = false;
  bool _ready = false;
  bool _scanned = false;
  DateTime _sleepAt = DateTime.now();
  DateTime _cooldownUntil = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    try {
      _sub = userAccelerometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen(
        _onMotion,
        onError: (Object _) {},
        cancelOnError: false,
      );
    } catch (_) {
      // no motion sensor: tapping the panel still works
    }
  }

  void _onMotion(UserAccelerometerEvent e) {
    if (_awake || !mounted) return;
    if (DateTime.now().isBefore(_cooldownUntil)) return;
    final m = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
    if (m < _motionThreshold) return;
    // do not wake the camera behind another screen (product form, dialogs, ...)
    if (ModalRoute.of(context)?.isCurrent == false) return;
    _wake();
  }

  void _wake() {
    if (_awake || !mounted) return;
    setState(() {
      _awake = true;
      _ready = false;
      _scanned = false;
    });
    _arm(20); // safety net if the camera never starts; shortened once it is ready
  }

  void _arm(int seconds) {
    _timer?.cancel();
    _sleepAt = DateTime.now().add(Duration(seconds: seconds));
    _timer = Timer(Duration(seconds: seconds), _sleep);
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted && _awake) setState(() {});
    });
  }

  void _sleep() {
    _timer?.cancel();
    _tick?.cancel();
    _cooldownUntil = DateTime.now().add(const Duration(seconds: 2));
    if (!mounted) return;
    setState(() {
      _awake = false;
      _ready = false;
      _scanned = false;
    });
  }

  void _onReady() {
    if (!_awake || _scanned) return;
    setState(() => _ready = true);
    _arm(widget.idleSeconds);
  }

  void _onCode(String code) {
    if (!_awake) return;
    _scanned = true;
    _arm(widget.afterScanSeconds);
    widget.onCode(code);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _timer?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_awake) {
      return Panel(
        onTap: _wake,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        child: const Row(children: [
          Icon(Icons.bedtime_outlined, color: kMuted),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Camera asleep. Move your phone or tap here to scan.',
              style: TextStyle(color: kMuted),
            ),
          ),
        ]),
      );
    }

    final msLeft = _sleepAt.difference(DateTime.now()).inMilliseconds;
    final left = (msLeft / 1000).ceil().clamp(0, 99);
    final label = !_ready
        ? 'Starting camera...'
        : (_scanned ? 'Next item? Sleeps in ${left}s' : 'Scan now - sleeps in ${left}s');

    return Stack(
      children: [
        ScannerView(height: widget.height, onCode: _onCode, onReady: _onReady),
        Positioned(
          left: 10,
          bottom: 10,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
            child: Text(label, style: const TextStyle(fontSize: 12, color: Colors.white)),
          ),
        ),
      ],
    );
  }
}
