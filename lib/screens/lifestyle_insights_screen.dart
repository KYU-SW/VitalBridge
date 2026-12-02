import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data.dart';
import '../services/daily_health_service.dart';
import '../services/health_service.dart';
import '../services/lifestyle_history_service.dart';
import '../services/lifestyle_insights.dart';
import 'exam_timeline_screen.dart';

class LifestyleInsightsScreen extends StatefulWidget {
  const LifestyleInsightsScreen({super.key});

  @override
  State<LifestyleInsightsScreen> createState() =>
      _LifestyleInsightsScreenState();
}

class _LifestyleInsightsScreenState extends State<LifestyleInsightsScreen> {
  late Future<List<DailyHealthRecord>> _records = _load();
  bool _canIncreaseActivity = false;
  Map<DateTime, int>? _deviceSteps;
  bool _readingSteps = false;
  String? _stepError;

  Future<void> _readDeviceSteps() async {
    if (_readingSteps) return;
    setState(() {
      _readingSteps = true;
      _stepError = null;
      _deviceSteps = null;
    });

    try {
      final health = HealthService();
      await health.initialize();
      if (!mounted) return;
      if (!await health.requestStepsPermission()) {
        if (mounted) {
          setState(() => _stepError = '걸음 수 읽기 권한이 필요해요.');
        }
        return;
      }
      if (!mounted) return;
      final days = LifestyleHistoryService.completedDates(
        DateTime.now(),
        LifestyleInsights.stepWindowDays,
      );
      final steps = await health.readDailyStepTotals(days);
      if (mounted) setState(() => _deviceSteps = steps);
    } catch (_) {
      if (mounted) {
        setState(
          () => _stepError =
              '걸음 수를 가져오지 못했어요. Health Connect의 연결 상태와 권한을 확인해 주세요.',
        );
      }
    } finally {
      if (mounted) setState(() => _readingSteps = false);
    }
  }

  Future<List<DailyHealthRecord>> _load() => LifestyleHistoryService()
      .loadHistory(days: LifestyleInsights.stepWindowDays);

  String _date(DateTime date) => date.toIso8601String().split('T').first;

  String _summary(double? value, String unit) =>
      value == null ? '기록 부족' : '${value.round()} $unit';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('생활 맞춤 제안'),
      actions: [
        IconButton(
          tooltip: '새로고침',
          onPressed: () => setState(() => _records = _load()),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder<List<DailyHealthRecord>>(
      future: _records,
      builder: (context, snapshot) => ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final insights = LifestyleInsights.fromRecords(
            checkups: app.checkups,
            records: snapshot.connectionState == ConnectionState.done
                ? snapshot.data ?? const []
                : const [],
            deviceSteps: _deviceSteps,
            canIncreaseActivity: _canIncreaseActivity,
            today: DateTime.now(),
            male: app.male,
          );
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _card('오늘 해볼 행동', [
                Text(
                  insights.primaryAction.title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(insights.primaryAction.detail),
                if (insights.prioritizeConsultation ||
                    insights.activityRelatedItems.isNotEmpty)
                  Text(
                    '검진에서 확인할 항목  ${{...insights.activityRelatedItems, ...insights.liverItems, ...insights.consultationItems}.join(', ')}',
                  ),
                if (insights.checkup case final exam?)
                  Text('최근 검진일 ${exam.date}'),
                if (!insights.prioritizeConsultation &&
                    insights.activityRelatedItems.isNotEmpty &&
                    (insights.stepBaseline != null ||
                        insights.weeklyExercise != null))
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('성인이며 운동에 제한이 없어요'),
                    value: _canIncreaseActivity,
                    onChanged: (value) =>
                        setState(() => _canIncreaseActivity = value ?? false),
                  ),
                if (!insights.prioritizeConsultation &&
                    insights.suggestMoreSleep &&
                    (insights.walkingGoal != null ||
                        insights.activityGoal != null))
                  const Text('수면도 챙겨 보세요. 오늘은 15~30분 일찍 잠자리에 들어 보세요.'),
              ]),
              _card('내 검진값 변화', [
                const Text('OCR이나 직접 입력으로 저장한 검진값을 항목별 날짜 그래프로 확인해요.'),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ExamTimelineScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.show_chart),
                  label: const Text('항목별 그래프 보기'),
                ),
              ]),
              _card('최근 생활 기록', [
                Text('${_date(insights.start)} ~ ${_date(insights.end)}'),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const LinearProgressIndicator()
                else if (snapshot.hasError)
                  const Text('생활 기록을 불러오지 못했습니다. 새로고침해 주세요.'),
                Text('하루 평균 걸음 수  ${_summary(insights.averageSteps, '보')}'),
                if (_deviceSteps != null ||
                    snapshot.connectionState == ConnectionState.done &&
                        !snapshot.hasError)
                  Text(
                    '최근 ${LifestyleInsights.stepWindowDays}일 중 ${insights.validStepDays}일 기록'
                    '${insights.averageSteps == null ? ' · 평균에는 ${LifestyleInsights.minimumStepDays}일 필요' : ''}',
                  ),
                if (!kIsWeb &&
                    defaultTargetPlatform == TargetPlatform.android) ...[
                  OutlinedButton.icon(
                    onPressed: _readingSteps ? null : _readDeviceSteps,
                    icon: const Icon(Icons.directions_walk),
                    label: Text(_readingSteps ? '걸음 기록 읽는 중…' : '휴대폰 걸음 기록 읽기'),
                  ),
                  const Text('최근 14일의 걸음 수를 이 화면에서만 사용해요.'),
                  if (_stepError case final message?) Text(message),
                ],
                Text('하루 평균 수면  ${_summary(insights.averageSleep, '분')}'),
                if (insights.weeklyExercise != null)
                  Text('주간 운동  ${_summary(insights.weeklyExercise, '분')}'),
              ]),
              const Text(kDisc),
            ],
          );
        },
      ),
    ),
  );

  Widget _card(String title, List<Widget> children) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          for (final child in children) ...[const SizedBox(height: 8), child],
        ],
      ),
    ),
  );
}
