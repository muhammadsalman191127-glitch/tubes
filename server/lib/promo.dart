import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:mysql_client_plus/mysql_client_plus.dart';
import 'package:shelf/shelf.dart';

/// Popup promo di beranda. Hanya ada satu popup (baris id = 1) yang diatur admin.
const _maksFoto = 5 * 1024 * 1024; // 5 MB

Future<void> siapkanPromo(MySQLConnectionPool db) async {
  await db.execute('''CREATE TABLE IF NOT EXISTS promo (
    id INT PRIMARY KEY,
    aktif TINYINT NOT NULL DEFAULT 0,
    label VARCHAR(60), judul VARCHAR(120), teks VARCHAR(500),
    gambar VARCHAR(255) NULL, label_tombol VARCHAR(40),
    tujuan VARCHAR(20) NOT NULL DEFAULT 'katalog', berlaku VARCHAR(80))''');
  // Isi contoh, belum aktif sampai admin menyalakannya.
  await db.execute(
      "INSERT IGNORE INTO promo (id, aktif, label, judul, teks, label_tombol, tujuan, berlaku) "
      "VALUES (1, 0, 'PROMO SPESIAL', 'Diskon Cetak Spanduk', "
      "'Pesan sekarang dan dapatkan harga spesial untuk spanduk dan banner.', "
      "'Lihat Katalog', 'katalog', '')");
  // Kolom tambahan: teks diskon (mis. "20%") dan waktu berakhir (epoch milidetik, UTC).
  for (final sql in [
    'ALTER TABLE promo ADD COLUMN diskon VARCHAR(30) NULL',
    'ALTER TABLE promo ADD COLUMN berakhir BIGINT NULL',
  ]) {
    try {
      await db.execute(sql);
    } catch (_) {}
  }
}

Future<String?> _simpanFoto(Object? base64Foto) async {
  List<int> b;
  try {
    b = base64Decode('$base64Foto');
  } catch (_) {
    return null;
  }
  if (b.length < 12 || b.length > _maksFoto) return null;
  String? jenis;
  if (b[0] == 0xFF && b[1] == 0xD8) jenis = 'jpg';
  if (b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) jenis = 'png';
  if (String.fromCharCodes(b.sublist(8, 12)) == 'WEBP') jenis = 'webp';
  if (jenis == null) return null;
  final acak = Random.secure();
  final nama = List.generate(16, (_) => acak.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  await File('uploads/$nama.$jenis').writeAsBytes(b);
  return 'uploads/$nama.$jenis';
}

Future<void> _hapusFile(String? path) async {
  if (path == null || !RegExp(r'^uploads/[0-9a-f]{32}\.(jpg|png|webp)$').hasMatch(path)) return;
  final f = File(path);
  if (await f.exists()) await f.delete();
}

/// Rute popup promo. Null kalau bukan rute ini.
Future<Response?> rutePromo(Request req, MySQLConnectionPool db, Map<String, String> header,
    Future<Map<String, String?>?> Function() pengguna) async {
  if (req.url.path != 'api/promo') return null;
  Response json(Object data, [int kode = 200]) =>
      Response(kode, body: jsonEncode(data), headers: header);

  // Boleh dilihat siapa saja (untuk ditampilkan di beranda).
  if (req.method == 'GET') {
    final r = await db.execute(
        'SELECT aktif, label, judul, teks, gambar, label_tombol, tujuan, berlaku, diskon, berakhir FROM promo WHERE id = 1');
    return json(r.rows.isEmpty ? {'aktif': '0'} : r.rows.first.assoc());
  }
  if (req.method != 'PUT') return null;

  final p = await pengguna();
  if (p == null) return json({'pesan': 'Silakan login dulu'}, 401);
  if (p['role'] != 'admin') return json({'pesan': 'Hanya admin yang boleh mengakses'}, 403);

  Map<String, dynamic> d;
  try {
    d = jsonDecode(await req.readAsString()) as Map<String, dynamic>;
  } catch (_) {
    return json({'pesan': 'Data tidak valid'}, 400);
  }
  String teks(String k) => '${d[k] ?? ''}'.trim();
  final aktif = d['aktif'] == true;
  final label = teks('label'), judul = teks('judul'), isi = teks('teks');
  final berlaku = teks('berlaku'), tombol = teks('label_tombol'), tujuan = teks('tujuan');
  final diskon = teks('diskon');
  int? berakhir;
  if (d['berakhir'] != null) {
    berakhir = int.tryParse('${d['berakhir']}');
    if (berakhir == null || berakhir <= 0) return json({'pesan': 'Tanggal berakhir tidak valid'}, 400);
  }
  if (aktif && judul.isEmpty) return json({'pesan': 'Judul wajib diisi kalau popup ditampilkan'}, 400);
  if (label.length > 60 || judul.length > 120 || isi.length > 500 || berlaku.length > 80 || tombol.length > 40 || diskon.length > 30) {
    return json({'pesan': 'Isian terlalu panjang'}, 400);
  }
  if (!['katalog', 'kalkulator', 'wa'].contains(tujuan)) {
    return json({'pesan': 'Tujuan tombol tidak valid'}, 400);
  }

  final lama = await db.execute('SELECT gambar FROM promo WHERE id = 1');
  final gambarLama = lama.rows.isEmpty ? null : lama.rows.first.colAt(0);
  var gambar = gambarLama;
  if (d['foto'] != null) {
    gambar = await _simpanFoto(d['foto']);
    if (gambar == null) return json({'pesan': 'Foto harus JPG, PNG, atau WEBP dan maksimal 5 MB'}, 400);
  } else if (d['hapus_foto'] == true) {
    gambar = null;
  }
  await db.execute(
      'UPDATE promo SET aktif = :a, label = :l, judul = :j, teks = :t, gambar = :g, '
      'label_tombol = :b, tujuan = :u, berlaku = :v, diskon = :d, berakhir = :e WHERE id = 1',
      {
        'a': aktif ? 1 : 0,
        'l': label,
        'j': judul,
        't': isi,
        'g': gambar,
        'b': tombol.isEmpty ? 'Lihat Katalog' : tombol,
        'u': tujuan,
        'v': berlaku,
        'd': diskon,
        'e': berakhir,
      });
  if (gambar != gambarLama) await _hapusFile(gambarLama);
  return json({'pesan': 'ok'});
}
