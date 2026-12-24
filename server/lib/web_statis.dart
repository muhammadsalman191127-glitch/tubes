import 'dart:io';
import 'package:shelf/shelf.dart';

const _jenis = {
  'html': 'text/html; charset=utf-8',
  'js': 'text/javascript',
  'mjs': 'text/javascript',
  'css': 'text/css',
  'json': 'application/json',
  'wasm': 'application/wasm',
  'png': 'image/png',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'webp': 'image/webp',
  'ico': 'image/x-icon',
  'ttf': 'font/ttf',
  'otf': 'font/otf',
};

/// Menyajikan file web dari folder "web". Null kalau bukan permintaan halaman.
Future<Response?> ruteWeb(Request req) async {
  final bagian = req.url.pathSegments.where((s) => s.isNotEmpty).toList();
  if (req.method != 'GET' || (bagian.isNotEmpty && (bagian.first == 'api' || bagian.first == 'uploads'))) {
    return null;
  }
  // Tolak upaya keluar dari folder web.
  if (bagian.any((s) => s == '..' || s.contains('/') || s.contains('\\') || s.contains(':'))) return null;
  final path = bagian.isEmpty ? 'index.html' : bagian.join('/');
  final file = File('web/$path');
  if (!await file.exists()) return null;
  return Response.ok(await file.readAsBytes(),
      headers: {'content-type': _jenis[path.split('.').last.toLowerCase()] ?? 'application/octet-stream'});
}
