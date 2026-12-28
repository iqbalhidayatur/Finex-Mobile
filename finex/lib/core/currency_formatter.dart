/// Format angka rupiah: 2000000 -> "Rp 2.000.000".
String formatRupiah(int amount) {
  final raw = amount.abs().toString();
  final buffer = StringBuffer();
  for (int i = 0; i < raw.length; i++) {
    if (i > 0 && (raw.length - i) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(raw[i]);
  }
  return amount < 0 ? '-Rp $buffer' : 'Rp $buffer';
}
