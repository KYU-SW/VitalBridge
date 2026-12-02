import 'package:flutter_test/flutter_test.dart';
import 'package:health_check_app/services/goal_rules.dart';

void main() {
  test('existing lifestyle goal uses the sixth of nine sorted step counts', () {
    expect(
      GoalRules.recommendSteps([900, 100, 700, 300, 500, 200, 400, 800, 600]),
      600,
    );
    expect(GoalRules.recommendSteps([100, null]), isNull);
  });
}
