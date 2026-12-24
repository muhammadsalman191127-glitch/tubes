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
  String get tampil => nama.isNotEmpty ? nama : (email.isNotEmpty ? email : username);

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

  /// Mengembalikan true kalau server meminta verifikasi kode email (VERIFIKASI_EMAIL=ya).
  static Future<bool> daftar({required String email, required String sandi}) async {
    final d = await _kirim('register', {'email': email, 'sandi': sandi});
    return d['verifikasi'] == true;
  }

  static Future<void> masuk(String akun, String sandi) async {
    final d = await _kirim('login', {'akun': akun, 'sandi': sandi});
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

  /// Mengubah nama dan WhatsApp akun yang sedang login, lalu memperbarui Sesi.kini.
  static Future<void> ubahProfil(String nama, String wa) async {
    final d = await _kirim('profil', {'nama': nama, 'wa': wa});
    Sesi.kini = Pengguna.fromJson(Map<String, dynamic>.from(d['pengguna'] as Map));
    Sesi.berubah.value++;
  }

  static Future<void> gantiSandi(String lama, String baru) async {
    await _kirim('ganti-sandi', {'lama': lama, 'baru': baru});
  }

  /// Khusus admin. Mengembalikan sandi sementara untuk pelanggan itu.
  static Future<String> aturUlangSandi(String akun) async {
    final d = await _kirim('atur-ulang-sandi', {'akun': akun});
    return '${d['sandi']}';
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
