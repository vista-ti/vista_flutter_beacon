import 'package:flutter_test/flutter_test.dart';
import 'package:vista_flutter_beacon/vista_flutter_beacon.dart';

void main() {
  test('the package exposes the existing beacon singleton', () {
    expect(flutterBeacon, same(DchsFlutterBeacon()));
  });
}
