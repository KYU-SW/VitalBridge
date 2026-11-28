import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_check_app/data.dart';
import 'package:health_check_app/screens/exam_timeline_screen.dart';
import 'package:health_check_app/screens/upload_screen.dart';
import 'package:health_check_app/services/exam_timeline.dart';

void main() {
  final today = DateTime(2026, 11, 28);
  test(
    'groups stored OCR and manual measurements under the same dated chart',
    () {
      final series = buildExamTimeline([
        Checkup('manual', '2026-11-28', '', [
          Rec('LDL', 98),
          Rec('크레아티닌', 0.9),
        ]),
        Checkup(
          'ocr',
          '2025-02-13',
          '',
          parseOcrResults('LDL: 107 mg/dL\nALT: 30 U/L'),
        ),
        Checkup('invalid', '2026-01-01', '', [Rec('LDL', double.nan)]),
        Checkup('future', '2027-01-01', '', [Rec('LDL', 500)]),
      ], today: today);
      expect(series.map((s) => s.item.name), ['LDL', 'ALT', '크레아티닌']);
      final ldl = series.first.points;
      expect(ldl.map((p) => p.value), [107, 98]);
      expect(ldl.map((p) => p.date), [
        DateTime.utc(2025, 2, 13),
        DateTime.utc(2026, 11, 28),
      ]);
      expect(series[1].points.single.value, 30);
    },
  );

  test('includes every supported saved item and retains same-date results', () {
    final series = buildExamTimeline([
      Checkup('all', '2026-11-28', '', [
        for (final item in items) Rec(item.name, 10),
      ]),
      Checkup('same day', '2026-11-28', '', [Rec('LDL', 11)]),
    ], today: today);
    expect(series.map((s) => s.item.name), items.map((i) => i.name));
    expect(
      series
          .singleWhere((s) => s.item.name == 'LDL')
          .points
          .map((p) => p.value),
      unorderedEquals([10, 11]),
    );
  });

  testWidgets('renders personal chart values and research only when expanded', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final series = buildExamTimeline([
      Checkup('a', '2026-11-27', '', [Rec('LDL', 107)]),
      Checkup('b', '2026-11-28', '', [Rec('LDL', 98), Rec('크레아티닌', 0.9)]),
    ], today: today);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ExamTimeline(series: series)),
      ),
    );
    expect(find.text('2026-11-27'), findsOneWidget);
    expect(find.text('최근 98 mg/dL'), findsOneWidget);
    expect(find.textContaining('0.9 mg/dL · 검진값 1개'), findsOneWidget);
    expect(find.text('기본 교육·지원'), findsNothing);
    await tester.tap(find.text('생활습관에 따른 연구 결과 보기'));
    await tester.pumpAndSettle();
    expect(find.text('기본 교육·지원'), findsOneWidget);
    expect(find.text('생활습관 개선 프로그램'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('omits impossible calendar dates rather than rolling them over', () {
    final invalid = Checkup('invalid', '2026-02-30', '', [Rec('LDL', 107)]);
    expect(buildExamTimeline([invalid], today: today), isEmpty);
  });
}
