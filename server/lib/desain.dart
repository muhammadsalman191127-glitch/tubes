import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:mysql_client_plus/mysql_client_plus.dart';
import 'package:shelf/shelf.dart';

/// File desain dari pelanggan disimpan di folder server/desain.
/// Nama file acak (tidak bisa ditebak) dan alamatnya hanya dikirim ke admin.
const _folder = 'desain';
const _maks = 5 * 1024 * 1024; // JPG, PNG, PDF: 5 MB
const _maksCorel = 25 * 1024 * 1024; // CDR, CDT, CMX: 25 MB (file Corel biasanya besar)
const _corel = {'cdr', 'cdt', 'cmx'};
final _polaNama = RegExp(r'^desain/[0-9a-f]{32}\.(jpg|png|pdf|cdr|cdt|cmx)$');

Future<void> siapkanDesain(MySQLConnectionPool db) async {
  // Kolom baru di tabel pesanan. Kalau sudah ada, error-nya diabaikan.
  try {
    await db.execute('ALTER TABLE pesanan ADD COLUMN desain VARCHAR(255) NULL');
  } catch (_) {}
  await Directory(_folder).create(recursive: true);
}

bool _awal(List<int> b, List<int> ciri, [int dari = 0]) {
  if (b.length < dari + ciri.length) return false;
  for (var i = 0; i < ciri.length; i++) {
    if (b[dari + i] != ciri[i]) return false;
  }
  return true;
}

/// Menyimpan desain (base64) ke folder desain.
/// JPG/PNG/PDF dikenali dari isinya (maks. 5 MB). File CorelDRAW (CDR, CDT, CMX)
/// dikenali dari ekstensi nama file ditambah kepala file (RIFF atau ZIP, maks. 25 MB).
/// Mengembalikan null kalau tidak memenuhi syarat.
Future<String?> simpanDesain(Object? base64Berkas, Object? namaAsli) async {
  List<int> b;
  try {
    b = base64Decode('$base64Berkas');
  } catch (_) {
    return null;
  }
  if (b.length < 12 || b.length > _maksCorel) return null;
  String? jenis;
  if (_awal(b, [0xFF, 0xD8])) jenis = 'jpg';
  if (_awal(b, [0x89, 0x50, 0x4E, 0x47])) jenis = 'png';
  if (_awal(b, [0x25, 0x50, 0x44, 0x46])) jenis = 'pdf';
  if (jenis != null && b.length > _maks) return null;
  if (jenis == null) {
    final nama = '${namaAsli ?? ''}'.toLowerCase();
    final ekstensi = nama.contains('.') ? nama.split('.').last : '';
    if (!_corel.contains(ekstensi)) return null;
    // CorelDRAW lama memakai RIFF ("RIFF....CDR", "CDT", "CMX"), versi baru (X7 ke atas) memakai ZIP.
    final riff = _awal(b, [0x52, 0x49, 0x46, 0x46]) &&
        ['CDR', 'CDT', 'CMX'].contains(String.fromCharCodes(b.sublist(8, 11)));
    final zip = _awal(b, [0x50, 0x4B, 0x03, 0x04]);
    if (!riff && !zip) return null;
    jenis = ekstensi;
  }
  final acak = Random.secure();
  final nama = List.generate(16, (_) => acak.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  await File('$_folder/$nama.$jenis').writeAsBytes(b);
  return '$_folder/$nama.$jenis';
}

Future<void> hapusDesain(String? path) async {
  if (path == null || !_polaNama.hasMatch(path)) return;
  final f = File(path);
  if (await f.exists()) await f.delete();
}

/// Menampilkan file desain. Null kalau bukan alamat desain.
Future<Response?> ruteDesain(Request req) async {
  final path = req.url.path;
  if (req.method != 'GET' || !path.startsWith('$_folder/')) return null;
  final cocok = RegExp(r'^[0-9a-f]{32}\.(jpg|png|pdf|cdr|cdt|cmx)$').firstMatch(path.substring(_folder.length + 1));
  final f = File(path);
  if (cocok == null || !await f.exists()) return Response.notFound('');
  const jenis = {'jpg': 'image/jpeg', 'png': 'image/png', 'pdf': 'application/pdf'};
  final ekstensi = cocok.group(1)!;
  final tampil = jenis.containsKey(ekstensi);
  return Response.ok(await f.readAsBytes(), headers: {
    'content-type': jenis[ekstensi] ?? 'application/octet-stream',
    // Gambar dan PDF dibuka di browser. File Corel selalu diunduh.
    'content-disposition': tampil ? 'inline' : 'attachment; filename="desain.$ekstensi"',
    'x-content-type-options': 'nosniff',
    'access-control-allow-origin': '*',
  });
}
