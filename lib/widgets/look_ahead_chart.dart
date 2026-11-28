import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/research_evidence.dart';

class LookAheadChart extends StatefulWidget {
  const LookAheadChart({super.key, this.initialMarker});

  final String? initialMarker;

  @override
  State<LookAheadChart> createState() => _LookAheadChartState();
}

class _LookAheadChartState extends State<LookAheadChart> {
  late LookAheadOutcome _outcome =
      lookAheadOutcomes
          .where((result) => result.marker == widget.initialMarker)
          .firstOrNull ??
      lookAheadOutcomes.first;

  @override
  Widget build(BuildContext context) {
    final outcome = _outcome;
    final values = [
      outcome.control.baseline,
      outcome.control.yearOne,
      outcome.intervention.baseline,
      outcome.intervention.yearOne,
    ];
    final step = outcome.unit == '%' ? 0.2 : 5.0;
    final lower = (values.reduce(math.min) / step).floor() * step;
    final upper = (values.reduce(math.max) / step).ceil() * step;
    final colors = Theme.of(context).colorScheme;
    final control = _GroupChart(
      title: '비교군',
      subtitle: '당뇨병 교육·지원',
      points: outcome.control,
      unit: outcome.unit,
      lower: lower,
      upper: upper,
      color: colors.secondary,
    );
    final intervention = _GroupChart(
      title: '개선군',
      subtitle: '식사 조절·운동·행동 지원',
      points: outcome.intervention,
      unit: outcome.unit,
      lower: lower,
      upper: upper,
      color: colors.primary,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<LookAheadOutcome>(
          initialValue: outcome,
          decoration: const InputDecoration(labelText: '비교할 검진 항목'),
          isExpanded: true,
          items: [
            for (final result in lookAheadOutcomes)
              DropdownMenuItem(value: result, child: Text(result.marker)),
          ],
          onChanged: (result) {
            if (result != null) setState(() => _outcome = result);
          },
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 540) {
              return Column(
                children: [control, const SizedBox(height: 8), intervention],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: control),
                const SizedBox(width: 8),
                Expanded(child: intervention),
              ],
            );
          },
        ),
        if (outcome.marker == 'LDL')
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('LDL 변화량의 집단 간 차이는 통계적으로 유의하지 않았어요(p=0.49).'),
          ),
      ],
    );
  }
}

class _GroupChart extends StatelessWidget {
  const _GroupChart({
    required this.title,
    required this.subtitle,
    required this.points,
    required this.unit,
    required this.lower,
    required this.upper,
    required this.color,
  });

  final String title;
  final String subtitle;
  final TrialMeasurements points;
  final String unit;
  final double lower;
  final double upper;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final decimals = unit == '%' ? 2 : 1;
    String number(double value) => value.toStringAsFixed(decimals);

    Widget endpoint(String time, double value) => Expanded(
      child: Column(
        children: [
          Text(time, style: theme.textTheme.labelMedium),
          Text('${number(value)} $unit', style: theme.textTheme.titleSmall),
        ],
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(color: color),
            ),
            Text(subtitle, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            SizedBox(
              height: 104,
              child: ExcludeSemantics(
                child: Row(
                  children: [
                    Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(number(upper), style: theme.textTheme.labelSmall),
                        Text(
                          number((lower + upper) / 2),
                          style: theme.textTheme.labelSmall,
                        ),
                        Text(number(lower), style: theme.textTheme.labelSmall),
                      ],
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: CustomPaint(
                        painter: _EndpointsPainter(
                          baseline: (points.baseline - lower) / (upper - lower),
                          yearOne: (points.yearOne - lower) / (upper - lower),
                          color: color,
                          grid: theme.colorScheme.outlineVariant,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 32, top: 4),
              child: Row(
                children: [
                  endpoint('시작', points.baseline),
                  endpoint('1년 후', points.yearOne),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EndpointsPainter extends CustomPainter {
  const _EndpointsPainter({
    required this.baseline,
    required this.yearOne,
    required this.color,
    required this.grid,
  });

  final double baseline;
  final double yearOne;
  final Color color;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 8.0;
    final height = size.height - 2 * inset;
    for (var tick = 0; tick <= 2; tick++) {
      final y = inset + height * tick / 2;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()..color = grid,
      );
    }
    final start = Offset(size.width * .25, inset + height * (1 - baseline));
    final end = Offset(size.width * .75, inset + height * (1 - yearOne));
    final connector = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    for (var i = 0; i < 12; i++) {
      canvas.drawLine(
        Offset.lerp(start, end, i / 12)!,
        Offset.lerp(start, end, (i + .55) / 12)!,
        connector,
      );
    }
    canvas.drawCircle(start, 5, Paint()..color = color);
    canvas.drawCircle(end, 5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _EndpointsPainter oldDelegate) =>
      oldDelegate.baseline != baseline ||
      oldDelegate.yearOne != yearOne ||
      oldDelegate.color != color ||
      oldDelegate.grid != grid;
}
