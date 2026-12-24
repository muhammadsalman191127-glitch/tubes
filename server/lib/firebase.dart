import 'dart:convert';
import 'dart:io';
import 'env.dart';

/// Pengaturan Firebase dari .env:
///   FIREBASE_API_KEY=...      (Firebase Console > Project settings > Web API Key)
///   FIREBASE_PROJECT_ID=...   (Firebase Console > Project settings > Project ID)
String? get firebaseApiKey => _isi(ambilEnv('FIREBASE_API_KEY'));
String? get firebaseProjectId => _isi(ambilEnv('FIREBASE_PROJECT_ID'));
bool get firebaseSiap => firebaseApiKey != null && firebaseProjectId != null;

String? _isi(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();

/// Memeriksa token login dari Firebase lewat Google, lalu memastikan token itu
/// milik proyek Firebase kita. Mengembalikan data akun (email, emailVerified,
/// displayName) atau null kalau token tidak sah.
Future<Map<String, dynamic>?> periksaTokenFirebase(String idToken) async {
  final kunci = firebaseApiKey, proyek = firebaseProjectId;
  if (kunci == null || proyek == null) return null;

  // Token harus ditujukan untuk proyek ini (aud dan iss). Tanda tangannya
  // diperiksa Google pada langkah berikutnya.
  try {
    final bagian = idToken.split('.');
    if (bagian.length != 3) return null;
    final isi = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(bagian[1])))) as Map;
    if (isi['aud'] != proyek || isi['iss'] != 'https://securetoken.google.com/$proyek') return null;
    final exp = isi['exp'];
    if (exp is! num || DateTime.now().millisecondsSinceEpoch ~/ 1000 >= exp) return null;
  } catch (_) {
    return null;
  }

  final klien = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final alamat = Uri.parse(
        'https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=${Uri.encodeQueryComponent(kunci)}');
    final req = await klien.postUrl(alamat);
    req.headers.contentType = ContentType.json;
    req.write(jsonEncode({'idToken': idToken}));
    final res = await req.close().timeout(const Duration(seconds: 10));
    final teks = await res.transform(utf8.decoder).join();
    if (res.statusCode != 200) return null;
    final d = jsonDecode(teks);
    final daftar = d is Map ? d['users'] : null;
    if (daftar is List && daftar.isNotEmpty && daftar.first is Map) {
      return Map<String, dynamic>.from(daftar.first as Map);
    }
    return null;
  } catch (_) {
    return null;
  } finally {
    klien.close();
  }
}
