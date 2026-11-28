import '../data.dart';
import 'exam_units.dart';

typedef ExamPoint = ({DateTime date, double value});
typedef ExamSeries = ({Item item, List<ExamPoint> points});

List<ExamSeries> buildExamTimeline(
  Iterable<Checkup> checkups, {
  required DateTime today,
}) {
  final byItem = <String, List<ExamPoint>>{};
  final latestDate = DateTime.utc(today.year, today.month, today.day);
  for (final checkup in checkups) {
    final parsed = DateTime.tryParse(checkup.date);
    if (parsed == null) continue;
    final date = DateTime.utc(parsed.year, parsed.month, parsed.day);
    if (date.isAfter(latestDate)) continue;
    for (final record in checkup.r) {
      final value = normalizeExamValue(
        record.n,
        record.v,
        byName[record.n]?.unit,
      );
      if (value == null) continue;
      (byItem[record.n] ??= []).add((date: date, value: value));
    }
  }
  return [
    for (final item in items)
      if (byItem[item.name] case final points?)
        (item: item, points: points..sort((a, b) => a.date.compareTo(b.date))),
  ];
}
