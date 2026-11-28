import '../data.dart';

double? normalizeExamValue(String name, double value, String? unit) {
  if (!value.isFinite || value <= 0 || unit == null) return null;
  final normalized = unit.trim().toLowerCase();
  final standard = byName[name]?.unit;
  if (normalized == standard?.toLowerCase()) return value;
  if (name == 'HbA1c' && normalized == 'mmol/mol') {
    return 0.09148 * value + 2.152;
  }
  if (normalized != 'mmol/l') return null;
  final factor = switch (name) {
    '공복혈당' => 18.0,
    '중성지방' => 88.57,
    '총콜레스테롤' || 'LDL' || 'HDL' => 38.67,
    _ => null,
  };
  if (factor == null) return null;
  final result = value * factor;
  return result.isFinite ? result : null;
}
