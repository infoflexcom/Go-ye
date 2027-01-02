import 'package:flutter_test/flutter_test.dart';
import 'package:goye/app_strings.dart';

void main() {
  test('brand strings match the Master Spec wording', () {
    expect(GoYeStrings.appName, 'Go-Ye');
    expect(GoYeStrings.builtBy, 'Built by Infoflex');
    expect(GoYeStrings.organisation, 'RCCG Evangelism Directorate');
  });
}
