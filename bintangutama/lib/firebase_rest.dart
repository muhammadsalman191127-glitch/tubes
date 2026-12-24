import 'dart:convert';
import 'package:http/http.dart' as http;

/// Web API Key dari Firebase Console > Project settings > General > Web API Key.
/// Kunci ini bukan rahasia (memang terlihat di aplikasi web). Kosongkan kalau tidak
/// memakai Firebase: pendaftaran kembali memakai akun bebas tanpa verifikasi.
const firebaseApiKey = '';

bool get firebaseAktif => firebaseApiKey.isNotEmpty;

class FirebaseGalat implements Exception {
  FirebaseGalat(this.kode);
  final String kode;

  bool get salahLogin => const {
        'INVALID_LOGIN_CREDENTIALS',
        'INVALID_PASSWORD',
        'EMAIL_NOT_FOUND',
        'INVALID_EMAIL',
      }.contains(kode);

  String get pesan {
    switch (kode) {
      case 'EMAIL_EXISTS':
        return 'Email sudah terdaftar. Silakan masuk.';
      case 'INVALID_EMAIL':
        return 'Format email tidak valid.';
      case 'WEAK_PASSWORD':
        return 'Kata sandi terlalu lemah (minimal 6 karakter).';
      case 'INVALID_LOGIN_CREDENTIALS':
      case 'INVALID_PASSWORD':
      case 'EMAIL_NOT_FOUND':
        return 'Email atau kata sandi salah.';
      case 'TOO_MANY_ATTEMPTS_TRY_LATER':
        return 'Terlalu banyak percobaan. Coba lagi beberapa menit lagi.';
      case 'USER_DISABLED':
        return 'Akun ini dinonaktifkan.';
      case 'OPERATION_NOT_ALLOWED':
        return 'Metode Email/Password belum diaktifkan di Firebase Console.';
      case 'API_KEY_INVALID':
      case 'INVALID_API_KEY':
        return 'API key Firebase tidak valid. Periksa firebase_rest.dart.';
      default:
        return 'Permintaan ke Firebase gagal ($kode).';
    }
  }
}

/// Memanggil Firebase Authentication lewat REST (tanpa paket tambahan).
class FirebaseAuth {
  static const _dasar = 'https://identitytoolkit.googleapis.com/v1/accounts';

  static Future<Map<String, dynamic>> _panggil(String metode, Map<String, Object> data) async {
    final r = await http.post(
      Uri.parse('$_dasar:$metode?key=$firebaseApiKey'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode(data),
    );
    Map<String, dynamic> isi = {};
    try {
      final d = jsonDecode(r.body);
      if (d is Map<String, dynamic>) isi = d;
    } catch (_) {}
    if (r.statusCode != 200) {
      final pesan = '${(isi['error'] as Map?)?['message'] ?? 'GAGAL_${r.statusCode}'}';
      throw FirebaseGalat(pesan.startsWith('API key')
          ? 'API_KEY_INVALID'
          : pesan.split(' ').first.split(':').first.trim());
    }
    return isi;
  }

  /// Membuat akun, menyimpan nama, dan mengirim tautan verifikasi ke email.
  static Future<void> daftar(String nama, String email, String sandi) async {
    final d = await _panggil('signUp', {'email': email, 'password': sandi, 'returnSecureToken': true});
    final token = '${d['idToken']}';
    try {
      await _panggil('update', {'idToken': token, 'displayName': nama, 'returnSecureToken': false});
    } catch (_) {} // nama gagal disimpan tidak membatalkan pendaftaran
    await kirimVerifikasi(token);
  }

  /// Mengembalikan idToken kalau email dan kata sandi benar.
  static Future<String> masuk(String email, String sandi) async {
    final d = await _panggil(
        'signInWithPassword', {'email': email, 'password': sandi, 'returnSecureToken': true});
    return '${d['idToken']}';
  }

  static Future<void> kirimVerifikasi(String idToken) async {
    await _panggil('sendOobCode', {'requestType': 'VERIFY_EMAIL', 'idToken': idToken});
  }

  static Future<void> kirimResetSandi(String email) async {
    await _panggil('sendOobCode', {'requestType': 'PASSWORD_RESET', 'email': email});
  }
}
