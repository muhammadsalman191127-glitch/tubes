import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:mysql_client_plus/mysql_client_plus.dart';
import 'env.dart';

final _acak = Random.secure();

String _acakBase64(int panjang) =>
    base64Url.encode(List<int>.generate(panjang, (_) => _acak.nextInt(256)));

// SHA-256 berulang dengan garam (salt) acak, supaya password tidak
// tersimpan sebagai teks biasa di database.
String _hash(String garam, String sandi) {
  List<int> h = utf8.encode('$garam:$sandi');
  for (var i = 0; i < 10000; i++) {
    h = sha256.convert(h).bytes;
  }
  return base64Url.encode(h);
}

String hashSandi(String sandi) {
  final garam = _acakBase64(16);
  return '$garam:${_hash(garam, sandi)}';
}

bool cekSandi(String sandi, String tersimpan) {
  final i = tersimpan.indexOf(':');
  if (i < 0) return false;
  final garam = tersimpan.substring(0, i);
  return _hash(garam, sandi) == tersimpan.substring(i + 1);
}

String tokenBaru() => _acakBase64(32);

/// Kode verifikasi 6 angka.
String kodeAngka() => (100000 + _acak.nextInt(900000)).toString();

/// Sandi sementara 8 karakter (tanpa huruf/angka yang mirip seperti 0/O, 1/l/I)
/// untuk atur ulang sandi pelanggan yang lupa.
String sandiSementara() {
  const huruf = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  return List.generate(8, (_) => huruf[_acak.nextInt(huruf.length)]).join();
}

/// Membuat tabel users & sesi, lalu membuat akun admin kalau belum ada.
Future<void> siapkanAkun(MySQLConnectionPool db) async {
  await db.execute('''CREATE TABLE IF NOT EXISTS users (
    id INT AUTO_INCREMENT PRIMARY KEY,
    nama VARCHAR(200) NOT NULL,
    username VARCHAR(50) NULL UNIQUE,
    email VARCHAR(190) NULL UNIQUE,
    whatsapp VARCHAR(30),
    password VARCHAR(255) NOT NULL,
    role VARCHAR(20) NOT NULL DEFAULT 'pelanggan',
    dibuat TIMESTAMP DEFAULT CURRENT_TIMESTAMP)''');
  // Untuk tabel users lama (dibuat sebelum ada login email): tambah kolom email
  // dan izinkan username kosong. Kalau sudah ada, error-nya diabaikan.
  for (final sql in [
    'ALTER TABLE users ADD COLUMN email VARCHAR(190) NULL UNIQUE AFTER username',
    'ALTER TABLE users MODIFY username VARCHAR(50) NULL',
    // pesanan milik siapa (untuk halaman Data Pesanan pelanggan)
    'ALTER TABLE pesanan ADD COLUMN user_id INT NULL',
  ]) {
    try {
      await db.execute(sql);
    } catch (_) {}
  }
  await db.execute('''CREATE TABLE IF NOT EXISTS sesi (
    token VARCHAR(100) PRIMARY KEY,
    user_id INT NOT NULL,
    dibuat TIMESTAMP DEFAULT CURRENT_TIMESTAMP)''');

  final admin = await db.execute("SELECT COUNT(*) FROM users WHERE role = 'admin'");
  if (admin.rows.first.colAt(0) == '0') {
    final sandi = ambilEnv('ADMIN_PASSWORD') ?? 'admin123';
    await db.execute(
        "INSERT INTO users (nama, username, whatsapp, password, role) "
        "VALUES ('Administrator', 'admin', '', :p, 'admin')",
        {'p': hashSandi(sandi)});
    print('Akun admin dibuat (username: admin).');
  }

  // Ganti password admin: isi ADMIN_PASSWORD_BARU di file .env, jalankan server
  // sekali, lalu HAPUS barisnya dari .env. Semua sesi login admin ikut dicabut.
  final baru = ambilEnv('ADMIN_PASSWORD_BARU');
  if (baru != null && baru.isNotEmpty) {
    if (baru.length < 8) {
      print('PERINGATAN: ADMIN_PASSWORD_BARU minimal 8 karakter, tidak dipakai.');
    } else {
      await db.execute("UPDATE users SET password = :p WHERE role = 'admin'",
          {'p': hashSandi(baru)});
      await db.execute(
          "DELETE FROM sesi WHERE user_id IN (SELECT id FROM users WHERE role = 'admin')");
      print('Password admin diperbarui. Hapus baris ADMIN_PASSWORD_BARU dari .env.');
    }
  }

  // Peringatan kalau admin masih memakai password bawaan.
  final semuaAdmin = await db.execute("SELECT password FROM users WHERE role = 'admin'");
  for (final a in semuaAdmin.rows) {
    if (cekSandi('admin123', a.colAt(0) ?? '')) {
      print('PERINGATAN: password admin masih "admin123". Segera ganti '
          '(lihat ADMIN_PASSWORD_BARU di .env).');
      break;
    }
  }
}
