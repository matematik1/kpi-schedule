import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Акцент новорічної теми: хвойний зелений. Решта кольорів живе в гірлянді.
const Color kFestiveGreen = Color(0xFF1F6B4A);

const List<Color> _bulbs = [Color(0xFFE5383B), Color(0xFFFFC233), Color(0xFF2FA66A), Color(0xFF3F8CFF)];

/// Висота смуги під гірлянду: вміст зсувають на неї, щоб лампочки не лягали на текст.
const double kGarlandHeight = 26;

/// Сніг із кучугурами і гірлянда. Не перехоплює натискання.
///
/// Анімація йде 20 кадрів на секунду від таймера, а не з частотою монітора, і
/// стає на паузу у фоні, щоб не витрачати процесор.
///
/// На Windows пауза настає і без фокуса чи з вимкненими анімаціями системи. На
/// Android ці ознаки не враховуємо: оболонки на кшталт MIUI і режим економії
/// вимикають системні анімації самі, і сніг завмирав би. Тему вимикають у налаштуваннях.
class FestiveOverlay extends StatefulWidget {
  const FestiveOverlay({super.key, required this.dark, this.snow = true, this.garland = true, this.garlandTop = 0, this.bottomInset = 0});

  final bool dark;
  final bool snow;
  final bool garland;

  /// Відступ гірлянди від верху (рядок стану).
  final double garlandTop;

  /// Висота нижньої панелі, над якою лежить сніг.
  final double bottomInset;

  @override
  State<FestiveOverlay> createState() => _FestiveOverlayState();
}

class _FestiveOverlayState extends State<FestiveOverlay> {
  static const _frame = Duration(milliseconds: 50);

  // Один годинник на всі шари: сніг і гірлянда перемальовуються в одному кадрі.
  static final ValueNotifier<double> _time = ValueNotifier(20);
  static final Set<_FestiveOverlayState> _running = {};
  static Timer? _timer;

  late final AppLifecycleListener _lifecycle;
  late final List<_Flake> _flakes = _makeFlakes();

  static List<_Flake> _makeFlakes() {
    final r = math.Random(7);
    return List.generate(70, (_) {
      final depth = r.nextDouble();
      return _Flake(
        x: r.nextDouble(),
        y: r.nextDouble(),
        radius: 1.1 + depth * 2.4,
        speed: 16 + depth * 34,
        sway: 6 + r.nextDouble() * 16,
        phase: r.nextDouble() * math.pi * 2,
      );
    });
  }

  bool get _shouldRun {
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == null || state == AppLifecycleState.resumed) {
      return defaultTargetPlatform == TargetPlatform.android || !MediaQuery.disableAnimationsOf(context);
    }
    return state == AppLifecycleState.inactive && defaultTargetPlatform == TargetPlatform.android;
  }

  void _sync() => _setRunning(_shouldRun);

  void _setRunning(bool run) {
    run ? _running.add(this) : _running.remove(this);
    if (_running.isEmpty) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(_frame, (_) => _time.value += _frame.inMilliseconds / 1000);
    }
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: (_) => _sync());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void dispose() {
    _setRunning(false);
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Stack(
          children: [
            if (widget.snow)
              Positioned.fill(
                bottom: widget.bottomInset,
                child: ClipRect(
                  child: RepaintBoundary(child: CustomPaint(painter: _SnowPainter(_time, _flakes, widget.dark))),
                ),
              ),
            if (widget.garland)
              Positioned(
                top: widget.garlandTop,
                left: 0,
                right: 0,
                height: kGarlandHeight,
                child: RepaintBoundary(child: CustomPaint(painter: _GarlandPainter(_time, widget.dark))),
              ),
          ],
        ),
      ),
    );
  }
}

class _Flake {
  const _Flake({
    required this.x,
    required this.y,
    required this.radius,
    required this.speed,
    required this.sway,
    required this.phase,
  });

  final double x, y, radius, speed, sway, phase;
}

class _SnowPainter extends CustomPainter {
  _SnowPainter(this.time, this.flakes, this.dark) : super(repaint: time);

  final ValueNotifier<double> time;
  final List<_Flake> flakes;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    // На світлому фоні білий сніг не видно, тому він блакитнуватий.
    final color = dark ? const Color(0xFFFFFFFF) : const Color(0xFF8FB3DE);
    final paint = Paint();
    // На вузькому екрані сніжинок менше, щоб не заважали читати.
    final count = (size.width / 14).clamp(24, flakes.length).toInt();
    for (final f in flakes.take(count)) {
      final h = size.height + 20;
      final y = (f.y * h + t * f.speed) % h - 10;
      final x = f.x * size.width + math.sin(t * 0.6 + f.phase) * f.sway;
      paint.color = color.withValues(alpha: 0.25 + f.radius * 0.13);
      canvas.drawCircle(Offset(x, y), f.radius, paint);
    }

    // Кучугури вздовж нижнього краю.
    final drift = Path()..moveTo(0, size.height);
    for (var x = 0.0; x <= size.width + 8; x += 8) {
      drift.lineTo(x, size.height - 7 - math.sin(x / 71) * 3.5 - math.sin(x / 29 + 1) * 1.8);
    }
    drift
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(drift, Paint()..color = dark ? const Color(0xFFDCE7F5) : const Color(0xFFC3D7F0));
  }

  @override
  bool shouldRepaint(_SnowPainter old) => old.dark != dark;
}

class _GarlandPainter extends CustomPainter {
  _GarlandPainter(this.time, this.dark) : super(repaint: time);

  final ValueNotifier<double> time;
  final bool dark;

  static const double _sag = 13;
  static const int _perSpan = 6;
  static const Color _socket = Color(0xFF2B5A43);

  @override
  void paint(Canvas canvas, Size size) {
    final spans = math.max(2, (size.width / 190).round());
    final w = size.width / spans;
    final wire = Path()..moveTo(0, 0);
    for (var i = 0; i < spans; i++) {
      wire.quadraticBezierTo(w * (i + 0.5), _sag * 2, w * (i + 1), 0);
    }
    canvas.drawPath(
      wire,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = dark ? const Color(0xFF6FA287) : _socket,
    );

    final fill = Paint();
    for (var n = 0; n < spans * _perSpan; n++) {
      final u = (n % _perSpan + 0.5) / _perSpan;
      final p = Offset(w * (n ~/ _perSpan + u), 4 * _sag * u * (1 - u));
      final kind = n % _bulbs.length;
      final c = _bulbs[kind];
      final glow = 0.5 + 0.5 * math.sin(time.value * 1.8 + kind * math.pi / 2);
      canvas.drawCircle(p.translate(0, 6), 8, fill..color = c.withValues(alpha: 0.26 * glow));
      canvas.drawRect(Rect.fromCenter(center: p.translate(0, 1.5), width: 3, height: 3), fill..color = _socket);
      canvas.drawOval(
        Rect.fromCenter(center: p.translate(0, 6.5), width: 6, height: 8),
        fill..color = Color.lerp(c.withValues(alpha: 0.6), c, glow)!,
      );
    }
  }

  @override
  bool shouldRepaint(_GarlandPainter old) => old.dark != dark;
}
