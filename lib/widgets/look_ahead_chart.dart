import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/research_evidence.dart';

class LookAheadChart extends StatelessWidget {
  const LookAheadChart({super.key, required this.outcome});

  final LookAheadOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final controlColor = theme.colorScheme.secondary;
    final interventionColor = theme.colorScheme.primary;
    final control = outcome.control.yearOne - outcome.control.baseline;
    final intervention =
        outcome.intervention.yearOne - outcome.intervention.baseline;
    final scale = math.max(control.abs(), intervention.abs()) * 1.25;
    final changeUnit = outcome.unit == '%' ? '%p' : outcome.unit;
    String change(double value) {
      final decimals = outcome.unit == '%' ? 2 : 1;
      return '${value > 0 ? '+' : ''}${value.toStringAsFixed(decimals)} $changeUnit';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('시작할 때보다 얼마나 달라졌을까?', style: theme.textTheme.titleSmall),
        const Text('두 그룹 모두 시작값을 0으로 맞춰, 1년 동안 달라진 양을 비교해요.'),
        const SizedBox(height: 8),
        SizedBox(
          height: 124,
          child: ExcludeSemantics(
            child: CustomPaint(
              painter: _BranchPainter(
                control: control / scale,
                intervention: intervention / scale,
                controlColor: controlColor,
                interventionColor: interventionColor,
                grid: theme.colorScheme.outline,
              ),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [Text('시작 · 0'), Text('1년 후')],
          ),
        ),
        const SizedBox(height: 8),
        _legend('기본 교육·지원', change(control), controlColor, dashed: true),
        const SizedBox(height: 4),
        _legend('생활습관 개선 프로그램', change(intervention), interventionColor),
        if (outcome.marker == 'LDL')
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('이 연구에서 LDL은 두 그룹 모두 비슷하게 줄었어요.'),
          ),
      ],
    );
  }

  Widget _legend(
    String label,
    String value,
    Color color, {
    bool dashed = false,
  }) => Row(
    children: [
      Icon(
        dashed ? Icons.more_horiz : Icons.horizontal_rule,
        color: color,
        size: 18,
      ),
      const SizedBox(width: 6),
      Expanded(child: Text(label)),
      Text(value),
    ],
  );
}

class _BranchPainter extends CustomPainter {
  const _BranchPainter({
    required this.control,
    required this.intervention,
    required this.controlColor,
    required this.interventionColor,
    required this.grid,
  });

  final double control;
  final double intervention;
  final Color controlColor;
  final Color interventionColor;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    final start = Offset(12, middle);
    final endX = size.width - 12;
    final controlEnd = Offset(endX, middle - control * (middle - 8));
    final interventionEnd = Offset(endX, middle - intervention * (middle - 8));
    canvas.drawLine(
      start,
      Offset(endX, middle),
      Paint()..color = grid.withAlpha(120),
    );
    final improvedPaint = Paint()
      ..color = interventionColor
      ..strokeWidth = 2.5;
    canvas.drawLine(start, interventionEnd, improvedPaint);

    final comparisonPaint = Paint()
      ..color = controlColor
      ..strokeWidth = 2;
    for (var i = 0; i < 14; i++) {
      canvas.drawLine(
        Offset.lerp(start, controlEnd, i / 14)!,
        Offset.lerp(start, controlEnd, (i + .55) / 14)!,
        comparisonPaint,
      );
    }
    canvas.drawCircle(start, 4, Paint()..color = grid);
    canvas.drawCircle(interventionEnd, 4, improvedPaint);
    canvas.drawCircle(
      controlEnd,
      5,
      comparisonPaint..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _BranchPainter oldDelegate) =>
      oldDelegate.control != control ||
      oldDelegate.intervention != intervention ||
      oldDelegate.controlColor != controlColor ||
      oldDelegate.interventionColor != interventionColor ||
      oldDelegate.grid != grid;
}
