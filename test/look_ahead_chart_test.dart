import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_check_app/widgets/look_ahead_chart.dart';
import 'package:health_check_app/services/research_evidence.dart';

void main() {
  testWidgets('shows both cohorts at baseline and year one', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: LookAheadChart(outcome: lookAheadOutcomes.first),
          ),
        ),
      ),
    );
    expect(find.text('시작 · 0'), findsOneWidget);
    expect(find.text('1년 후'), findsOneWidget);
    expect(find.text('기본 교육·지원'), findsOneWidget);
    expect(find.text('생활습관 개선 프로그램'), findsOneWidget);
    expect(find.text('-0.14 %p'), findsOneWidget);
    expect(find.text('-0.64 %p'), findsOneWidget);
  });

  testWidgets('shows the reported LDL result without assuming a benefit', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: LookAheadChart(
              outcome: lookAheadOutcomes.singleWhere((r) => r.marker == 'LDL'),
            ),
          ),
        ),
      ),
    );
    expect(find.text('-5.7 mg/dL'), findsOneWidget);
    expect(find.text('-5.2 mg/dL'), findsOneWidget);
    expect(find.textContaining('더 많이 줄었다고 판단하기 어려웠어요'), findsOneWidget);
  });

  test('preserves changes published in Table 2 when rounded means differ', () {
    final bloodPressure = lookAheadOutcomes.singleWhere(
      (item) => item.marker == '이완기혈압',
    );
    final hdl = lookAheadOutcomes.singleWhere((item) => item.marker == 'HDL');
    expect(bloodPressure.interventionChange, -3.0);
    expect(hdl.controlChange, 1.4);
  });
}
