/// Formats integer IDR amounts deterministically using standard ASCII spaces
/// and dot thousand separators (e.g. `Rp 22.000`).
class RupiahFormatter {
  const RupiahFormatter._();

  static String format(int amount) {
    final isNegative = amount < 0;
    final digits = amount.abs().toString();
    final formattedDigits = digits.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    return isNegative ? '-Rp $formattedDigits' : 'Rp $formattedDigits';
  }
}
