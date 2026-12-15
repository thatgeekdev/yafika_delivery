/// Money is always whole centavos (`*_minor`) with a currency. Formatting
/// happens only here, at presentation time, with integer arithmetic.
String formatMoney(int minor, {String currency = 'MZN'}) {
  final negative = minor < 0;
  final abs = minor.abs();
  final whole = abs ~/ 100;
  final cents = abs % 100;

  final digits = whole.toString();
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(' ');
    grouped.write(digits[i]);
  }

  final symbol = currency == 'MZN' ? 'MT' : currency;

  return '${negative ? '-' : ''}$grouped,${cents.toString().padLeft(2, '0')} $symbol';
}
