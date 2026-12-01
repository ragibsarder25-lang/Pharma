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

class _ScannerViewState extends State<ScannerView> {
  final MobileScannerController _c = MobileScannerController();
  String? _last;
  DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _torch = false;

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
            MobileScanner(controller: _c, onDetect: _onDetect),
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
                _roundButton(_torch ? Icons.flash_on : Icons.flash_off, () {
                  _c.toggleTorch();
                  setState(() => _torch = !_torch);
                }),
                const SizedBox(width: 6),
                _roundButton(Icons.cameraswitch_outlined, () => _c.switchCamera()),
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
