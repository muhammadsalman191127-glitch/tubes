import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';

class Pengguna {
  const Pengguna({
    required this.id,
    required this.nama,
    required this.username,
    required this.email,
    required this.whatsapp,
    required this.role,
  });

  final String id, nama, username, email, whatsapp, role;

  bool get admin => role == 'admin';
  bool get pelanggan => role == 'pelanggan';

  /// Teks yang ditampilkan di navbar.
  String get tampil => email.isNotEmpty ? email : (nama.isNotEmpty ? nama : username);

  factory Pengguna.fromJson(Map<String, dynamic> j) => Pengguna(
        id: '${j['id'] ?? ''}',
        nama: '${j['nama'] ?? ''}',
        username: '${j['username'] ?? ''}',
        email: '${j['email'] ?? ''}',
        whatsapp: '${j['whatsapp'] ?? ''}',
        role: '${j['role'] ?? 'pelanggan'}',
      );
}

class AuthGalat implements Exception {
  AuthGalat(this.pesan, {this.perluVerifikasi = false});
  final String pesan;
  final bool perluVerifikasi; // login ditolak karena email belum diverifikasi
}

/// Menyimpan siapa yang sedang login. Token juga disimpan di browser/HP (lihat Auth.pulihkan)
/// supaya tidak logout saat halaman di-refresh.
class Sesi {
  static Pengguna? kini;
  static String? token;

  /// Dinaikkan setiap kali login/logout supaya tampilan ikut diperbarui.
  static final berubah = ValueNotifier<int>(0);
  static bool get masuk => token != null && kini != null;
}

class Auth {
  static final _dasar = '$alamatServer/api';

  static Future<Map<String, dynamic>> _kirim(String rute, Map<String, Object> data) async {
    final r = await http.post(
      Uri.parse('$_dasar/$rute'),
      headers: {
        'content-type': 'application/json',
        if (Sesi.token != null) 'authorization': 'Bearer ${Sesi.token}',
      },
      body: jsonEncode(data),
    );
    Map<String, dynamic> isi = {};
    try {
      final d = jsonDecode(r.body);
      if (d is Map<String, dynamic>) isi = d;
    } catch (_) {}
    if (r.statusCode != 200) {
      throw AuthGalat('${isi['pesan'] ?? 'Permintaan gagal (${r.statusCode})'}',
          perluVerifikasi: isi['verifikasi'] == true && r.statusCode == 403);
    }
    return isi;
  }

  static Future<void> daftar({required String akun, required String sandi}) async {
    await _kirim('register', {'akun': akun, 'sandi': sandi});
  }

  static Future<void> masuk(String akun, String sandi) async {
    await _mulaiSesi(await _kirim('login', {'akun': akun, 'sandi': sandi}));
  }

  /// Masuk dengan token dari Firebase (pelanggan yang daftar lewat email).
  static Future<void> masukFirebase(String idToken) async {
    await _mulaiSesi(await _kirim('firebase-login', {'idToken': idToken}));
  }

  static Future<void> _mulaiSesi(Map<String, dynamic> d) async {
    Sesi.token = '${d['token']}';
    Sesi.kini = Pengguna.fromJson(Map<String, dynamic>.from(d['pengguna'] as Map));
    Sesi.berubah.value++;
    await _simpanToken(Sesi.token);
  }

  static const _kunciToken = 'bu_token';

  static Future<void> _simpanToken(String? t) async {
    try {
      final sp = await SharedPreferences.getInstance();
      if (t == null) {
        await sp.remove(_kunciToken);
      } else {
        await sp.setString(_kunciToken, t);
      }
    } catch (_) {}
  }

  /// Dipanggil sekali saat aplikasi dibuka: kalau token tersimpan masih berlaku,
  /// pengguna langsung masuk lagi. Kalau server mati, token dibiarkan (tidak dihapus).
  static Future<void> pulihkan() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final t = sp.getString(_kunciToken);
      if (t == null || t.isEmpty) return;
      final r = await http
          .get(Uri.parse('$_dasar/akun'), headers: {'authorization': 'Bearer $t'})
          .timeout(const Duration(seconds: 6));
      if (r.statusCode == 200) {
        final d = jsonDecode(r.body);
        Sesi.token = t;
        Sesi.kini = Pengguna.fromJson(Map<String, dynamic>.from(d['pengguna'] as Map));
        Sesi.berubah.value++;
      } else if (r.statusCode == 401) {
        await sp.remove(_kunciToken); // token kedaluwarsa
      }
    } catch (_) {}
  }

  static Future<void> verifikasi(String email, String kode) async {
    await _kirim('verifikasi', {'email': email, 'kode': kode});
  }

  /// tujuan: 'daftar' (verifikasi akun) atau 'sandi' (lupa kata sandi).
  static Future<void> kirimKode(String email, String tujuan) async {
    await _kirim('kirim-kode', {'email': email, 'tujuan': tujuan});
  }

  static Future<void> aturSandi(String email, String kode, String baru) async {
    await _kirim('atur-sandi', {'email': email, 'kode': kode, 'baru': baru});
  }

  static Future<void> gantiSandi(String lama, String baru) async {
    await _kirim('ganti-sandi', {'lama': lama, 'baru': baru});
  }

  /// Khusus admin. Mengembalikan sandi sementara untuk pelanggan itu.
  static Future<String> aturUlangSandi(String akun) async {
    final d = await _kirim('atur-ulang-sandi', {'akun': akun});
    return '${d['sandi']}';
  }

  /// Mengubah nama dan WhatsApp akun yang sedang login, lalu memperbarui Sesi.kini.
  static Future<void> ubahProfil(String nama, String wa) async {
    final d = await _kirim('profil', {'nama': nama, 'wa': wa});
    Sesi.kini = Pengguna.fromJson(Map<String, dynamic>.from(d['pengguna'] as Map));
    Sesi.berubah.value++;
  }
  static Future<void> keluar() async {
    final token = Sesi.token;
    Sesi.token = null;
    Sesi.kini = null;
    Sesi.berubah.value++;
    await _simpanToken(null);
    if (token == null) return;
    try {
      await http.post(Uri.parse('$_dasar/logout'), headers: {'authorization': 'Bearer $token'});
    } catch (_) {}
  }
}

// ---------------------------------------------------------------------------
// Firebase Authentication (daftar, verifikasi tautan, login, lupa sandi)
// ---------------------------------------------------------------------------
/// Web API Key dari Firebase Console > Project settings > General > Web API Key.
/// Kunci ini bukan rahasia (memang terlihat di aplikasi web). Kosongkan kalau tidak
/// memakai Firebase: pendaftaran kembali memakai akun bebas tanpa verifikasi.
const firebaseApiKey = 'AIzaSyAfNIyFasbOQzMEfFy6Smid8J67CgmTgOQ';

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
        return 'API key Firebase tidak valid. Periksa firebaseApiKey di auth.dart.';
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
