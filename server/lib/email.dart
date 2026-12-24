import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';
import 'package:mysql_client_plus/mysql_client_plus.dart';
import 'auth.dart';
import 'env.dart';

// Pengaturan email di file .env (hanya untuk mengirim kode ke pelanggan):
//   SMTP_USER=emailtoko@gmail.com
//   SMTP_PASS=kode16hurufAppPassword   (tanpa spasi)
// Opsional: SMTP_HOST (bawaan smtp.gmail.com), SMTP_PORT (bawaan 587), SMTP_NAMA.
// Kalau SMTP_USER/SMTP_PASS kosong, server masuk MODE UJI: kode hanya dicetak di
// terminal server dan TIDAK dikirim lewat email.
bool get _emailSiap => ambilEnv('SMTP_USER') != null && ambilEnv('SMTP_PASS') != null;

Future<void> siapkanVerifikasi(MySQLConnectionPool db) async {
  await db.execute('''CREATE TABLE IF NOT EXISTS kode_email (
    email VARCHAR(190) NOT NULL,
    tujuan VARCHAR(10) NOT NULL,
    kode_hash VARCHAR(255) NOT NULL,
    kadaluarsa DATETIME NOT NULL,
    percobaan INT NOT NULL DEFAULT 0,
    dibuat TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (email, tujuan))''');
  // Akun lama dianggap sudah terverifikasi (DEFAULT 1); akun baru dibuat dengan 0.
  try {
    await db.execute('ALTER TABLE users ADD COLUMN terverifikasi TINYINT NOT NULL DEFAULT 1');
  } catch (_) {}
  if (!_emailSiap) {
    print('PERINGATAN: SMTP_USER/SMTP_PASS belum diisi di .env. MODE UJI: kode verifikasi '
        'hanya dicetak di terminal ini, tidak dikirim lewat email.');
  }
}

Future<bool> _kirimEmail(String tujuan, String judul, String isi) async {
  final u = ambilEnv('SMTP_USER');
  final p = ambilEnv('SMTP_PASS');
  if (u == null || p == null) {
    print('[MODE UJI] Email ke $tujuan | $judul\n$isi');
    return true;
  }
  try {
    final port = int.tryParse(ambilEnv('SMTP_PORT') ?? '') ?? 587;
    final server = SmtpServer(ambilEnv('SMTP_HOST') ?? 'smtp.gmail.com',
        port: port, username: u, password: p.replaceAll(' ', ''), ssl: port == 465);
    final pesan = Message()
      ..from = Address(u, ambilEnv('SMTP_NAMA') ?? 'Bintang Utama')
      ..recipients.add(tujuan)
      ..subject = judul
      ..text = isi;
    await send(pesan, server);
    return true;
  } catch (e) {
    print('Gagal mengirim email: $e');
    return false;
  }
}

/// Membuat kode 6 angka (berlaku 10 menit) lalu mengirimnya ke email.
/// [tujuan] = 'daftar' atau 'sandi'. Mengembalikan null kalau berhasil, atau pesan galat.
Future<String?> kirimKode(MySQLConnectionPool db, String email, String tujuan) async {
  final r = await db.execute(
      'SELECT TIMESTAMPDIFF(SECOND, dibuat, NOW()) FROM kode_email WHERE email = :e AND tujuan = :t',
      {'e': email, 't': tujuan});
  if (r.rows.isNotEmpty) {
    final detik = int.tryParse(r.rows.first.colAt(0) ?? '') ?? 999;
    if (detik < 60) return 'Tunggu ${60 - detik} detik sebelum meminta kode lagi.';
  }
  final kode = kodeAngka();
  await db.execute(
      'REPLACE INTO kode_email (email, tujuan, kode_hash, kadaluarsa, percobaan, dibuat) '
      'VALUES (:e, :t, :h, NOW() + INTERVAL 10 MINUTE, 0, NOW())',
      {'e': email, 't': tujuan, 'h': hashSandi(kode)});
  final judul = tujuan == 'daftar'
      ? 'Kode verifikasi akun Bintang Utama'
      : 'Kode atur ulang kata sandi Bintang Utama';
  final isi = 'Kode Anda: $kode\n\n'
      'Berlaku 10 menit. Jangan berikan kode ini kepada siapa pun, termasuk yang mengaku admin.\n'
      'Kalau Anda tidak meminta kode ini, abaikan saja email ini.\n\n'
      'Percetakan & Bengkel Las Bintang Utama';
  if (!await _kirimEmail(email, judul, isi)) return 'Gagal mengirim email. Coba lagi sebentar lagi.';
  return null;
}

/// Memeriksa kode. Mengembalikan null kalau benar, atau pesan galat.
/// Maksimal 5 kali salah per kode.
Future<String?> periksaKode(MySQLConnectionPool db, String email, String tujuan, String kode) async {
  final r = await db.execute(
      'SELECT kode_hash, percobaan, kadaluarsa > NOW() AS berlaku FROM kode_email '
      'WHERE email = :e AND tujuan = :t',
      {'e': email, 't': tujuan});
  if (r.rows.isEmpty) return 'Kode tidak ditemukan. Minta kode baru.';
  final m = r.rows.first.assoc();
  if (m['berlaku'] != '1') return 'Kode sudah kedaluwarsa. Minta kode baru.';
  if ((int.tryParse(m['percobaan'] ?? '') ?? 0) >= 5) {
    return 'Terlalu banyak salah memasukkan kode. Minta kode baru.';
  }
  if (!cekSandi(kode, m['kode_hash'] ?? '')) {
    await db.execute(
        'UPDATE kode_email SET percobaan = percobaan + 1 WHERE email = :e AND tujuan = :t',
        {'e': email, 't': tujuan});
    return 'Kode salah.';
  }
  return null;
}

Future<void> hapusKode(MySQLConnectionPool db, String email, String tujuan) => db.execute(
    'DELETE FROM kode_email WHERE email = :e AND tujuan = :t', {'e': email, 't': tujuan});
