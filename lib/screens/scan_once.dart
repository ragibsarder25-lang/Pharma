import 'package:flutter/material.dart';

import '../ui.dart';
import '../widgets/scanner_view.dart';

/// Full-screen scanner that returns the first barcode it reads.
class ScanOncePage extends StatefulWidget {
  const ScanOncePage({super.key});

  @override
  State<ScanOncePage> createState() => _ScanOncePageState();
}

class _ScanOncePageState extends State<ScanOncePage> {
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan barcode')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ScannerView(
              height: MediaQuery.of(context).size.height * 0.55,
              onCode: (code) {
                if (_done) return;
                _done = true;
                Navigator.pop(context, code);
              },
            ),
            const SizedBox(height: 16),
            const Text('Point the camera at the barcode on the box.', style: TextStyle(color: kMuted)),
          ],
        ),
      ),
    );
  }
}
