import '../data.dart';
import 'daily_health_service.dart';
import 'exam_units.dart';
import 'goal_rules.dart';
import 'lifestyle_history_service.dart';

const activitySource = 'https://www.who.int/publications/i/item/9789240014886';
const sleepSource = 'https://pmc.ncbi.nlm.nih.gov/articles/PMC4434546/';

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
  final List<String> consultationItems;
  bool get needsConsultation => consultationItems.isNotEmpty;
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
    required this.consultationItems,
    required this.stepBaseline,
    required this.canIncreaseActivity,
  });

  // The app does not collect the clinical eligibility data for Look AHEAD.
  double? get futureExamValue => null;

  bool get suggestMoreSleep =>
      measurements.isNotEmpty && averageSleep != null && averageSleep! < 420;

  bool get prioritizeConsultation => needsConsultation || liverItems.isNotEmpty;

  ({String title, String detail}) get primaryAction {
    if (prioritizeConsultation) {
      return (
        title: '검진 결과를 먼저 상담해 보세요',
        detail: '결과지를 가지고 의료진과 상담하고, 운동을 늘리기 전에 안전한 범위를 확인해 보세요.',
      );
    }
    if (activityGoal case final minutes?) {
      return (
        title: '이번 주에 중강도 활동을 $minutes분 해보세요',
        detail: '빠르게 걷는 시간을 며칠에 나눠 실천해 보세요.',
      );
    }
    if (walkingGoal case final steps?) {
      return (
        title: '오늘의 걸음 목표 후보는 $steps보예요',
        detail: '최근에 걸었던 수준을 바탕으로 했어요. 평소보다 많이 높은 목표라면 가까운 거리부터 천천히 늘려 보세요.',
      );
    }
    if (suggestMoreSleep) {
      return (
        title: '오늘은 15~30분 일찍 잠자리에 들어 보세요',
        detail: '최근에 평균 7시간보다 적게 잤어요. 오늘 저녁에 일찍 잘 수 있도록 알람을 맞춰 보세요.',
      );
    }
    if (activityRelatedItems.isNotEmpty) {
      return (
        title: '식사 뒤 가볍게 걸어 보세요',
        detail:
            '걷기 제한이 없는 성인이라면 편한 속도로 짧게 산책해 보세요. 기록이 쌓이면 걸음 수 목표도 확인할 수 있어요.',
      );
    }
    return (
      title: '오늘 잠자리에 들 시간과 내일 일어날 시간을 정해 보세요',
      detail: '매일 비슷한 시간에 자고 일어나는 것부터 시작해 보세요.',
    );
  }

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
    final exams = checkups.where((exam) {
      final date = exam.recordedDate;
      return date != null &&
          date.isBefore(DateTime(today.year, today.month, today.day + 1));
    }).toList()..sort((a, b) => b.recordedDate!.compareTo(a.recordedDate!));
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
      consultationItems: [
        for (final rec in measurements)
          if ((rec.n == '공복혈당' && rec.v < 70) ||
              byName[rec.n]!.judge(rec.v, male) == 2 &&
                  const {
                    '혈압',
                    '혈당',
                    '지질',
                    '혈액/빈혈',
                    '신장(콩팥)',
                  }.contains(byName[rec.n]!.cat))
            rec.n,
      ],
    );
  }
}
