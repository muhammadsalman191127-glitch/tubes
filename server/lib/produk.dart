import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:mysql_client_plus/mysql_client_plus.dart';
import 'package:shelf/shelf.dart';

/// Foto yang diunggah admin disimpan di folder server/uploads.
const _folder = 'uploads';
const _maksFoto = 5 * 1024 * 1024; // 5 MB

Future<void> siapkanFoto(MySQLConnectionPool db) async {
  await db.execute('''CREATE TABLE IF NOT EXISTS produk_foto (
    id INT AUTO_INCREMENT PRIMARY KEY,
    produk_id INT NOT NULL,
    gambar VARCHAR(255) NOT NULL)''');
  // Penanda produk unggulan: kosong = bukan unggulan, terisi = waktu di-pin
  // (dipakai juga untuk mengurutkan: yang paling dulu di-pin tampil paling kiri).
  try {
    await db.execute('ALTER TABLE produk ADD COLUMN unggulan_pada DATETIME NULL');
  } catch (_) {}
  await Directory(_folder).create(recursive: true);
}

/// Menyimpan foto base64 ke folder uploads. Mengembalikan null kalau bukan
/// JPG/PNG/WEBP atau ukurannya terlalu besar.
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
  await File('$_folder/$nama.$jenis').writeAsBytes(b);
  return '$_folder/$nama.$jenis';
}

Future<void> _hapusFile(String? path) async {
  if (path == null || !path.startsWith('$_folder/')) return; // foto assets tidak disentuh
  final f = File(path);
  if (await f.exists()) await f.delete();
}

/// Rute foto dan produk. Mengembalikan null kalau bukan rute di sini.
Future<Response?> ruteProduk(Request req, MySQLConnectionPool db, Map<String, String> header,
    Future<Map<String, String?>?> Function() pengguna) async {
  Response json(Object data, [int kode = 200]) =>
      Response(kode, body: jsonEncode(data), headers: header);
  final path = req.url.path;

  // Menampilkan file foto (boleh dilihat siapa saja).
  if (req.method == 'GET' && path.startsWith('$_folder/')) {
    final nama = path.substring(_folder.length + 1);
    final cocok = RegExp(r'^[0-9a-f]{32}\.(jpg|png|webp)$').firstMatch(nama);
    final f = File('$_folder/$nama');
    if (cocok == null || !await f.exists()) return Response.notFound('');
    final jenis = cocok.group(1) == 'jpg' ? 'jpeg' : cocok.group(1);
    return Response.ok(await f.readAsBytes(),
        headers: {'content-type': 'image/$jenis', 'access-control-allow-origin': '*'});
  }

  if (path != 'api/produk' && path != 'api/produk/foto' && path != 'api/produk/unggulan') return null;
  final id = req.url.queryParameters['id'];

  if (req.method == 'GET' && path == 'api/produk/foto') {
    final r = await db.execute('SELECT id, gambar FROM produk_foto WHERE produk_id = :p ORDER BY id',
        {'p': req.url.queryParameters['produk']});
    return json(r.rows.map((b) => b.assoc()).toList());
  }

  // Semua perubahan di bawah ini khusus admin.
  final p = await pengguna();
  if (p == null) return json({'pesan': 'Silakan login dulu'}, 401);
  if (p['role'] != 'admin') return json({'pesan': 'Hanya admin yang boleh mengakses'}, 403);

  if (req.method == 'DELETE' && path == 'api/produk/foto') {
    final r = await db.execute('SELECT gambar FROM produk_foto WHERE id = :id', {'id': id});
    if (r.rows.isNotEmpty) await _hapusFile(r.rows.first.colAt(0));
    await db.execute('DELETE FROM produk_foto WHERE id = :id', {'id': id});
    return json({'pesan': 'ok'});
  }
  if (req.method == 'DELETE') {
    final foto = await db.execute(
        'SELECT gambar FROM produk WHERE id = :id '
        'UNION ALL SELECT gambar FROM produk_foto WHERE produk_id = :id',
        {'id': id});
    for (final b in foto.rows) {
      await _hapusFile(b.colAt(0));
    }
    await db.execute('DELETE FROM produk_foto WHERE produk_id = :id', {'id': id});
    await db.execute('DELETE FROM produk WHERE id = :id', {'id': id});
    return json({'pesan': 'ok'});
  }

  Map<String, dynamic> d;
  try {
    d = jsonDecode(await req.readAsString()) as Map<String, dynamic>;
  } catch (_) {
    return json({'pesan': 'Data tidak valid'}, 400);
  }
  const salahFoto = 'Foto harus JPG, PNG, atau WEBP dan maksimal 5 MB';

  // Admin mem-pin atau melepas pin produk unggulan.
  if (req.method == 'PUT' && path == 'api/produk/unggulan') {
    final ada = await db.execute('SELECT id FROM produk WHERE id = :id', {'id': d['id']});
    if (ada.rows.isEmpty) return json({'pesan': 'Produk tidak ditemukan'}, 404);
    await db.execute(
        d['unggulan'] == true
            ? 'UPDATE produk SET unggulan_pada = NOW() WHERE id = :id'
            : 'UPDATE produk SET unggulan_pada = NULL WHERE id = :id',
        {'id': d['id']});
    return json({'pesan': 'ok'});
  }

  if (req.method == 'POST' && path == 'api/produk/foto') {
    final gambar = await _simpanFoto(d['foto']);
    if (gambar == null) return json({'pesan': salahFoto}, 400);
    await db.execute('INSERT INTO produk_foto (produk_id, gambar) VALUES (:p, :g)',
        {'p': d['produk_id'], 'g': gambar});
    return json({'pesan': 'ok'});
  }

  if (path == 'api/produk' && (req.method == 'POST' || req.method == 'PUT')) {
    String teks(String k) => '${d[k] ?? ''}'.trim();
    final nama = teks('nama'), kategori = teks('kategori'), satuan = teks('satuan');
    final harga = double.tryParse(teks('harga'));
    if (nama.isEmpty || kategori.isEmpty || satuan.isEmpty) {
      return json({'pesan': 'Nama, kategori, dan satuan wajib diisi'}, 400);
    }
    if (nama.length > 200 || kategori.length > 100 || satuan.length > 30) {
      return json({'pesan': 'Isian terlalu panjang'}, 400);
    }
    if (harga == null || !harga.isFinite || harga < 0) {
      return json({'pesan': 'Harga harus berupa angka'}, 400);
    }
    String? gambar;
    if (d['foto'] != null) {
      gambar = await _simpanFoto(d['foto']);
      if (gambar == null) return json({'pesan': salahFoto}, 400);
    }
    final isi = <String, dynamic>{'k': kategori, 'n': nama, 's': teks('spesifikasi'), 'h': harga, 'u': satuan};
    if (req.method == 'POST') {
      await db.execute(
          'INSERT INTO produk (kategori, nama_produk, spesifikasi, harga_satuan, satuan, gambar) '
          'VALUES (:k, :n, :s, :h, :u, :g)',
          {...isi, 'g': gambar ?? 'assets/images/logo_BU.jpeg'});
    } else {
      final lama = await db.execute('SELECT gambar FROM produk WHERE id = :id', {'id': d['id']});
      if (lama.rows.isEmpty) return json({'pesan': 'Produk tidak ditemukan'}, 404);
      await db.execute(
          'UPDATE produk SET kategori = :k, nama_produk = :n, spesifikasi = :s, '
          'harga_satuan = :h, satuan = :u, gambar = :g WHERE id = :id',
          {...isi, 'g': gambar ?? lama.rows.first.colAt(0), 'id': d['id']});
      if (gambar != null) await _hapusFile(lama.rows.first.colAt(0));
    }
    return json({'pesan': 'ok'});
  }

  return json({'pesan': 'Tidak ditemukan'}, 404);
}
