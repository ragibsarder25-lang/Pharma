import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../ui.dart'; 

/// Live camera barcode scanner. Calls [onCode] once per detection and ignores the
/// same code for ~2 seconds so one scan never fires twice.
class ScannerView extends StatefulWidget {
  const ScannerView({super.key, required this.onCode, this.height = 220, this.paused = false});

  final void Function(String code) onCode;
  final double height;
  final bool paused;

  @override
  State<ScannerView> createState() => _ScannerViewState();
}

class _ScannerViewState extends State<ScannerView> with WidgetsBindingObserver {
  final MobileScannerController _c = MobileScannerController(
    autoStart: false,
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
      BarcodeFormat.code93,
      BarcodeFormat.itf,
      BarcodeFormat.codabar,
      BarcodeFormat.qrCode,
      BarcodeFormat.dataMatrix,
    ],
  );
  String? _last;
  DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _torch = false;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  Future<void> _start() async {
    if (_disposed) return;
    try {
      await _c.start();
    } catch (_) {
      // Shown by errorBuilder below (the controller keeps the error in its state).
    }
    if (mounted) setState(() {});
  }

  Future<void> _stop() async {
    try {
      await _c.stop();
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_c.value.hasCameraPermission && _c.value.error == null) return;
    switch (state) {
      case AppLifecycleState.resumed:
        _start();
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _stop();
        break;
    }
  }

  void _onDetect(BarcodeCapture cap) {
    if (widget.paused) return;
    for (final b in cap.barcodes) {
      final code = b.rawValue;
      if (code == null || code.isEmpty) continue;
      final now = DateTime.now();
      if (code == _last && now.difference(_lastAt) < const Duration(milliseconds: 2000)) return;
      _last = code;
      _lastAt = now;
      HapticFeedback.mediumImpact();
      widget.onCode(code);
      return;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _c.dispose();
    super.dispose();
  }

  Widget _roundButton(IconData icon, VoidCallback onTap) {
    return Material(
      color: Colors.black54,
      shape: const CircleBorder(),
      child: IconButton(
        icon: Icon(icon, color: Colors.white, size: 20),
        onPressed: onTap,
      ),
    );
  }

  Future<void> _toggleTorch() async {
    try {
      await _c.toggleTorch();
      if (mounted) setState(() => _torch = !_torch);
    } catch (_) {
      if (mounted) toast(context, 'Flash not available on this camera', error: true);
    }
  }

  Future<void> _switchCamera() async {
    try {
      await _c.switchCamera();
    } catch (_) {
      if (mounted) toast(context, 'Cannot switch camera', error: true);
    }
  }

  Widget _error(MobileScannerException e) {
    final denied = e.errorCode == MobileScannerErrorCode.permissionDenied;
    final detail = e.errorDetails?.message;
    return Container(
      color: kPanel2,
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(denied ? Icons.no_photography_outlined : Icons.error_outline, size: 36, color: kAmber),
            const SizedBox(height: 8),
            Text(
              denied
                  ? 'Camera permission denied.\nSettings > Apps > PharmaPOS > Permissions > Camera.'
                  : 'Camera could not start.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              '${e.errorCode.name}${detail == null ? '' : ': $detail'}',
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: kMuted, fontSize: 11),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _start,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            MobileScanner(
              controller: _c,
              onDetect: _onDetect,
              errorBuilder: (context, error, child) => _error(error),
            ),
            IgnorePointer(
              child: Center(
                child: FractionallySizedBox(
                  widthFactor: 0.72,
                  heightFactor: 0.5,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: kAccent, width: 2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 8,
              top: 8,
              child: Row(children: [
                _roundButton(_torch ? Icons.flash_on : Icons.flash_off, _toggleTorch),
                const SizedBox(width: 6),
                _roundButton(Icons.cameraswitch_outlined, _switchCamera),
              ]),
            ),
            if (widget.paused)
              Container(color: Colors.black54, child: const Center(child: Icon(Icons.pause_circle_outline, size: 40))),
          ],
        ),
      ),
    );
  }
}
