import 'package:flutter_test/flutter_test.dart';
import 'package:health_check_app/data.dart';
import 'package:health_check_app/services/daily_health_service.dart';
import 'package:health_check_app/services/exam_units.dart';
import 'package:health_check_app/services/lifestyle_insights.dart';
import 'package:health_check_app/services/research_evidence.dart';

void main() {
  final today = DateTime(2026, 11, 28);
  final exam = Checkup('test', '2026-11-01', '', [
    Rec('수축기혈압', 130),
    Rec('공복혈당', double.nan),
  ]);
  final week = [
    for (var day = 14; day >= 1; day--)
      DailyHealthRecord(
        date: DateTime(2026, 11, today.day - day),
        steps: 5000,
        sleepMinutes: 390,
        moderateMinutes: 10,
        vigorousMinutes: 0,
      ),
  ];

  test('converts explicit units and rejects missing or invalid values', () {
    expect(normalizeExamValue('공복혈당', 5, 'mmol/L'), 90);
    expect(normalizeExamValue('공복혈당', 90, 'mg/dL'), 90);
    expect(normalizeExamValue('HbA1c', 48, 'mmol/mol'), closeTo(6.54304, 1e-6));
    expect(normalizeExamValue('공복혈당', 5, null), isNull);
    expect(normalizeExamValue('공복혈당', -5, 'mg/dL'), isNull);
  });

  test('uses both data sources and keeps future individual results null', () {
    final result = LifestyleInsights.fromRecords(
      checkups: [exam],
      records: week,
      today: today,
      male: true,
      exerciseDataVerified: true,
      canIncreaseActivity: true,
    );
    expect(result.measurements.map((item) => item.n), ['수축기혈압']);
    expect(result.averageSteps, 5000);
    expect(result.suggestMoreSleep, isTrue);
    expect(result.activityGoal, 85);
    expect(result.futureExamValue, isNull);
  });

  test('no exam means no personalized recommendation', () {
    final result = LifestyleInsights.fromRecords(
      checkups: [],
      records: week,
      today: today,
      male: true,
    );
    expect(result.checkup, isNull);
    expect(result.suggestMoreSleep, isFalse);
    expect(result.activityGoal, isNull);
    expect(result.futureExamValue, isNull);
  });

  test('insufficient records and duplicate dates do not generate averages', () {
    final result = LifestyleInsights.fromRecords(
      checkups: [exam],
      records: [...week.take(10), week.first],
      today: today,
      male: true,
    );
    expect(result.averageSteps, isNull);
    expect(result.averageSleep, isNull);
    expect(result.activityGoal, isNull);
  });

  test('no watch records leaves lifestyle metrics unavailable', () {
    final result = LifestyleInsights.fromRecords(
      checkups: [exam],
      records: [],
      today: today,
      male: true,
    );
    expect(result.averageSteps, isNull);
    expect(result.averageSleep, isNull);
    expect(result.weeklyExercise, isNull);
  });

  test('compares study groups without rounding intermediate effects', () {
    final forward = compareStudyStepGroups(5000, 7000)!;
    expect(forward.first.value, closeTo(-0.1061168, 1e-8));
    expect(forward[1].value, closeTo(-7.0856, 1e-8));
    expect(forward.last.value, closeTo(2.62956, 1e-8));
    final reverse = compareStudyStepGroups(7000, 5000)!;
    expect(reverse.first.low, closeTo(-forward.first.high, 1e-8));
    expect(reverse.first.high, closeTo(-forward.first.low, 1e-8));
    expect(compareStudyStepGroups(1127, 7000), isNull);
    expect(compareStudyStepGroups(5000, 10001), isNull);
  });

  test('liver findings prompt consultation ahead of exercise increases', () {
    final liver = Checkup('liver', '2026-11-02', '', [
      Rec('ALT', 45),
      Rec('수축기혈압', 130),
    ]);
    final result = LifestyleInsights.fromRecords(
      checkups: [liver],
      records: week,
      today: today,
      male: true,
      exerciseDataVerified: true,
      canIncreaseActivity: true,
    );
    expect(result.liverItems, ['ALT']);
    expect(result.activityGoal, isNull);
    expect(result.walkingGoal, isNull);
  });

  test('a steps goal requires a qualifying exam and explicit agreement', () {
    final rising = [
      for (var i = 0; i < week.length; i++)
        DailyHealthRecord(date: week[i].date, steps: (i + 1) * 500),
    ];
    LifestyleInsights calculate(bool agrees) => LifestyleInsights.fromRecords(
      checkups: [exam],
      records: rising,
      today: today,
      male: true,
      canIncreaseActivity: agrees,
    );
    expect(calculate(false).walkingGoal, isNull);
    expect(calculate(true).walkingGoal, 5500);
    expect(calculate(true).activityGoal, isNull);
  });

  test('device totals fill the analysis without adding stored steps', () {
    final device = {
      for (final record in week.take(10)) record.date: 3000,
      today: 99999,
    };
    final result = LifestyleInsights.fromRecords(
      checkups: [exam],
      records: week,
      today: today,
      male: true,
      deviceSteps: device,
    );
    expect(result.validStepDays, 10);
    expect(result.averageSteps, 3000);
    expect(result.averageSleep, 390);
  });

  test('a device with too few valid days keeps the average unavailable', () {
    final result = LifestyleInsights.fromRecords(
      checkups: [exam],
      records: week,
      today: today,
      male: true,
      deviceSteps: {week.first.date: 3000, week[1].date: 0},
    );
    expect(result.validStepDays, 1);
    expect(result.averageSteps, isNull);
  });

  test('the same step history produces different guidance by exam status', () {
    final rising = [
      for (var i = 0; i < week.length; i++)
        DailyHealthRecord(date: week[i].date, steps: (i + 1) * 500),
    ];
    LifestyleInsights evaluate(double pressure) =>
        LifestyleInsights.fromRecords(
          checkups: [
            Checkup('synthetic', '2026-11-01', '', [Rec('수축기혈압', pressure)]),
          ],
          records: rising,
          today: today,
          male: true,
          canIncreaseActivity: true,
        );
    expect(evaluate(118).activityRelatedItems, isEmpty);
    expect(evaluate(118).walkingGoal, isNull);
    expect(evaluate(130).averageSteps, 3750);
    expect(evaluate(130).activityRelatedItems, ['수축기혈압']);
    expect(evaluate(130).walkingGoal, 5500);
    expect(evaluate(140).walkingGoal, isNull);
    expect(evaluate(140).needsConsultation, isTrue);
  });

  test('suggests a concrete action while steps are missing', () {
    final result = LifestyleInsights.fromRecords(
      checkups: [exam],
      records: [],
      today: today,
      male: true,
    );
    expect(result.walkingGoal, isNull);
    expect(result.primaryAction.title, '식사 뒤 가볍게 걸어 보세요');
  });

  test('prioritizes consultation over a walk when an exam needs review', () {
    final result = LifestyleInsights.fromRecords(
      checkups: [
        Checkup('test', '2026-11-01', '', [Rec('ALT', 45)]),
      ],
      records: week,
      today: today,
      male: true,
    );
    expect(result.primaryAction.title, '검진 결과를 먼저 상담해 보세요');
  });

  test('skips impossible dates and prioritizes severe renal flags', () {
    final result = LifestyleInsights.fromRecords(
      checkups: [
        Checkup('invalid', '2026-11-32', '', [Rec('ALT', 99)]),
        Checkup('invalid day', '2026-09-31', '', [Rec('ALT', 99)]),
        Checkup('renal', '2026-09-30', '', [Rec('크레아티닌', 2.2)]),
      ],
      records: week,
      today: today,
      male: true,
      canIncreaseActivity: true,
    );
    expect(result.checkup?.id, 'renal');
    expect(result.consultationItems, ['크레아티닌']);
    expect(result.primaryAction.title, '검진 결과를 먼저 상담해 보세요');
  });

  test('low fasting glucose blocks an automatic activity goal', () {
    final result = LifestyleInsights.fromRecords(
      checkups: [
        Checkup('low', '2026-11-01', '', [Rec('공복혈당', 55), Rec('수축기혈압', 130)]),
      ],
      records: week,
      today: today,
      male: true,
      canIncreaseActivity: true,
    );
    expect(result.consultationItems, ['공복혈당']);
    expect(result.walkingGoal, isNull);
  });
}
