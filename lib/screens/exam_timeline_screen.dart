import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data.dart';
import '../services/exam_timeline.dart';
import '../services/research_evidence.dart';
import '../widgets/look_ahead_chart.dart';

class ExamTimelineScreen extends StatelessWidget {
  const ExamTimelineScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('기능 2 · 검진값 그래프')),
    body: ListenableBuilder(
      listenable: app,
      builder: (context, _) => ExamTimeline(
        series: buildExamTimeline(app.checkups, today: DateTime.now()),
      ),
    ),
  );
}

class ExamTimeline extends StatelessWidget {
  const ExamTimeline({super.key, required this.series});

  final List<ExamSeries> series;

  @override
  Widget build(BuildContext context) {
    if (series.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('건강검진 결과를 OCR이나 직접 입력으로 저장하면 항목별 그래프가 표시돼요.'),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: series.length + 1,
      itemBuilder: (context, index) => index == 0
          ? const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text('점은 저장된 검진값이에요. 다음 검진을 저장하면 같은 그래프에 새 점이 추가돼요.'),
            )
          : _ExamChart(series: series[index - 1]),
    );
  }
}

class _ExamChart extends StatelessWidget {
  const _ExamChart({required this.series});

  final ExamSeries series;

  String _date(DateTime value) => value.toIso8601String().substring(0, 10);
  String _value(double x) =>
      x.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = series.item;
    final points = series.points;
    final first = points.first;
    final last = points.last;
    final outcome = lookAheadOutcomes
        .where((result) => result.marker == item.name)
        .firstOrNull;
    final min = points.map((point) => point.value).reduce(math.min);
    final max = points.map((point) => point.value).reduce(math.max);
    final padding = math.max((max - min) * .12, math.max(max.abs() * .02, .1));
    final lower = min - padding;
    final upper = max + padding;
    final days = last.date.difference(first.date).inDays;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(item.title, style: theme.textTheme.titleMedium),
            Text('${points.length}건 · ${item.unit}'),
            const SizedBox(height: 8),
            Row(
              children: [
                SizedBox(
                  height: 102,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(_value(upper), style: theme.textTheme.labelSmall),
                      Text(_value(lower), style: theme.textTheme.labelSmall),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: SizedBox(
                    height: 102,
                    child: CustomPaint(
                      painter: _ExamTimelinePainter(
                        points: [
                          for (final point in points)
                            Offset(
                              days == 0
                                  ? .5
                                  : point.date.difference(first.date).inDays /
                                        days,
                              (point.value - lower) / (upper - lower),
                            ),
                        ],
                        color: theme.colorScheme.primary,
                        grid: theme.colorScheme.outlineVariant,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: days == 0
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.spaceBetween,
              children: [
                Text(_date(first.date)),
                if (days != 0) Text(_date(last.date)),
              ],
            ),
            if (points.length == 1)
              Text(
                '${_value(first.value)} ${item.unit} · 검진값 1개로는 변화 방향을 알 수 없어요.',
              ),
            if (points.length > 1)
              ExpansionTile(
                title: const Text('저장된 값 보기'),
                subtitle: Text('최근 ${_value(last.value)} ${item.unit}'),
                tilePadding: EdgeInsets.zero,
                children: [
                  for (final point in points)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(_date(point.date)),
                      trailing: Text('${_value(point.value)} ${item.unit}'),
                    ),
                ],
              ),
            if (outcome != null)
              ExpansionTile(
                title: const Text('논문 속 비교군·개선군 보기'),
                tilePadding: EdgeInsets.zero,
                expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Look AHEAD · 제2형 당뇨병이 있고 과체중 또는 비만인 성인의 연구 집단 평균이에요. 두 집단 모두 지원을 받았어요. 연구 수치는 개인 그래프에 적용하지 않아요.',
                  ),
                  const SizedBox(height: 8),
                  LookAheadChart(outcome: outcome),
                  const SizedBox(height: 8),
                  const SelectableText('Look AHEAD 연구 표 2\n$lookAheadSource'),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _ExamTimelinePainter extends CustomPainter {
  const _ExamTimelinePainter({
    required this.points,
    required this.color,
    required this.grid,
  });

  final List<Offset> points;
  final Color color;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 8.0;
    final height = size.height - 2 * inset;
    final width = size.width - 2 * inset;
    final axis = Paint()..color = grid;
    canvas.drawLine(Offset(0, inset), Offset(size.width, inset), axis);
    canvas.drawLine(
      Offset(0, size.height - inset),
      Offset(size.width, size.height - inset),
      axis,
    );
    final marker = Paint()..color = color;
    final mapped = [
      for (final point in points)
        Offset(inset + point.dx * width, inset + (1 - point.dy) * height),
    ];
    // A repeated date has no known order within that day.
    if (points.map((point) => point.dx).toSet().length == points.length) {
      final line = Paint()
        ..color = color.withAlpha(130)
        ..strokeWidth = 1.5;
      for (var i = 1; i < mapped.length; i++) {
        canvas.drawLine(mapped[i - 1], mapped[i], line);
      }
    }
    for (final point in mapped) {
      canvas.drawCircle(point, 4, marker);
    }
  }

  @override
  bool shouldRepaint(covariant _ExamTimelinePainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.color != color ||
      oldDelegate.grid != grid;
}
