import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_sipe_sipe/core/app/version/build_info.dart';

void main() {
  test('displayVersion omits build suffix from semantic version', () {
    expect(BuildInfo.displayVersion, isNot(contains('+')));
  });
}