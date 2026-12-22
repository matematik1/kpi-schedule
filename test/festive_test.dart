import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kpi_schedule/ui/festive.dart';

/// Чи змінюється картинка за секунду.
Future<bool> _moves(WidgetTester t, {required bool noAnimations, AppLifecycleState state = AppLifecycleState.resumed}) async {
  final key = GlobalKey();
  await t.pumpWidget(MediaQuery(
    data: MediaQueryData(size: const Size(400, 800), disableAnimations: noAnimations),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(key: key, child: const FestiveOverlay(dark: true)),
    ),
  ));
  for (final s in switch (state) {
    AppLifecycleState.inactive => [AppLifecycleState.inactive],
    AppLifecycleState.paused => [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused],
    _ => <AppLifecycleState>[],
  }) {
    t.binding.handleAppLifecycleStateChanged(s);
  }
  Future<List<int>> grab() async => (await t.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
        return (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
      }))!;
  final before = await grab();
  await t.pump(const Duration(seconds: 1));
  // Без фокуса й у фоні кадри в тесті не плануються, тож малюємо примусово.
  t.binding.scheduleForcedFrame();
  await t.pump();
  final after = await grab();
  await t.pumpWidget(const SizedBox());
  if (state == AppLifecycleState.paused) {
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  }
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  return !listEquals(before, after);
}

void main() {
  final android = TargetPlatformVariant.only(TargetPlatform.android);
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);

  testWidgets('Android: сніг іде, навіть коли система вимкнула анімації', (t) async {
    expect(await _moves(t, noAnimations: true), isTrue);
  }, variant: android);
  testWidgets('Android: сніг іде у стані inactive', (t) async {
    expect(await _moves(t, noAnimations: false, state: AppLifecycleState.inactive), isTrue);
  }, variant: android);
  testWidgets('Android: у фоні пауза', (t) async {
    expect(await _moves(t, noAnimations: false, state: AppLifecycleState.paused), isFalse);
  }, variant: android);
  testWidgets('Windows: без анімацій системи картинка статична', (t) async {
    expect(await _moves(t, noAnimations: true), isFalse);
    expect(await _moves(t, noAnimations: false), isTrue);
  }, variant: windows);
}
