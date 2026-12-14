import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/core/format/money.dart';

void main() {
  test('formats centavos with a comma and the MT symbol', () {
    expect(formatMoney(0), '0,00 MT');
    expect(formatMoney(5), '0,05 MT');
    expect(formatMoney(70000), '700,00 MT');
    expect(formatMoney(15782), '157,82 MT');
  });

  test('groups thousands with a non-breaking space', () {
    expect(formatMoney(123456789), '1 234 567,89 MT');
    expect(formatMoney(100000), '1 000,00 MT');
    expect(formatMoney(99900), '999,00 MT');
  });

  test('negative amounts keep the sign', () {
    expect(formatMoney(-150), '-1,50 MT');
  });

  test('other currencies show their code', () {
    expect(formatMoney(1000, currency: 'USD'), '10,00 USD');
  });
}
