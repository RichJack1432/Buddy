import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

void main() => runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: Launcher()));

@pragma("vm:entry-point")
void overlayMain() {
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: Buddy()));
}

class Launcher extends StatefulWidget {
  const Launcher({super.key});
  @override
  State<Launcher> createState() => _LauncherState();
}

class _LauncherState extends State<Launcher> {
  String msg = 'Tap Start buddy';

  Future<void> start() async {
    var ok = await FlutterOverlayWindow.isPermissionGranted();
    if (!ok) {
      await FlutterOverlayWindow.requestPermission();
      ok = await FlutterOverlayWindow.isPermissionGranted();
    }
    if (!ok) {
      setState(() => msg = 'Please allow Display over other apps, then tap Start again');
      return;
    }
    await FlutterOverlayWindow.showOverlay(
      height: 220,
      width: 220,
      alignment: OverlayAlignment.centerLeft,
      enableDrag: true,
      overlayTitle: 'Buddy',
      overlayContent: 'Buddy is walking',
    );
    setState(() => msg = 'Buddy is out. Go look at your home screen.');
  }

  Future<void> stop() async {
    await FlutterOverlayWindow.closeOverlay();
    setState(() => msg = 'Buddy went to sleep');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF060D16),
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('🐱', style: TextStyle(fontSize: 80)),
          const SizedBox(height: 16),
          Text(msg, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center),
          const SizedBox(height: 24),
          ElevatedButton(onPressed: start, child: const Text('Start buddy')),
          const SizedBox(height: 8),
          ElevatedButton(onPressed: stop, child: const Text('Stop buddy')),
        ]),
      ),
    );
  }
}

class Buddy extends StatefulWidget {
  const Buddy({super.key});
  @override
  State<Buddy> createState() => _BuddyState();
}

class _BuddyState extends State<Buddy> {
  Timer? timer;
  bool step = false;
  double x = 0;
  double y = 0;
  double dir = 1;
  bool ready = false;

  @override
  void initState() {
    super.initState();
    init();
  }

  Future<void> init() async {
    try {
      final p = await FlutterOverlayWindow.getOverlayPosition();
      x = p.x;
      y = p.y;
    } catch (e) {}
    ready = true;
    timer = Timer.periodic(const Duration(milliseconds: 150), (_) async {
      if (!ready) return;
      step = !step;
      x += dir * 10;
      if (x > 250) dir = -1;
      if (x < 0) dir = 1;
      if (mounted) setState(() {});
      try {
        await FlutterOverlayWindow.moveOverlay(OverlayPosition(x, y));
      } catch (e) {}
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Center(
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..scale(dir, 1.0)
            ..rotateZ(step ? 0.12 : -0.12),
          child: const Text('🐱', style: TextStyle(fontSize: 90)),
        ),
      ),
    );
  }
}
