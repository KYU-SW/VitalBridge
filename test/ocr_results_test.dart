import 'package:flutter_test/flutter_test.dart';
import 'package:health_check_app/screens/upload_screen.dart';

void main() {
  test('OCR 혈압 글자 오인식 처리', () {
    final readings = parseOcrResults('''
수축기 헐압: 118 mmHg
이완기 형압: 76 mmHg
''');

    expect(readings.any((r) => r.n == '수축기혈압' && r.v == 118), isTrue);

    expect(readings.any((r) => r.n == '이완기혈압' && r.v == 76), isTrue);
  });

  test('extracts all seven readings from the synthetic Korean checkup', () {
    final readings = parseOcrResults('''
수축기 혈압: 118 mmHg
이완기 혈압: 76 mmHg
공복 혈당: 95 mg/dL
총콜레스테롤: 178 mg/dL
HDL: 54 mg/dL
LDL: 107 mg/dL
중성지방: 85 mg/dL
''');

    expect(
      {for (final item in readings) item.n: item.v},
      {
        '수축기혈압': 118,
        '이완기혈압': 76,
        '공복혈당': 95,
        '총콜레스테롤': 178,
        'HDL': 54,
        'LDL': 107,
        '중성지방': 85,
      },
    );
  });

  test(
    'distinguishes HbA1c from hemoglobin and handles explicit alternate units',
    () {
      final readings = parseOcrResults('''
당화혈색소 (HbA1c): 48 mmol/mol
혈색소: 13.7 g/dL
공복혈당: 6 mmol/L
중성지방: 1.2 mmol/L
''');
      final values = {for (final item in readings) item.n: item.v};
      expect(values['HbA1c'], closeTo(6.54304, 1e-6));
      expect(values['혈색소'], 13.7);
      expect(values['공복혈당'], 108);
      expect(values['중성지방'], closeTo(106.284, 1e-6));
      expect(parseOcrResults('당화혈색소: 48'), isEmpty);
      expect(parseOcrResults('HbA1c: 6.5 %p'), isEmpty);
    },
  );

  test('does not treat missing units, unknown units, or reference ranges as readings', () {
    expect(parseOcrResults('공복혈당: 6 mmol/dL'), isEmpty);
    expect(parseOcrResults('LDL: 130 mg/L'), isEmpty);
    expect(parseOcrResults('LDL: 130'), isEmpty);
    expect(parseOcrResults('공복혈당: 100-125 mg/dL'), isEmpty);
    expect(parseOcrResults('수축기 혈압: 120~139 mmHg'), isEmpty);
    expect(parseOcrResults('중성지방: 1,200 mg/dL'), isEmpty);
  });
}
