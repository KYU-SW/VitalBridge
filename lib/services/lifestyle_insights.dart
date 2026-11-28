import '../data.dart';
import 'daily_health_service.dart';
import 'exam_units.dart';
import 'goal_rules.dart';
import 'lifestyle_history_service.dart';

const activitySource = 'https://www.who.int/publications/i/item/9789240014886';
const sleepSource = 'https://pmc.ncbi.nlm.nih.gov/articles/PMC4434546/';
const lookAheadSource = 'https://pmc.ncbi.nlm.nih.gov/articles/PMC2665929/';

typedef StudyChange = ({
  String name,
  String unit,
  double intervention,
  double control,
});

const lookAheadChanges = <StudyChange>[
  (name: '공복혈당', unit: 'mg/dL', intervention: -21.5, control: -7.2),
  (name: 'HbA1c', unit: '%p', intervention: -0.64, control: -0.14),
  (name: '수축기혈압', unit: 'mmHg', intervention: -6.8, control: -2.8),
  (name: '이완기혈압', unit: 'mmHg', intervention: -3.0, control: -1.8),
  (name: 'HDL', unit: 'mg/dL', intervention: 3.4, control: 1.4),
  (name: '중성지방', unit: 'mg/dL', intervention: -30.3, control: -14.6),
];

class LifestyleInsights {
  final Checkup? checkup;
  final List<Rec> measurements;
  final DateTime start;
  final DateTime end;
  static const stepWindowDays = 14;
  static const minimumStepDays = 10;

  final double? averageSteps;
  final int validStepDays;
  final double? averageSleep;
  final double? weeklyExercise;
  final List<String> activityRelatedItems;
  final List<String> liverItems;
  final bool needsConsultation;
  final int? stepBaseline;
  final bool canIncreaseActivity;

  LifestyleInsights({
    required this.checkup,
    required this.measurements,
    required this.start,
    required this.end,
    required this.averageSteps,
    required this.validStepDays,
    required this.averageSleep,
    required this.weeklyExercise,
    required this.activityRelatedItems,
    required this.liverItems,
    required this.needsConsultation,
    required this.stepBaseline,
    required this.canIncreaseActivity,
  });

  // The app does not collect the clinical eligibility data for Look AHEAD.
  double? get futureExamValue => null;

  bool get suggestMoreSleep =>
      measurements.isNotEmpty && averageSleep != null && averageSleep! < 420;

  int? get walkingGoal {
    final current = averageSteps;
    final baseline = stepBaseline;
    if (!canIncreaseActivity ||
        needsConsultation ||
        liverItems.isNotEmpty ||
        activityRelatedItems.isEmpty ||
        current == null ||
        baseline == null ||
        baseline <= current) {
      return null;
    }
    return baseline;
  }

  int? get activityGoal {
    final current = weeklyExercise;
    if (!canIncreaseActivity ||
        needsConsultation ||
        liverItems.isNotEmpty ||
        activityRelatedItems.isEmpty ||
        current == null ||
        current >= 150) {
      return null;
    }
    return (current.ceil() + 15).clamp(0, 150);
  }

  factory LifestyleInsights.fromRecords({
    required Iterable<Checkup> checkups,
    required List<DailyHealthRecord> records,
    required DateTime today,
    required bool male,
    Map<DateTime, int>? deviceSteps,
    bool exerciseDataVerified = false,
    bool canIncreaseActivity = false,
  }) {
    final dates = LifestyleHistoryService.completedDates(today, stepWindowDays);
    final exams =
        checkups.where((exam) {
          final date = DateTime.tryParse(exam.date);
          return date != null &&
              date.isBefore(DateTime(today.year, today.month, today.day + 1));
        }).toList()..sort(
          (a, b) => DateTime.parse(b.date).compareTo(DateTime.parse(a.date)),
        );
    final exam = exams.firstOrNull;
    final measurements = [
      for (final rec in exam?.r ?? <Rec>[])
        if (normalizeExamValue(rec.n, rec.v, byName[rec.n]?.unit) != null) rec,
    ];

    final byDate = <DateTime, List<DailyHealthRecord>>{};
    for (final record in records.where((record) => record.valid)) {
      final date = record.date;
      (byDate[DateTime(date.year, date.month, date.day)] ??= []).add(record);
    }
    final steps = <int?>[];
    final sleep = <int?>[];
    final exercise = <int?>[];
    for (final date in dates) {
      final candidates = byDate[date];
      final record = candidates?.length == 1 ? candidates!.single : null;
      final stepsToday = deviceSteps == null
          ? record?.steps
          : deviceSteps[date];
      steps.add(stepsToday != null && stepsToday > 0 ? stepsToday : null);
      final sleepMinutes = record?.sleepMinutes;
      sleep.add(sleepMinutes != null && sleepMinutes > 0 ? sleepMinutes : null);
      final moderate = record?.moderateMinutes;
      final vigorous = record?.vigorousMinutes;
      exercise.add(
        exerciseDataVerified &&
                moderate != null &&
                vigorous != null &&
                moderate >= 0 &&
                vigorous >= 0 &&
                moderate + vigorous <= 1440
            ? moderate + 2 * vigorous
            : null,
      );
    }
    final relevant = measurements.where((rec) {
      final item = byName[rec.n]!;
      return const {'혈압', '혈당', '지질'}.contains(item.cat) &&
          item.judge(rec.v, male) > 0;
    }).toList();
    final liverItems = measurements
        .where((rec) {
          final item = byName[rec.n]!;
          return item.cat == '간기능' && item.judge(rec.v, male) > 0;
        })
        .map((rec) => rec.n)
        .toList();
    return LifestyleInsights(
      checkup: exam,
      measurements: measurements,
      start: dates.first,
      end: dates.last,
      averageSteps: LifestyleHistoryService.average(
        steps,
        minimumValidDays: minimumStepDays,
      ),
      validStepDays: steps.whereType<int>().length,
      averageSleep: GoalRules.averageSleepMinutes(sleep),
      weeklyExercise: GoalRules.weeklyExerciseMinutes(exercise),
      activityRelatedItems: relevant.map((rec) => rec.n).toList(),
      liverItems: liverItems,
      stepBaseline: GoalRules.recommendSteps(steps.sublist(5)),
      canIncreaseActivity: canIncreaseActivity,
      needsConsultation: relevant.any(
        (rec) => byName[rec.n]!.judge(rec.v, male) == 2,
      ),
    );
  }
}
