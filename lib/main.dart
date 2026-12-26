import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

// If Kuro walks backwards, change this to false.
const bool faceRight = true;

// How fast he slides across the screen. Bigger number = faster.
const double speed = 90;

// Sprite sheet: 22 frames used, 6 columns x 4 rows, each frame 196 x 520.
const double tileW = 196;
const double tileH = 520;
const int cols = 6;
const int rows = 4;
const int totalFrames = 22;

// How long each frame stays on screen (milliseconds). Evens out the steps.
const List<int> frameMs = [185, 242, 251, 111, 265, 231, 187, 128, 195, 287, 177, 322, 203, 129, 218, 280, 143, 233, 244, 146, 111, 111];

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
  double last = 0;
  bool moving = false;
  final Stopwatch clock = Stopwatch();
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
    nextFrame();
    clock.start();
    w = Timer.periodic(const Duration(milliseconds: 40), (_) async {
      final now = clock.elapsedMilliseconds / 1000.0;
      if (sw == 0 || DateTime.now().isBefore(pausedUntil)) {
        last = now;
        return;
      }
      if (moving) return;
      final dt = now - last;
      last = now;
      x += speed * dt * dir;
      bool flipped = false;
      if (x > sw - 150) {
        x = sw - 150;
        if (dir != -1) {
          dir = -1;
          flipped = true;
        }
      }
      if (x < 0) {
        x = 0;
        if (dir != 1) {
          dir = 1;
          flipped = true;
        }
      }
      if (flipped) setState(() {});
      moving = true;
      try {
        await FlutterOverlayWindow.moveOverlay(OverlayPosition(x, y));
      } finally {
        moving = false;
      }
    });
  }

  void nextFrame() {
    t = Timer(Duration(milliseconds: frameMs[frame]), () {
      if (!mounted) return;
      setState(() => frame = (frame + 1) % totalFrames);
      nextFrame();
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

  Widget kuroFrame() {
    final col = frame % cols;
    final row = frame ~/ cols;
    return SizedBox(
      width: tileW,
      height: tileH,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: tileW * cols,
          maxWidth: tileW * cols,
          minHeight: tileH * rows,
          maxHeight: tileH * rows,
          child: Transform.translate(
            offset: Offset(-col * tileW, -row * tileH),
            child: Image.asset(
              'kuro_sheet.png',
              width: tileW * cols,
              height: tileH * rows,
              fit: BoxFit.fill,
              errorBuilder: (c, e, s) => Image.asset('stand.png', fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final flip = faceRight ? dir : -dir;
    return Listener(
      onPointerDown: (_) => grabbed(),
      child: Material(
        color: Colors.transparent,
        child: Center(
          child: Transform.scale(
            scaleX: flip,
            child: FittedBox(fit: BoxFit.contain, child: kuroFrame()),
          ),
        ),
      ),
    );
  }
}
