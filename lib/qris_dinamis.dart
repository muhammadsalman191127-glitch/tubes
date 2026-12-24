/// Mengubah teks QRIS statis toko menjadi QRIS dinamis yang memuat nominal.
/// Format mengikuti standar EMV QR (TLV) dan CRC16-CCITT.
library;

int _crc16(String s) {
  var crc = 0xFFFF;
  for (final b in s.codeUnits) {
    crc ^= (b & 0xFF) << 8;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 0x8000) != 0 ? ((crc << 1) ^ 0x1021) & 0xFFFF : (crc << 1) & 0xFFFF;
    }
  }
  return crc;
}

String _hex4(int n) => n.toRadixString(16).toUpperCase().padLeft(4, '0');

/// Memecah teks menjadi daftar (tag, nilai). Mengembalikan null kalau formatnya rusak.
List<(String, String)>? _urai(String s) {
  final hasil = <(String, String)>[];
  var i = 0;
  while (i < s.length) {
    if (i + 4 > s.length) return null;
    final tag = s.substring(i, i + 2);
    final panjang = int.tryParse(s.substring(i + 2, i + 4));
    if (panjang == null || i + 4 + panjang > s.length) return null;
    hasil.add((tag, s.substring(i + 4, i + 4 + panjang)));
    i += 4 + panjang;
  }
  return hasil;
}

String _tlv(String tag, String nilai) => '$tag${nilai.length.toString().padLeft(2, '0')}$nilai';

/// Mengembalikan teks QRIS dinamis dengan nominal [nominal] rupiah,
/// atau null kalau [qrisStatis] kosong / bukan QRIS yang valid
/// (aplikasi lalu memakai gambar QRIS statis sebagai cadangan).
String? bangunQrisDinamis(String qrisStatis, num nominal) {
  final teks = qrisStatis.trim();
  final jumlah = nominal.round();
  if (teks.isEmpty || jumlah <= 0 || !teks.startsWith('000201')) return null;

  // CRC bawaan harus cocok, supaya teks yang salah salin tidak dipakai.
  if (teks.length < 8 || teks.substring(teks.length - 8, teks.length - 4) != '6304') return null;
  final isi = teks.substring(0, teks.length - 4);
  if (_hex4(_crc16(isi)) != teks.substring(teks.length - 4).toUpperCase()) return null;

  final tags = _urai(teks.substring(0, teks.length - 8));
  if (tags == null || tags.isEmpty) return null;

  final baru = <(String, String)>[];
  var sisip = false;
  for (final t in tags) {
    if (t.$1 == '01') {
      baru.add(('01', '12')); // 11 = statis, 12 = dinamis
    } else if (t.$1 == '54') {
      continue; // buang nominal lama kalau ada
    } else {
      // Tag harus berurutan: nominal (54) ditaruh sesudah mata uang (53).
      if (!sisip && (int.tryParse(t.$1) ?? 0) > 54) {
        baru.add(('54', '$jumlah'));
        sisip = true;
      }
      baru.add(t);
    }
  }
  if (!sisip) baru.add(('54', '$jumlah'));

  final badan = '${baru.map((t) => _tlv(t.$1, t.$2)).join()}6304';
  return '$badan${_hex4(_crc16(badan))}';
}
