import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

void main() {
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: Launcher()));
}

@pragma('vm:entry-point')
void overlayMain() {
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: Buddy()));
}

class Launcher extends StatelessWidget {
  const Launcher({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElevatedButton(
              onPressed: () async {
                final size = MediaQuery.of(context).size;
                final ok = await FlutterOverlayWindow.isPermissionGranted();
                if (!ok) {
                  await FlutterOverlayWindow.requestPermission();
                  return;
                }
                await FlutterOverlayWindow.showOverlay(
                  height: 300,
                  width: 150,
                  enableDrag: true,
                  alignment: OverlayAlignment.centerLeft,
                );
                await Future.delayed(const Duration(milliseconds: 1000));
                await FlutterOverlayWindow.shareData('${size.width},${size.height}');
              },
              child: const Text('Start Kuro'),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => FlutterOverlayWindow.closeOverlay(),
              child: const Text('Stop Kuro'),
            ),
          ],
        ),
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
  int frame = 0;
  double dir = 1;
  double x = 0;
  double y = 0;
  double sw = 0;
  DateTime pausedUntil = DateTime.now();
  Timer? t;
  Timer? w;
  StreamSubscription? sub;

  @override
  void initState() {
    super.initState();
    sub = FlutterOverlayWindow.overlayListener.listen((d) async {
      final p = d.toString().split(',');
      sw = double.parse(p[0]);
      final sh = double.parse(p[1]);
      x = 0;
      y = sh - 420;
      await FlutterOverlayWindow.moveOverlay(OverlayPosition(x, y));
    });
    t = Timer.periodic(const Duration(milliseconds: 280), (_) {
      if (DateTime.now().isAfter(pausedUntil)) {
        setState(() => frame = (frame + 1) % 4);
      }
    });
    w = Timer.periodic(const Duration(milliseconds: 60), (_) async {
      if (sw == 0) return;
      if (DateTime.now().isBefore(pausedUntil)) return;
      x += 4 * dir;
      if (x > sw - 150) {
        x = sw - 150;
        dir = -1;
      }
      if (x < 0) {
        x = 0;
        dir = 1;
      }
      setState(() {});
      await FlutterOverlayWindow.moveOverlay(OverlayPosition(x, y));
    });
  }

  @override
  void dispose() {
    t?.cancel();
    w?.cancel();
    sub?.cancel();
    super.dispose();
  }

  Future<void> grabbed() async {
    pausedUntil = DateTime.now().add(const Duration(seconds: 4));
    await Future.delayed(const Duration(seconds: 4));
    final pos = await FlutterOverlayWindow.getOverlayPosition();
    x = pos.x;
    y = pos.y;
  }

  @override
  Widget build(BuildContext context) {
    final stepping = frame == 1 || frame == 3;
    final mirror = frame == 3 ? -1.0 : 1.0;
    return Listener(
      onPointerDown: (_) => grabbed(),
      child: Material(
        color: Colors.transparent,
        child: Center(
          child: Transform.translate(
            offset: Offset(0, stepping ? -6 : 0),
            child: Transform.scale(
              scaleX: dir * mirror,
              child: Image.asset(
                stepping ? 'walk.png' : 'stand.png',
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
