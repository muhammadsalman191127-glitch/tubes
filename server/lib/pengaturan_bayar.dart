import 'dart:convert';
import 'package:mysql_client_plus/mysql_client_plus.dart';
import 'package:shelf/shelf.dart';

// Pengaturan pembayaran yang bisa diubah admin: rekening bank, dompet digital,
// teks QRIS statis, dan besar DP. Disimpan di MySQL.

const _header = {
  'content-type': 'application/json',
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'GET, POST, PUT, OPTIONS',
  'access-control-allow-headers': 'content-type, authorization',
};

Response _json(Object data, [int kode = 200]) =>
    Response(kode, body: jsonEncode(data), headers: _header);

Future<Map<String, dynamic>> _badan(Request req) async {
  try {
    final d = jsonDecode(await req.readAsString());
    return d is Map<String, dynamic> ? d : <String, dynamic>{};
  } catch (_) {
    return <String, dynamic>{};
  }
}

/// Membuat tabel pengaturan_bayar dan rekening_bayar kalau belum ada.
Future<void> siapkanPengaturanBayar(MySQLConnectionPool db) async {
  await db.execute('''CREATE TABLE IF NOT EXISTS pengaturan_bayar (
    kunci VARCHAR(50) PRIMARY KEY,
    nilai TEXT)''');
  await db.execute('''CREATE TABLE IF NOT EXISTS rekening_bayar (
    id INT AUTO_INCREMENT PRIMARY KEY,
    jenis VARCHAR(10) NOT NULL,
    nama VARCHAR(50) NOT NULL,
    nomor VARCHAR(40) NOT NULL,
    atas_nama VARCHAR(100) NOT NULL,
    dibuat TIMESTAMP DEFAULT CURRENT_TIMESTAMP)''');
  await db.execute(
      "INSERT IGNORE INTO pengaturan_bayar (kunci, nilai) VALUES ('persen_dp', '50'), ('qris_statis', '')");
}

Future<Map<String, String?>?> _pengguna(MySQLConnectionPool db, Request req) async {
  final h = req.headers['authorization'] ?? '';
  if (!h.startsWith('Bearer ')) return null;
  final r = await db.execute(
      'SELECT u.id, u.role FROM sesi s JOIN users u ON u.id = s.user_id '
      'WHERE s.token = :t AND s.dibuat > NOW() - INTERVAL 7 DAY',
      {'t': h.substring(7).trim()});
  return r.rows.isEmpty ? null : Map<String, String?>.from(r.rows.first.assoc());
}

Future<void> _simpan(MySQLConnectionPool db, String kunci, String nilai) => db.execute(
    'INSERT INTO pengaturan_bayar (kunci, nilai) VALUES (:k, :v) '
    'ON DUPLICATE KEY UPDATE nilai = :w',
    {'k': kunci, 'v': nilai, 'w': nilai});

({String? galat, String nama, String nomor, String atas}) _periksa(Map<String, dynamic> d) {
  final nama = '${d['nama'] ?? ''}'.trim();
  final nomor = '${d['nomor'] ?? ''}'.replaceAll(RegExp(r'[\s\-]'), '');
  final atas = '${d['atas_nama'] ?? ''}'.trim();
  String? galat;
  if (nama.isEmpty || nama.length > 50) {
    galat = 'Nama bank/dompet wajib diisi (maksimal 50 karakter)';
  } else if (!RegExp(r'^\+?[0-9]{5,30}$').hasMatch(nomor)) {
    galat = 'Nomor harus berupa angka (5 sampai 30 digit)';
  } else if (atas.isEmpty || atas.length > 100) {
    galat = 'Atas nama wajib diisi (maksimal 100 karakter)';
  }
  return (galat: galat, nama: nama, nomor: nomor, atas: atas);
}

/// Mengembalikan null kalau alamatnya bukan milik pengaturan pembayaran,
/// supaya rute lain di main.dart tetap berjalan seperti biasa.
Future<Response?> tanganiPengaturanBayar(Request req, MySQLConnectionPool db) async {
  const dasar = 'api/pengaturan-bayar';
  final path = req.url.path;
  if (path != dasar && !path.startsWith('$dasar/')) return null;
  if (req.method == 'OPTIONS') return Response.ok('', headers: _header);

  final p = await _pengguna(db, req);
  if (p == null) return _json({'pesan': 'Silakan login dulu'}, 401);
  if (req.method != 'GET' && p['role'] != 'admin') {
    return _json({'pesan': 'Hanya admin yang boleh mengubah pengaturan pembayaran'}, 403);
  }
  final rute = '${req.method} $path';

  if (rute == 'GET $dasar') {
    final set = await db.execute('SELECT kunci, nilai FROM pengaturan_bayar');
    final peta = {for (final r in set.rows) '${r.colAt(0)}': '${r.colAt(1) ?? ''}'};
    final rek = await db.execute(
        'SELECT id, jenis, nama, nomor, atas_nama FROM rekening_bayar ORDER BY id');
    return _json({
      'persen_dp': int.tryParse(peta['persen_dp'] ?? '') ?? 50,
      'qris_statis': peta['qris_statis'] ?? '',
      'rekening': rek.rows.map((r) => r.assoc()).toList(),
    });
  }

  if (rute == 'PUT $dasar') {
    final d = await _badan(req);
    final persen = int.tryParse('${d['persen_dp']}');
    if (persen == null || persen < 1 || persen > 99) {
      return _json({'pesan': 'Besar DP harus angka 1 sampai 99'}, 400);
    }
    final qris = '${d['qris_statis'] ?? ''}'.trim();
    if (qris.isNotEmpty && (!qris.startsWith('000201') || qris.length > 1500)) {
      return _json({'pesan': 'Teks QRIS harus diawali 000201 dan tidak terlalu panjang'}, 400);
    }
    await _simpan(db, 'persen_dp', '$persen');
    await _simpan(db, 'qris_statis', qris);
    return _json({'pesan': 'ok'});
  }

  if (rute == 'POST $dasar/rekening') {
    final d = await _badan(req);
    final jenis = '${d['jenis']}';
    if (jenis != 'bank' && jenis != 'ewallet') return _json({'pesan': 'Jenis tidak valid'}, 400);
    final c = _periksa(d);
    if (c.galat != null) return _json({'pesan': c.galat!}, 400);
    await db.execute(
        'INSERT INTO rekening_bayar (jenis, nama, nomor, atas_nama) VALUES (:j, :n, :o, :a)',
        {'j': jenis, 'n': c.nama, 'o': c.nomor, 'a': c.atas});
    return _json({'pesan': 'ok'});
  }

  if (rute == 'PUT $dasar/rekening') {
    final d = await _badan(req);
    final id = int.tryParse('${d['id']}');
    if (id == null) return _json({'pesan': 'Data tidak valid'}, 400);
    final c = _periksa(d);
    if (c.galat != null) return _json({'pesan': c.galat!}, 400);
    await db.execute(
        'UPDATE rekening_bayar SET nama = :n, nomor = :o, atas_nama = :a WHERE id = :i',
        {'n': c.nama, 'o': c.nomor, 'a': c.atas, 'i': id});
    return _json({'pesan': 'ok'});
  }

  if (rute == 'POST $dasar/rekening/hapus') {
    final d = await _badan(req);
    final id = int.tryParse('${d['id']}');
    if (id == null) return _json({'pesan': 'Data tidak valid'}, 400);
    await db.execute('DELETE FROM rekening_bayar WHERE id = :i', {'i': id});
    return _json({'pesan': 'ok'});
  }

  return _json({'pesan': 'Tidak ditemukan'}, 404);
}
