import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart';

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

// The frame he stands on when he stops walking.
const int idleFrame = 6;

// How long each frame stays on screen (milliseconds).
const List<int> frameMs = [185, 242, 251, 111, 265, 231, 187, 128, 195, 287, 177, 322, 203, 129, 218, 280, 143, 233, 244, 146, 111, 111];

// Kuro's brain. The lite model is fast. The other one is the backup.
const String model = 'gemini-flash-lite-latest';
const String fallbackModel = 'gemini-flash-latest';
const String persona = 'You are Kuro, a small cartoon buddy in a black hoodie who lives on the phone screen of your owner. You have lightning powers and you come from New York. Reply in one or two short sentences, under 30 words, friendly with a little humor. Plain text only, no emojis, no markdown.';

void main() {
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: Launcher()));
}

@pragma('vm:entry-point')
void overlayMain() {
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: Buddy()));
}

class Launcher extends StatefulWidget {
  const Launcher({super.key});
  @override
  State<Launcher> createState() => _LauncherState();
}

class _LauncherState extends State<Launcher> {
  final TextEditingController keyCtl = TextEditingController();
  final FlutterTts tts = FlutterTts();
  List<Map<String, String>> voices = [];
  int vi = -1;
  double pitch = 0.9;
  String status = '';
  String voiceLabel = 'Default voice';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final k = prefs.getString('key') ?? '';
    pitch = prefs.getDouble('pitch') ?? 0.9;
    final saved = prefs.getString('voiceName') ?? '';
    try {
      final raw = await tts.getVoices;
      if (raw is List) {
        for (final v in raw) {
          final m = Map<String, dynamic>.from(v as Map);
          final loc = (m['locale'] ?? '').toString();
          final name = (m['name'] ?? '').toString();
          if (loc.toLowerCase().startsWith('en') && name.isNotEmpty) {
            voices.add({'name': name, 'locale': loc});
          }
        }
        voices.sort((a, b) => a['name']!.compareTo(b['name']!));
      }
    } catch (_) {}
    vi = voices.indexWhere((v) => v['name'] == saved);
    if (mounted) {
      setState(() {
        status = k.isEmpty ? 'No key saved yet' : 'Key saved';
        voiceLabel = vi >= 0 ? voices[vi]['name']! : 'Default voice';
      });
    }
  }

  Future<void> saveKey() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('key', keyCtl.text.trim());
    keyCtl.clear();
    if (mounted) setState(() => status = 'Key saved');
  }

  Future<void> nextVoice() async {
    if (voices.isEmpty) {
      setState(() => voiceLabel = 'No voices found');
      return;
    }
    vi = (vi + 1) % voices.length;
    final v = voices[vi];
    await tts.setVoice(v);
    await tts.setPitch(pitch);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('voiceName', v['name']!);
    await prefs.setString('voiceLocale', v['locale']!);
    if (mounted) setState(() => voiceLabel = '${vi + 1} of ${voices.length}: ${v['name']}');
    await tts.speak('Hey, I am Kuro. How do I sound?');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 40),
            TextField(
              controller: keyCtl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Gemini key',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: saveKey, child: const Text('Save key')),
            const SizedBox(height: 8),
            Text(status, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            Text(voiceLabel, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            ElevatedButton(onPressed: nextVoice, child: const Text('Next voice')),
            const SizedBox(height: 8),
            const Text('Pitch (lower is deeper)', textAlign: TextAlign.center),
            Slider(
              value: pitch,
              min: 0.5,
              max: 1.5,
              divisions: 10,
              label: pitch.toStringAsFixed(1),
              onChanged: (v) => setState(() => pitch = v),
              onChangeEnd: (v) async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setDouble('pitch', v);
                await tts.setPitch(v);
                await tts.speak('Testing my voice.');
              },
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () async {
                final size = MediaQuery.of(context).size;
                final prefs = await SharedPreferences.getInstance();
                final key = prefs.getString('key') ?? '';
                final vName = prefs.getString('voiceName') ?? '';
                final vLoc = prefs.getString('voiceLocale') ?? '';
                // This asks for the microphone permission the first time.
                await SpeechToText().initialize();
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
                await FlutterOverlayWindow.shareData('${size.width},${size.height},$key,$vName,$vLoc,$pitch');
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
  final Random rng = Random();
  final SpeechToText stt = SpeechToText();
  final FlutterTts tts = FlutterTts();
  final List<Map<String, dynamic>> history = [];
  String apiKey = '';
  String sttErr = '';
  Completer<String>? sttDone;
  String? bubble;
  bool big = false;
  bool talking = false;
  DateTime downAt = DateTime.now();
  OverlayPosition? downPos;
  double ox = 0;
  double oy = 0;

  int frame = 0;
  bool walking = true;
  bool breathe = false;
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
  Timer? modeTimer;
  Timer? turnTimer;
  Timer? breatheTimer;
  StreamSubscription? sub;

  @override
  void initState() {
    super.initState();
    tts.setSpeechRate(0.5);
    sub = FlutterOverlayWindow.overlayListener.listen((d) async {
      final p = d.toString().split(',');
      sw = double.parse(p[0]);
      final sh = double.parse(p[1]);
      if (p.length > 2) apiKey = p[2];
      if (p.length > 5) {
        if (p[3].isNotEmpty) tts.setVoice({'name': p[3], 'locale': p[4]});
        tts.setPitch(double.tryParse(p[5]) ?? 1.0);
      }
      x = 0;
      y = sh - 420;
      await FlutterOverlayWindow.moveOverlay(OverlayPosition(x, y));
    });
    nextFrame();
    scheduleMode();
    clock.start();
    w = Timer.periodic(const Duration(milliseconds: 40), (_) async {
      final now = clock.elapsedMilliseconds / 1000.0;
      if (sw == 0 || !walking || DateTime.now().isBefore(pausedUntil)) {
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
    turnTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (walking && rng.nextInt(4) == 0) {
        setState(() => dir = -dir);
      }
    });
    breatheTimer = Timer.periodic(const Duration(milliseconds: 900), (_) {
      if (!walking) setState(() => breathe = !breathe);
    });
  }

  void nextFrame() {
    t = Timer(Duration(milliseconds: frameMs[frame]), () {
      if (!mounted) return;
      if (walking) setState(() => frame = (frame + 1) % totalFrames);
      nextFrame();
    });
  }

  void scheduleMode() {
    final secs = walking ? 5 + rng.nextInt(8) : 2 + rng.nextInt(4);
    modeTimer = Timer(Duration(seconds: secs), () {
      if (!mounted) return;
      setState(() {
        walking = !walking;
        if (walking && rng.nextBool()) dir = -dir;
      });
      scheduleMode();
    });
  }

  @override
  void dispose() {
    t?.cancel();
    w?.cancel();
    modeTimer?.cancel();
    turnTimer?.cancel();
    breatheTimer?.cancel();
    sub?.cancel();
    stt.cancel();
    tts.stop();
    super.dispose();
  }

  // Finger goes down: he stops and stands.
  void down() {
    downAt = DateTime.now();
    downPos = null;
    FlutterOverlayWindow.getOverlayPosition().then((p) => downPos = p);
    touched();
  }

  // Finger goes up: a quick tap without moving means talk. Otherwise it was a drag.
  Future<void> up() async {
    final ms = DateTime.now().difference(downAt).inMilliseconds;
    final p = await FlutterOverlayWindow.getOverlayPosition();
    final d = downPos;
    final moved = d == null ? 0.0 : (p.x - d.x).abs() + (p.y - d.y).abs();
    if (!talking && ms < 700 && moved < 15) {
      talk();
    } else {
      touched();
    }
  }

  Future<void> touched() async {
    if (talking) return;
    modeTimer?.cancel();
    pausedUntil = DateTime.now().add(const Duration(seconds: 5));
    setState(() => walking = false);
    modeTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted || talking) return;
      setState(() => walking = true);
      scheduleMode();
    });
    await Future.delayed(const Duration(seconds: 5));
    if (talking || DateTime.now().isBefore(pausedUntil)) return;
    final pos = await FlutterOverlayWindow.getOverlayPosition();
    x = pos.x;
    y = pos.y;
  }

  // Make the window bigger so the speech bubble fits above him.
  Future<void> expand() async {
    ox = x;
    oy = y;
    final nx = (x - 55).clamp(0.0, max(0.0, sw - 260)).toDouble();
    final ny = max(0.0, y - 170);
    await FlutterOverlayWindow.moveOverlay(OverlayPosition(nx, ny));
    await FlutterOverlayWindow.resizeOverlay(260, 470, true);
    setState(() => big = true);
  }

  Future<void> collapse() async {
    setState(() {
      bubble = null;
      big = false;
    });
    await FlutterOverlayWindow.resizeOverlay(150, 300, true);
    await FlutterOverlayWindow.moveOverlay(OverlayPosition(ox, oy));
    x = ox;
    y = oy;
  }

  Future<void> talk() async {
    if (talking) return;
    talking = true;
    modeTimer?.cancel();
    pausedUntil = DateTime.now().add(const Duration(minutes: 5));
    setState(() => walking = false);
    try {
      await expand();
      if (apiKey.isEmpty) {
        setState(() => bubble = 'I need my Gemini key. Add it in the Buddy app.');
        await Future.delayed(const Duration(seconds: 4));
      } else {
        setState(() => bubble = 'Listening...');
        final heard = await listenOnce();
        if (heard.isEmpty) {
          setState(() => bubble = 'I did not catch that.');
          await Future.delayed(const Duration(seconds: 2));
        } else {
          setState(() => bubble = '...');
          final reply = await askGemini(heard);
          setState(() => bubble = reply);
          // Never wait forever for the voice to finish.
          await tts.speak(reply).timeout(
            Duration(seconds: 6 + reply.length ~/ 7),
            onTimeout: () {
              tts.stop();
              return null;
            },
          );
          await Future.delayed(const Duration(seconds: 3));
        }
      }
    } catch (e) {
      var msg = e.toString();
      if (e is TimeoutException) msg = 'Gemini did not answer. ${await probe()}';
      if (msg.length > 110) msg = msg.substring(0, 110);
      if (mounted) setState(() => bubble = 'Oops: $msg');
      await Future.delayed(const Duration(seconds: 7));
    } finally {
      try {
        await collapse();
      } catch (_) {}
      talking = false;
      pausedUntil = DateTime.now();
      if (mounted) setState(() => walking = true);
      scheduleMode();
    }
  }

  Future<String> listenOnce() async {
    sttErr = '';
    final c = Completer<String>();
    sttDone = c;
    final ok = await stt.initialize(onError: (e) {
      sttErr = e.errorMsg;
      final d = sttDone;
      if (d != null && !d.isCompleted) d.complete('');
    });
    if (!ok) throw 'microphone not ready $sttErr';
    stt.listen(
      onResult: (r) {
        if (r.finalResult) {
          if (!c.isCompleted) c.complete(r.recognizedWords);
        } else if (mounted) {
          setState(() => bubble = r.recognizedWords);
        }
      },
      listenFor: const Duration(seconds: 10),
      pauseFor: const Duration(seconds: 2),
    );
    final text = await c.future.timeout(const Duration(seconds: 14), onTimeout: () => '');
    await stt.stop();
    if (text.isEmpty && sttErr.isNotEmpty && sttErr != 'error_no_match' && sttErr != 'error_speech_timeout') {
      throw 'microphone $sttErr';
    }
    return text;
  }

  // Used when Gemini does not answer: checks the internet and the key.
  Future<String> probe() async {
    var out = '';
    try {
      final r = await http.get(Uri.parse('https://www.google.com')).timeout(const Duration(seconds: 6));
      out = 'Internet ${r.statusCode}. ';
    } catch (e) {
      return 'No internet from Kuro.';
    }
    try {
      final r = await http
          .get(Uri.parse('https://generativelanguage.googleapis.com/v1beta/models?pageSize=1&key=$apiKey'))
          .timeout(const Duration(seconds: 8));
      out += 'Key check ${r.statusCode}.';
    } catch (e) {
      out += 'Gemini server not reachable.';
    }
    return out;
  }

  Future<String> askGemini(String text) async {
    history.add({
      'role': 'user',
      'parts': [
        {'text': text}
      ]
    });
    while (history.length > 8) {
      history.removeAt(0);
    }
    while (history.isNotEmpty && history.first['role'] != 'user') {
      history.removeAt(0);
    }
    final body = jsonEncode({
      'system_instruction': {
        'parts': [
          {'text': persona}
        ]
      },
      'contents': history,
    });
    try {
      Object? lastErr;
      for (var i = 0; i < 3; i++) {
        final m = i.isEven ? model : fallbackModel;
        final uri = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/$m:generateContent?key=$apiKey');
        try {
          final r = await http
              .post(uri, headers: {'Content-Type': 'application/json'}, body: body)
              .timeout(const Duration(seconds: 15));
          if (r.statusCode == 200) {
            final j = jsonDecode(r.body);
            final reply = (j['candidates'][0]['content']['parts'][0]['text'] as String).trim();
            history.add({
              'role': 'model',
              'parts': [
                {'text': reply}
              ]
            });
            return reply;
          }
          lastErr = 'Gemini error ${r.statusCode} ${r.body.substring(0, min(60, r.body.length))}';
          if (r.statusCode != 503 && r.statusCode != 429 && r.statusCode != 404) throw lastErr;
        } on TimeoutException catch (e) {
          lastErr = e;
        }
      }
      throw lastErr ?? 'Gemini is busy, try again';
    } catch (e) {
      if (history.isNotEmpty && history.last['role'] == 'user') history.removeLast();
      rethrow;
    }
  }

  Widget kuroFrame(int f) {
    final col = f % cols;
    final row = f ~/ cols;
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

  Widget bubbleWidget() {
    final b = bubble;
    if (b == null) return const SizedBox.shrink();
    return Container(
      constraints: const BoxConstraints(maxWidth: 240),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black87, width: 2),
      ),
      child: Text(
        b,
        maxLines: 7,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Colors.black, fontSize: 14),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown = walking ? frame : idleFrame;
    final flip = faceRight ? dir : -dir;
    final kuro = Transform.scale(
      scaleX: flip,
      child: AnimatedScale(
        scale: (!walking && breathe) ? 1.02 : 1.0,
        alignment: Alignment.bottomCenter,
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeInOut,
        child: FittedBox(fit: BoxFit.contain, child: kuroFrame(shown)),
      ),
    );
    return Listener(
      onPointerDown: (_) => down(),
      onPointerUp: (_) => up(),
      child: Material(
        color: Colors.transparent,
        child: big
            ? Column(
                children: [
                  SizedBox(
                    height: 170,
                    child: Align(alignment: Alignment.bottomCenter, child: bubbleWidget()),
                  ),
                  Expanded(child: Center(child: kuro)),
                ],
              )
            : Center(child: kuro),
      ),
    );
  }
}
