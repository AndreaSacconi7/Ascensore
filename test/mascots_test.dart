import 'package:ascensore_client/model/seed.dart';
import 'package:ascensore_client/ui/suits.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('everyone at the table has a different mascot, and you have yours', () {
    const players = ['bob', 'andrea', 'carol', 'dave'];
    for (final mine in Seed.values) {
      final mascots = mascotsAt(players, me: 'andrea', mine: mine);
      expect(mascots['andrea'], mine);
      expect(mascots.values.toSet(), hasLength(4));
    }
  });

  test('path data without separators is read like a browser does', () {
    // The eyebrows of a mascot: "-" starts a new number
    final bounds = svgPath('M-34-26L-9-19M34-30L9-22').getBounds();
    expect(bounds.left, -34);
    expect(bounds.top, -30);
    expect(bounds.right, 34);
    expect(bounds.bottom, -19);
  });
}
