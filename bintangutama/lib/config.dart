import 'package:flutter/foundation.dart' show kIsWeb;

/// Alamat server API. Bisa diganti saat menjalankan atau membuat APK:
///   --dart-define=API=http://192.168.1.10:8080
const _dariPerintah = String.fromEnvironment('API');

final String alamatServer = _dariPerintah.isNotEmpty ? _dariPerintah : _otomatis();

String _otomatis() {
  // 10.0.2.2 = laptop, kalau dilihat dari emulator Android.
  if (!kIsWeb) return 'http://10.0.2.2:8080';
  // Di laptop pakai server lokal. Sudah di-hosting: server yang sama dengan web.
  final h = Uri.base.host;
  return h == 'localhost' || h == '127.0.0.1' ? 'http://localhost:8080' : Uri.base.origin;
}
