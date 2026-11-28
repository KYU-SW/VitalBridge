import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data.dart';
import '../services/daily_health_service.dart';
import '../services/health_service.dart';
import '../services/lifestyle_history_service.dart';
import '../services/lifestyle_insights.dart';
import '../services/research_evidence.dart';

class LifestyleInsightsScreen extends StatefulWidget {
  const LifestyleInsightsScreen({super.key});

  @override
  State<LifestyleInsightsScreen> createState() =>
      _LifestyleInsightsScreenState();
}

class _LifestyleInsightsScreenState extends State<LifestyleInsightsScreen> {
  late Future<List<DailyHealthRecord>> _records = _load();
  bool _canIncreaseActivity = false;
  int _referenceGroup = 5000;
  int _comparisonGroup = 7000;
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
              _card('최근 건강검진 실측값', [
                if (insights.checkup != null)
                  Text('검진일 ${insights.checkup!.date}'),
                if (insights.measurements.isEmpty)
                  const Text('표시할 검진 수치가 없습니다.'),
                for (final rec in insights.measurements)
                  Text('${rec.n}  ${f(rec.v)} ${byName[rec.n]!.unit}'),
                if (insights.measurements.isNotEmpty)
                  const Text('판정은 검진 결과지의 참고범위와 의료진의 설명을 확인해 주세요.'),
              ]),
              _card('최근 생활패턴', [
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
                    '${_deviceSteps != null ? 'Health Connect' : '저장된 기록'} · 유효 ${insights.validStepDays}/${LifestyleInsights.stepWindowDays}일'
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
                Text('주간 운동  ${_summary(insights.weeklyExercise, '분')}'),
                if (insights.weeklyExercise == null)
                  const Text('강도별 운동 기록이 검증되면 주간 운동량을 표시합니다.'),
              ]),
              _card('실천할 생활습관', [
                if (insights.needsConsultation)
                  const Text(
                    '검진 결과지를 가지고 의료진과 상담하고, 운동량을 늘리기 전에 안전한 활동 범위를 확인하세요.',
                  ),
                if (insights.liverItems.isNotEmpty) ...[
                  Text('결과지에서 확인할 간 수치  ${insights.liverItems.join(', ')}'),
                  const Text(
                    '검진 결과지를 가지고 상담해 원인과 추가 검사 필요성을 먼저 확인하세요. 운동 연구 결과는 아래 간수치 카드에서 확인할 수 있어요.',
                  ),
                ],
                if (insights.activityRelatedItems.isNotEmpty) ...[
                  Text(
                    '검진에서 함께 볼 항목  ${insights.activityRelatedItems.join(', ')}',
                  ),
                  if (!insights.needsConsultation &&
                      insights.liverItems.isEmpty &&
                      (insights.stepBaseline != null ||
                          insights.weeklyExercise != null))
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('성인이며 운동 제한이나 안전상 우려가 없어요'),
                      value: _canIncreaseActivity,
                      onChanged: (value) =>
                          setState(() => _canIncreaseActivity = value ?? false),
                    ),
                  if (insights.activityGoal case final goal?)
                    Text('이번 주에는 빠르게 걷기 등 중강도 활동을 주 $goal분 목표로 나누어 실천해 보세요.')
                  else if (insights.walkingGoal case final goal?)
                    Text(
                      '이번 주에는 평소 걷는 경로에 짧은 산책을 더해 하루 $goal보를 시도해 보세요. 최근 유효한 9일 기록으로 계산한 목표예요.',
                    )
                  else
                    const Text('성인 신체활동 지침의 일반 권고는 주 150~300분의 중강도 유산소 활동입니다.'),
                  const SelectableText('WHO 신체활동 지침\n$activitySource'),
                ],
                if (insights.suggestMoreSleep) ...[
                  const Text(
                    '이번 주에는 평소보다 15~30분 일찍 잠자리에 들어 수면 시간을 확보해 보세요. 성인 수면 권고는 규칙적으로 7시간 이상입니다.',
                  ),
                  const SelectableText('AASM·SRS 성인 수면 권고\n$sleepSource'),
                ],
                if (insights.activityRelatedItems.isEmpty &&
                    insights.liverItems.isEmpty &&
                    !insights.suggestMoreSleep)
                  const Text('현재 기록으로 제시할 맞춤 행동이 없습니다.'),
              ]),
              _card('연구에서 관찰한 1년 변화', [
                const Text(
                  'Look AHEAD · 제2형 당뇨병이 있으며 과체중 또는 비만인 45~74세 성인 5,145명',
                ),
                const Text(
                  '중재군은 식사 조절과 주 175분 신체활동을 목표로 행동 지원을 받았습니다. 비교군은 당뇨병 교육·지원 모임에 참여했습니다.',
                ),
                const Text('아래 값은 연구 참가자의 평균 변화입니다. 개인별 결과는 다를 수 있습니다.'),
                for (final change in lookAheadChanges)
                  _StudyBars(change: change),
                const SelectableText(
                  'Look AHEAD Research Group (2007), 표 2\n$lookAheadSource',
                ),
              ]),
              _card('걸음 수가 다른 연구 집단 비교', [
                const Text(
                  'Hamer 등 · 46세 성인 최대 4,665명. 허벅지 가속도계로 측정한 걸음 수와 검진 지표의 횡단면 연관성입니다.',
                ),
                const Text('가상의 집단 평균을 비교합니다. 95% 신뢰구간은 집단 추정의 불확실성을 나타냅니다.'),
                _stepGroup(
                  '기준 집단',
                  _referenceGroup,
                  (value) => setState(() => _referenceGroup = value),
                ),
                _stepGroup(
                  '비교 집단',
                  _comparisonGroup,
                  (value) => setState(() => _comparisonGroup = value),
                ),
                for (final estimate in compareStudyStepGroups(
                  _referenceGroup,
                  _comparisonGroup,
                )!)
                  _estimate(estimate),
                const Text('중성지방의 연관성은 추가 보정에서 약해졌습니다.'),
                const SelectableText(hamerSource),
              ]),
              _study(
                '유산소 운동과 혈압',
                '고혈압 성인 1,787명이 참여한 무작위시험 34개. 연구마다 기간이 다르며 아래는 주 150분 유산소 운동에서 추정한 비교군 대비 효과입니다.',
                exerciseBloodPressure,
                'https://pubmed.ncbi.nlm.nih.gov/37872373/',
              ),
              _card('구조화 운동과 HbA1c', const [
                Text(
                  '제2형 당뇨병 환자의 12주 이상 무작위시험을 종합한 결과입니다. 운동군과 대조군 사이의 HbA1c 변화 차이를 주당 운동량 하위군별로 비교했습니다.',
                ),
                Text('주 150분 이하  −0.36 %p\n주 150분 초과  −0.89 %p'),
                SelectableText('https://doi.org/10.1001/jama.2011.576'),
              ]),
              _study(
                '운동 훈련과 혈중 지질',
                '성인 8,673명의 무작위시험 148개. 유산소·근력·복합 운동을 3~52주 실시한 집단과 비운동 대조군의 평균 차이입니다.',
                exerciseLipids,
                'https://doi.org/10.1007/s40279-024-02115-z',
              ),
              _study(
                '운동 훈련과 간수치',
                '비알코올성 지방간 환자 대상 운동 연구를 종합했습니다. 연구마다 기간과 운동 방식이 달랐고 연구 간 차이가 컸습니다.',
                exerciseLiver,
                liverSource,
              ),
              const Text(kDisc),
            ],
          );
        },
      ),
    ),
  );

  Widget _stepGroup(String label, int value, ValueChanged<int> onChanged) =>
      DropdownButtonFormField<int>(
        initialValue: value,
        decoration: InputDecoration(labelText: '$label 평균 걸음 수'),
        items: [
          for (var steps = 2000; steps <= 10000; steps += 1000)
            DropdownMenuItem(value: steps, child: Text('$steps보/일')),
        ],
        onChanged: (selected) {
          if (selected != null) onChanged(selected);
        },
      );

  Widget _estimate(StudyEstimate estimate) => Text(
    '${estimate.marker}  ${estimate.value.toStringAsFixed(estimate.unit == '%p' ? 3 : 2)} ${estimate.unit}'
    '\n95% CI ${estimate.low.toStringAsFixed(estimate.unit == '%p' ? 3 : 2)} ~ ${estimate.high.toStringAsFixed(estimate.unit == '%p' ? 3 : 2)}',
  );

  Widget _study(
    String title,
    String description,
    List<StudyEstimate> estimates,
    String source,
  ) => _card(title, [
    Text(description),
    for (final estimate in estimates) _estimate(estimate),
    SelectableText(source),
  ]);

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

class _StudyBars extends StatelessWidget {
  final StudyChange change;
  const _StudyBars({required this.change});

  @override
  Widget build(BuildContext context) {
    final scale = math.max(change.intervention.abs(), change.control.abs());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(change.name, style: Theme.of(context).textTheme.titleSmall),
        _bar('중재군', change.intervention, scale, kPri),
        _bar(
          '비교군',
          change.control,
          scale,
          Theme.of(context).colorScheme.secondary,
        ),
      ],
    );
  }

  Widget _bar(String label, double value, double scale, Color color) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('$label  ${value > 0 ? '+' : ''}${f(value)} ${change.unit}'),
        LinearProgressIndicator(
          value: value.abs() / scale,
          color: color,
          minHeight: 6,
          semanticsLabel: '$label 변화량의 크기',
        ),
      ],
    ),
  );
}
