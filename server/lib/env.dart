import 'dart:io';

// Membaca pengaturan rahasia dari file ".env" di folder server (tempat "dart run"
// dijalankan). Isinya baris "NAMA=nilai". Variabel lingkungan sistem (saat hosting)
// tetap didahulukan. File .env JANGAN ikut dikirim atau diunggah ke mana pun.
final Map<String, String> _dariFile = _muat();

Map<String, String> _muat() {
  final hasil = <String, String>{};
  try {
    final f = File('.env');
    if (!f.existsSync()) return hasil;
    for (var baris in f.readAsLinesSync()) {
      baris = baris.replaceAll('﻿', '').trim();
      if (baris.isEmpty || baris.startsWith('#')) continue;
      final i = baris.indexOf('=');
      if (i <= 0) continue;
      var nilai = baris.substring(i + 1).trim();
      if (nilai.length >= 2 &&
          ((nilai.startsWith('"') && nilai.endsWith('"')) ||
              (nilai.startsWith("'") && nilai.endsWith("'")))) {
        nilai = nilai.substring(1, nilai.length - 1);
      }
      hasil[baris.substring(0, i).trim()] = nilai;
    }
  } catch (_) {}
  return hasil;
}

String? ambilEnv(String nama) => Platform.environment[nama] ?? _dariFile[nama];
