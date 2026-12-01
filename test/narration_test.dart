import 'package:flutter_test/flutter_test.dart';
import 'package:kamerakita_mobile/narration.dart';

void main() {
  final allPassed = {
    for (final key in narrationRules.keys) key: true,
    'words': 80,
    'relevant': 64,
    'silence': 30.0,
  };
  test('Narration thresholds are inclusive and use final duration', () {
    expect(narrationChecks(allPassed, 120000).values, everyElement(true));
    for (final edit in [
      {'words': 79},
      {'relevant': 63},
      {'silence': 30.1},
      {'voice': false},
    ]) {
      expect(
        narrationChecks({...allPassed, ...edit}, 120000).values,
        contains(false),
      );
    }
    expect(narrationChecks(allPassed, 121000).values, contains(false));
  });
  test('Unreviewed audio never passes by default', () {
    expect(narrationChecks({}, 120000).values, everyElement(isNull));
    expect(
      narrationChecks({...allPassed, 'words': 0, 'relevant': 0}, 120000).values,
      contains(false),
    );
  });
}
