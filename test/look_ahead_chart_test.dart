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
    expect(find.text('시작'), findsNWidgets(2));
    expect(find.text('1년 후'), findsNWidgets(2));
    expect(find.text('7.29 %'), findsOneWidget);
    expect(find.text('7.15 %'), findsOneWidget);
    expect(find.text('7.25 %'), findsOneWidget);
    expect(find.text('6.61 %'), findsOneWidget);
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
    expect(find.text('106.7 mg/dL'), findsOneWidget);
    expect(find.text('107.0 mg/dL'), findsOneWidget);
    expect(find.textContaining('p=0.49'), findsOneWidget);
  });
}
