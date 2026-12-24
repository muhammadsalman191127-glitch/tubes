import 'dart:convert';
import 'dart:io';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart';
import 'auth.dart';
import 'database.dart';
import 'env.dart';
import 'pengaturan_bayar.dart';
import 'desain.dart';
import 'email.dart';
import 'produk.dart';
import 'promo.dart';
import 'web_statis.dart';

const header = {
  'content-type': 'application/json',
  'access-control-allow-origin': '*', // untuk pengembangan lokal
  'access-control-allow-methods': 'GET, POST, PUT, DELETE, OPTIONS',
  'access-control-allow-headers': 'content-type, authorization',
};

void main() async {
  final db = await siapkanDatabase();
  await siapkanPengaturanBayar(db);
  await siapkanFoto(db);
  await siapkanDesain(db);
  await siapkanPromo(db);
  await siapkanVerifikasi(db);
  // Kolom pembayaran (diabaikan kalau sudah ada).
  for (final sql in [
    'ALTER TABLE pesanan ADD COLUMN metode_bayar VARCHAR(20) NULL',
    'ALTER TABLE pesanan ADD COLUMN tipe_bayar VARCHAR(10) NULL',
    // Status bayar dipisah dari status pesanan.
    "ALTER TABLE pesanan ADD COLUMN status_bayar VARCHAR(20) NOT NULL DEFAULT 'Belum Bayar'",
    // Memecah status lama satu per satu (aman dijalankan berulang).
    "UPDATE pesanan SET status_bayar = 'DP Diterima' WHERE status = 'DP Diterima'",
    "UPDATE pesanan SET status_bayar = 'Lunas' WHERE status = 'Lunas'",
    "UPDATE pesanan SET status = 'Dikonfirmasi' WHERE status IN ('Menunggu Pembayaran', 'DP Diterima', 'Lunas')",
  ]) {
    try {
      await db.execute(sql);
    } catch (_) {}
  }

  Response json(Object data, [int kode = 200]) =>
      Response(kode, body: jsonEncode(data), headers: header);

  Future<Response> ambil(String sql) async =>
      json((await db.execute(sql)).rows.map((r) => r.assoc()).toList());

  Future<Map<String, dynamic>> badan(Request req) async {
    try {
      final d = jsonDecode(await req.readAsString());
      return d is Map<String, dynamic> ? d : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  // Mencari pengguna dari header "Authorization: Bearer <token>".
  Future<Map<String, String?>?> pengguna(Request req) async {
    final h = req.headers['authorization'] ?? '';
    if (!h.startsWith('Bearer ')) return null;
    final r = await db.execute(
        'SELECT u.id, u.nama, u.username, u.email, u.whatsapp, u.role '
        'FROM sesi s JOIN users u ON u.id = s.user_id '
        'WHERE s.token = :t AND s.dibuat > NOW() - INTERVAL 7 DAY',
        {'t': h.substring(7).trim()});
    return r.rows.isEmpty ? null : Map<String, String?>.from(r.rows.first.assoc());
  }

  Response? tolak(Map<String, String?>? p, {bool admin = false}) {
    if (p == null) return json({'pesan': 'Silakan login dulu'}, 401);
    if (admin && p['role'] != 'admin') {
      return json({'pesan': 'Hanya admin yang boleh mengakses'}, 403);
    }
    return null;
  }

  // Batas percobaan login: 5 kali salah dari alamat yang sama untuk akun yang sama
  // -> ditahan 5 menit. Disimpan di memori, jadi reset kalau server dimatikan.
  final gagalLogin = <String, int>{};
  final kunciLogin = <String, DateTime>{};
  void catatGagal(String kunci) {
    if (gagalLogin.length > 5000) {
      gagalLogin.clear();
      kunciLogin.clear();
    }
    final n = (gagalLogin[kunci] ?? 0) + 1;
    gagalLogin[kunci] = n;
    if (n >= 5) kunciLogin[kunci] = DateTime.now().add(const Duration(minutes: 5));
  }

  // Batas permintaan kode email: maksimal 10 kali per 15 menit dari satu alamat,
  // supaya tidak dipakai untuk membanjiri email orang lain.
  final jejakKode = <String, List<DateTime>>{};
  bool kodeTerlaluSering(Request req) {
    final info = req.context['shelf.io.connection_info'] as HttpConnectionInfo?;
    final ip = info?.remoteAddress.address ?? '';
    final sekarang = DateTime.now();
    if (jejakKode.length > 5000) jejakKode.clear();
    final daftar = jejakKode[ip] ?? <DateTime>[];
    daftar.removeWhere((t) => sekarang.difference(t).inMinutes >= 15);
    daftar.add(sekarang);
    jejakKode[ip] = daftar;
    return daftar.length > 10;
  }

  final formatEmail = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  // Status pesanan (pengerjaan produk) dan status pembayaran dipisah.
  const statusSah = {'Menunggu Konfirmasi', 'Dikonfirmasi', 'Sedang Dikerjakan', 'Selesai'};
  const statusBayarSah = {'Belum Bayar', 'DP Diterima', 'Lunas'};

  final portServer = int.parse(Platform.environment['PORT'] ?? '8080');
  await serve((Request req) async {
    if (req.method == 'OPTIONS') return Response.ok('', headers: header);
    try {
      final rute = '${req.method} ${req.url.path}';
      final bayar = await tanganiPengaturanBayar(req, db);
      if (bayar != null) return bayar;

      if (rute == 'GET api/produk') return await ambil('SELECT * FROM produk ORDER BY id');

      // File desain pesanan (lihat desain.dart)
      final dariDesain = await ruteDesain(req);
      if (dariDesain != null) return dariDesain;

      // Popup promo di beranda (lihat promo.dart)
      final dariPromo = await rutePromo(req, db, header, () => pengguna(req));
      if (dariPromo != null) return dariPromo;

      // Foto dan kelola produk (lihat produk.dart)
      final dariProduk = await ruteProduk(req, db, header, () => pengguna(req));
      if (dariProduk != null) return dariProduk;

      // Hosting: tampilkan hasil "flutter build web" dari folder web (kalau ada).
      final halaman = await ruteWeb(req);
      if (halaman != null) return halaman;

      // ---------- AKUN ----------
      // Verifikasi email saat daftar: nyalakan dengan VERIFIKASI_EMAIL=ya di .env.
      // Bawaan: mati, jadi akun baru langsung aktif tanpa kode.
      final wajibVerifikasi = (ambilEnv('VERIFIKASI_EMAIL') ?? '').trim().toLowerCase() == 'ya';

      if (rute == 'POST api/register') {
        final d = await badan(req);
        final email = '${d['email'] ?? ''}'.trim().toLowerCase();
        final sandi = '${d['sandi'] ?? ''}';
        if (email.isEmpty || sandi.isEmpty) {
          return json({'pesan': 'Email dan kata sandi wajib diisi'}, 400);
        }
        if (email.length > 190 || !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
          return json({'pesan': 'Format email tidak valid'}, 400);
        }
        if (sandi.length < 6) {
          return json({'pesan': 'Kata sandi minimal 6 karakter'}, 400);
        }
        if (kodeTerlaluSering(req)) {
          return json({'pesan': 'Terlalu banyak permintaan. Coba lagi beberapa menit lagi.'}, 429);
        }
        final ada = await db.execute(
            'SELECT id, terverifikasi FROM users WHERE email = :e OR username = :u',
            {'e': email, 'u': email});
        if (ada.rows.isNotEmpty) {
          final a = ada.rows.first.assoc();
          // Akun yang sudah aktif tidak boleh didaftarkan ulang. Akun yang belum
          // diverifikasi boleh mendaftar lagi (sandi diperbarui, kode dikirim ulang).
          if (!wajibVerifikasi || a['terverifikasi'] != '0') {
            return json({'pesan': 'Email sudah terdaftar'}, 409);
          }
          await db.execute('UPDATE users SET password = :p WHERE id = :id',
              {'p': hashSandi(sandi), 'id': a['id']});
        } else {
          // Role selalu "pelanggan": tidak pernah diambil dari data kiriman klien.
          await db.execute(
              "INSERT INTO users (nama, email, whatsapp, password, role, terverifikasi) "
              "VALUES (:n, :e, '', :p, 'pelanggan', 0)",
              {'n': email.split('@').first, 'e': email, 'p': hashSandi(sandi)});
        }
        if (!wajibVerifikasi) {
          await db.execute('UPDATE users SET terverifikasi = 1 WHERE email = :e', {'e': email});
          return json({'pesan': 'ok', 'verifikasi': false});
        }
        final galatKirim = await kirimKode(db, email, 'daftar');
        if (galatKirim != null) {
          return json({'pesan': galatKirim}, galatKirim.startsWith('Tunggu') ? 429 : 503);
        }
        return json({'pesan': 'ok', 'verifikasi': true});
      }

      if (rute == 'POST api/login') {
        final d = await badan(req);
        final akun = '${d['akun'] ?? ''}'.trim().toLowerCase();
        final info = req.context['shelf.io.connection_info'] as HttpConnectionInfo?;
        final kunci = '${info?.remoteAddress.address ?? ''}|$akun';
        final sampai = kunciLogin[kunci];
        if (sampai != null) {
          if (DateTime.now().isBefore(sampai)) {
            final menit = sampai.difference(DateTime.now()).inMinutes + 1;
            return json({'pesan': 'Terlalu banyak percobaan. Coba lagi $menit menit lagi.'}, 429);
          }
          kunciLogin.remove(kunci);
          gagalLogin.remove(kunci);
        }
        final r = await db.execute(
            'SELECT id, nama, username, email, whatsapp, role, password, terverifikasi FROM users '
            'WHERE email = :e OR username = :u',
            {'e': akun, 'u': akun});
        const salah = 'Email/username atau kata sandi salah';
        if (r.rows.isEmpty) {
          catatGagal(kunci);
          return json({'pesan': salah}, 401);
        }
        final u = Map<String, String?>.from(r.rows.first.assoc());
        if (!cekSandi('${d['sandi'] ?? ''}', u['password'] ?? '')) {
          catatGagal(kunci);
          return json({'pesan': salah}, 401);
        }
        gagalLogin.remove(kunci);
        if (u['terverifikasi'] == '0') {
          if (wajibVerifikasi) {
            return json({'pesan': 'Email belum diverifikasi.', 'verifikasi': true}, 403);
          }
          // Verifikasi dimatikan: akun lama yang tertunda ikut diaktifkan (sandinya sudah benar).
          await db.execute('UPDATE users SET terverifikasi = 1 WHERE id = :id', {'id': u['id']});
        }
        u.remove('terverifikasi');
        final token = tokenBaru();
        await db.execute('DELETE FROM sesi WHERE dibuat < NOW() - INTERVAL 7 DAY');
        await db.execute('INSERT INTO sesi (token, user_id) VALUES (:t, :i)',
            {'t': token, 'i': u['id']});
        u.remove('password');
        return json({'token': token, 'pengguna': u});
      }

      // Data akun dari token (dipakai aplikasi untuk tetap login setelah refresh).
      if (rute == 'GET api/akun') {
        final p = await pengguna(req);
        final t = tolak(p);
        if (t != null) return t;
        return json({'pengguna': p});
      }

      // Ubah profil sendiri (nama dan WhatsApp). Email dan peran tidak bisa diubah dari sini.
      if (rute == 'POST api/profil') {
        final p = await pengguna(req);
        final t = tolak(p);
        if (t != null) return t;
        final d = await badan(req);
        final nama = '${d['nama'] ?? ''}'.trim();
        final nomor = '${d['wa'] ?? ''}'.replaceAll(RegExp(r'[\s-]'), '');
        if (nama.isEmpty || nama.length > 100) {
          return json({'pesan': 'Nama wajib diisi (maksimal 100 karakter)'}, 400);
        }
        // WhatsApp boleh kosong, tapi kalau diisi harus nomor yang valid.
        if (nomor.isNotEmpty && !RegExp(r'^(\+62|62|0)8\d{8,11}$').hasMatch(nomor)) {
          return json({'pesan': 'Nomor WhatsApp tidak valid'}, 400);
        }
        await db.execute('UPDATE users SET nama = :n, whatsapp = :w WHERE id = :id',
            {'n': nama, 'w': nomor, 'id': p!['id']});
        return json({'pengguna': {...p, 'nama': nama, 'whatsapp': nomor}});
      }

      // Ganti kata sandi sendiri. Sesi di perangkat lain ikut keluar.
      if (rute == 'POST api/ganti-sandi') {
        final p = await pengguna(req);
        final t = tolak(p);
        if (t != null) return t;
        final kunci = 'ganti|${p!['id']}';
        final sampai = kunciLogin[kunci];
        if (sampai != null) {
          if (DateTime.now().isBefore(sampai)) {
            return json({'pesan': 'Terlalu banyak percobaan. Coba lagi beberapa menit lagi.'}, 429);
          }
          kunciLogin.remove(kunci);
          gagalLogin.remove(kunci);
        }
        final d = await badan(req);
        final lama = '${d['lama'] ?? ''}';
        final baru = '${d['baru'] ?? ''}';
        if (baru.length < 6) return json({'pesan': 'Kata sandi baru minimal 6 karakter'}, 400);
        if (baru == lama) return json({'pesan': 'Kata sandi baru harus berbeda dari yang lama'}, 400);
        final r = await db.execute('SELECT password FROM users WHERE id = :id', {'id': p['id']});
        if (r.rows.isEmpty || !cekSandi(lama, r.rows.first.colAt(0) ?? '')) {
          catatGagal(kunci);
          return json({'pesan': 'Kata sandi lama salah'}, 400);
        }
        gagalLogin.remove(kunci);
        await db.execute('UPDATE users SET password = :p WHERE id = :id',
            {'p': hashSandi(baru), 'id': p['id']});
        final token = (req.headers['authorization'] ?? '').substring(7).trim();
        await db.execute('DELETE FROM sesi WHERE user_id = :id AND token <> :t',
            {'id': p['id'], 't': token});
        return json({'pesan': 'ok'});
      }

      // Admin mengatur ulang sandi pelanggan yang lupa: dibuatkan sandi sementara.
      if (rute == 'POST api/atur-ulang-sandi') {
        final t = tolak(await pengguna(req), admin: true);
        if (t != null) return t;
        final d = await badan(req);
        final akun = '${d['akun'] ?? ''}'.trim().toLowerCase();
        if (akun.isEmpty) return json({'pesan': 'Isi email pelanggan'}, 400);
        final r = await db.execute(
            'SELECT id, role FROM users WHERE email = :e OR username = :u', {'e': akun, 'u': akun});
        if (r.rows.isEmpty) return json({'pesan': 'Akun tidak ditemukan'}, 404);
        final u = r.rows.first.assoc();
        if (u['role'] == 'admin') {
          return json({'pesan': 'Sandi admin tidak bisa diatur ulang dari sini'}, 400);
        }
        final sementara = sandiSementara();
        await db.execute('UPDATE users SET password = :p WHERE id = :id',
            {'p': hashSandi(sementara), 'id': u['id']});
        await db.execute('DELETE FROM sesi WHERE user_id = :id', {'id': u['id']});
        return json({'pesan': 'ok', 'sandi': sementara});
      }

      // Minta kode ke email: tujuan 'daftar' (verifikasi akun) atau 'sandi' (lupa kata sandi).
      // Jawabannya selalu "ok" supaya orang lain tidak bisa mengecek email siapa yang terdaftar.
      if (rute == 'POST api/kirim-kode') {
        if (kodeTerlaluSering(req)) {
          return json({'pesan': 'Terlalu banyak permintaan. Coba lagi beberapa menit lagi.'}, 429);
        }
        final d = await badan(req);
        final email = '${d['email'] ?? ''}'.trim().toLowerCase();
        final tujuan = '${d['tujuan'] ?? ''}';
        if (email.length > 190 || !formatEmail.hasMatch(email)) {
          return json({'pesan': 'Format email tidak valid'}, 400);
        }
        if (tujuan != 'daftar' && tujuan != 'sandi') return json({'pesan': 'Tujuan tidak valid'}, 400);
        final r = await db.execute(
            'SELECT role, terverifikasi FROM users WHERE email = :e', {'e': email});
        final akun = r.rows.isEmpty ? null : r.rows.first.assoc();
        final boleh = akun != null &&
            akun['role'] == 'pelanggan' &&
            (tujuan == 'sandi' || akun['terverifikasi'] == '0');
        if (boleh) {
          final g = await kirimKode(db, email, tujuan);
          if (g != null) return json({'pesan': g}, g.startsWith('Tunggu') ? 429 : 503);
        }
        return json({'pesan': 'ok'});
      }

      // Verifikasi email akun baru dengan kode.
      if (rute == 'POST api/verifikasi') {
        final d = await badan(req);
        final email = '${d['email'] ?? ''}'.trim().toLowerCase();
        final g = await periksaKode(db, email, 'daftar', '${d['kode'] ?? ''}'.trim());
        if (g != null) return json({'pesan': g}, 400);
        await db.execute('UPDATE users SET terverifikasi = 1 WHERE email = :e', {'e': email});
        await hapusKode(db, email, 'daftar');
        return json({'pesan': 'ok'});
      }

      // Lupa kata sandi: kode dari email + sandi baru.
      if (rute == 'POST api/atur-sandi') {
        final d = await badan(req);
        final email = '${d['email'] ?? ''}'.trim().toLowerCase();
        final baru = '${d['baru'] ?? ''}';
        if (baru.length < 6) return json({'pesan': 'Kata sandi baru minimal 6 karakter'}, 400);
        final g = await periksaKode(db, email, 'sandi', '${d['kode'] ?? ''}'.trim());
        if (g != null) return json({'pesan': g}, 400);
        final r = await db.execute(
            "SELECT id FROM users WHERE email = :e AND role = 'pelanggan'", {'e': email});
        if (r.rows.isEmpty) return json({'pesan': 'Akun tidak ditemukan'}, 400);
        final id = r.rows.first.colAt(0);
        await db.execute('UPDATE users SET password = :p, terverifikasi = 1 WHERE id = :id',
            {'p': hashSandi(baru), 'id': id});
        await db.execute('DELETE FROM sesi WHERE user_id = :id', {'id': id});
        await hapusKode(db, email, 'sandi');
        return json({'pesan': 'ok'});
      }

      if (rute == 'POST api/logout') {
        final h = req.headers['authorization'] ?? '';
        if (h.startsWith('Bearer ')) {
          await db.execute('DELETE FROM sesi WHERE token = :t', {'t': h.substring(7).trim()});
        }
        return json({'pesan': 'ok'});
      }

      // ---------- PESANAN ----------
      // Semua pesanan untuk pelanggan yang login. Sengaja TANPA nomor WhatsApp dan harga.
      // Kolom "milik" menandai pesanan buatan pengguna ini (boleh dihapus).
      if (rute == 'GET api/pesanan/saya') {
        final p = await pengguna(req);
        final t = tolak(p);
        if (t != null) return t;
        // Total dan pilihan bayar hanya dikirim untuk pesanan milik pengguna ini.
        final r = await db.execute(
            'SELECT id, nama_pemesan, produk, detail_pesanan, tanggal, status, '
            'status_bayar, user_id, total_harga, metode_bayar, tipe_bayar '
            'FROM pesanan ORDER BY id DESC');
        final uid = '${p!['id']}';
        return json(r.rows.map((b) {
          final m = Map<String, String?>.from(b.assoc());
          final milik = m['user_id'] == uid;
          m['milik'] = milik ? '1' : '0';
          if (!milik) {
            m.remove('total_harga');
            m.remove('metode_bayar');
            m.remove('tipe_bayar');
            m.remove('status_bayar');
          }
          m.remove('user_id');
          return m;
        }).toList());
      }
      if (rute == 'GET api/pesanan') {
        final t = tolak(await pengguna(req), admin: true);
        if (t != null) return t;
        return await ambil('SELECT * FROM pesanan ORDER BY id DESC');
      }
      if (rute == 'POST api/pesanan') {
        final p = await pengguna(req);
        final t = tolak(p);
        if (t != null) return t;
        final d = await badan(req);
        if ('${d['nama']}'.trim().isEmpty || '${d['wa']}'.trim().isEmpty) {
          return json({'pesan': 'Nama dan WhatsApp wajib diisi'}, 400);
        }
        final nomor = '${d['wa']}'.replaceAll(RegExp(r'[\s-]'), '');
        if (!RegExp(r'^(\+62|62|0)8\d{8,11}$').hasMatch(nomor)) {
          return json({'pesan': 'Nomor WhatsApp tidak valid'}, 400);
        }
        // Harga TIDAK diambil dari kiriman klien: server mencari produknya di database
        // lalu menghitung sendiri (harga satuan x jumlah, sama dengan rumus di form).
        final namaProduk = '${d['produk'] ?? ''}'.trim();
        final detailPesan = '${d['detail'] ?? ''}'.trim();
        final nama = '${d['nama']}'.trim();
        if (nama.length > 200 || detailPesan.length > 2000) {
          return json({'pesan': 'Nama atau detail pesanan terlalu panjang'}, 400);
        }
        final cocokJumlah = RegExp(r'^Jumlah:\s*([0-9]+(?:[.,][0-9]+)?)').firstMatch(detailPesan);
        final banyak = double.tryParse((cocokJumlah?.group(1) ?? '').replaceAll(',', '.'));
        if (banyak == null || banyak <= 0 || banyak > 1000000) {
          return json({'pesan': 'Jumlah pesanan tidak valid'}, 400);
        }
        final rp = await db.execute(
            'SELECT harga_satuan FROM produk WHERE nama_produk = :n LIMIT 1', {'n': namaProduk});
        if (rp.rows.isEmpty) return json({'pesan': 'Produk tidak ditemukan'}, 400);
        final hargaSatuan = double.tryParse(rp.rows.first.colAt(0) ?? '') ?? 0;
        final totalHarga = (hargaSatuan * banyak * 100).round() / 100;
        // Desain (opsional): JPG, PNG, PDF (maks. 5 MB) atau CorelDRAW CDR/CDT/CMX (maks. 25 MB).
        String? berkas;
        if (d['desain'] != null) {
          berkas = await simpanDesain(d['desain'], d['desain_nama']);
          if (berkas == null) {
            return json({'pesan': 'Desain harus JPG, PNG, PDF (maks. 5 MB) atau CDR, CDT, CMX (maks. 25 MB)'}, 400);
          }
        }
        try {
          await db.execute(
              'INSERT INTO pesanan (nama_pemesan, whatsapp, produk, detail_pesanan, total_harga, user_id, desain) '
              'VALUES (:nama, :wa, :produk, :detail, :total, :uid, :desain)',
              {
                'nama': nama,
                'wa': nomor,
                'produk': namaProduk,
                'detail': detailPesan,
                'total': totalHarga,
                'uid': p!['id'],
                'desain': berkas,
              });
        } catch (_) {
          await hapusDesain(berkas); // jangan sisakan file yatim kalau gagal tersimpan
          rethrow;
        }
        return json({'pesan': 'ok'});
      }
      if (rute == 'PUT api/pesanan') {
        final t = tolak(await pengguna(req), admin: true);
        if (t != null) return t;
        final d = await badan(req);
        // Boleh mengirim status, status_bayar, atau keduanya.
        final ubahStatus = d['status'] != null;
        final ubahBayar = d['status_bayar'] != null;
        if (!ubahStatus && !ubahBayar) {
          return json({'pesan': 'Tidak ada yang diubah'}, 400);
        }
        if (ubahStatus && !statusSah.contains('${d['status']}')) {
          return json({'pesan': 'Status tidak valid'}, 400);
        }
        if (ubahBayar && !statusBayarSah.contains('${d['status_bayar']}')) {
          return json({'pesan': 'Status pembayaran tidak valid'}, 400);
        }
        await db.execute(
            'UPDATE pesanan SET '
            '${[if (ubahStatus) 'status = :status', if (ubahBayar) 'status_bayar = :bayar'].join(', ')} '
            'WHERE id = :id',
            {
              if (ubahStatus) 'status': d['status'],
              if (ubahBayar) 'bayar': d['status_bayar'],
              'id': d['id'],
            });
        return json({'pesan': 'ok'});
      }

      // Pelanggan memilih cara bayar untuk pesanannya sendiri (sebelum kirim bukti ke WhatsApp).
      if (rute == 'POST api/pesanan/bayar') {
        final p = await pengguna(req);
        final t = tolak(p);
        if (t != null) return t;
        final d = await badan(req);
        final metode = '${d['metode'] ?? ''}';
        final tipe = '${d['tipe'] ?? ''}';
        if (!const {'qris', 'bank', 'ewallet', 'tempat'}.contains(metode) ||
            !const {'lunas', 'dp'}.contains(tipe)) {
          return json({'pesan': 'Metode atau jenis pembayaran tidak valid'}, 400);
        }
        final cek = await db.execute(
            'SELECT status, status_bayar FROM pesanan WHERE id = :id AND user_id = :uid',
            {'id': d['id'], 'uid': p!['id']});
        final bisaBayar = cek.rows.isNotEmpty &&
            const {'Dikonfirmasi', 'Sedang Dikerjakan'}.contains(cek.rows.first.colAt(0)) &&
            cek.rows.first.colAt(1) == 'Belum Bayar';
        if (!bisaBayar) {
          return json({'pesan': 'Pesanan ini belum bisa dibayar. Tunggu konfirmasi admin.'}, 400);
        }
        await db.execute('UPDATE pesanan SET metode_bayar = :m, tipe_bayar = :t WHERE id = :id',
            {'m': metode, 't': tipe, 'id': d['id']});
        return json({'pesan': 'ok'});
      }

      // Edit isi pesanan: hanya admin.
      if (rute == 'PUT api/pesanan/edit') {
        final t = tolak(await pengguna(req), admin: true);
        if (t != null) return t;
        final d = await badan(req);
        final nama = '${d['nama'] ?? ''}'.trim();
        final wa = '${d['wa'] ?? ''}'.trim();
        final total = double.tryParse('${d['total'] ?? ''}'.trim());
        if (nama.isEmpty || wa.isEmpty) {
          return json({'pesan': 'Nama dan WhatsApp wajib diisi'}, 400);
        }
        if (total == null || !total.isFinite || total < 0) {
          return json({'pesan': 'Total harga harus berupa angka'}, 400);
        }
        await db.execute(
            'UPDATE pesanan SET nama_pemesan = :nama, whatsapp = :wa, produk = :produk, '
            'detail_pesanan = :detail, total_harga = :total WHERE id = :id',
            {
              'nama': nama,
              'wa': wa,
              'produk': '${d['produk'] ?? ''}'.trim(),
              'detail': '${d['detail'] ?? ''}'.trim(),
              'total': total,
              'id': d['id'],
            });
        return json({'pesan': 'ok'});
      }
      // Hapus: admin boleh semua pesanan. Pelanggan hanya miliknya sendiri
      // dan hanya selama statusnya masih menunggu.
      if (rute == 'DELETE api/pesanan') {
        final p = await pengguna(req);
        final t = tolak(p);
        if (t != null) return t;
        final admin = p!['role'] == 'admin';
        final id = req.url.queryParameters['id'];
        final lama = await db.execute('SELECT desain FROM pesanan WHERE id = :id', {'id': id});
        final r = await db.execute(
            admin
                ? 'DELETE FROM pesanan WHERE id = :id'
                : 'DELETE FROM pesanan WHERE id = :id AND user_id = :uid '
                    "AND status = 'Menunggu Konfirmasi'",
            {'id': id, if (!admin) 'uid': p['id']});
        if (r.affectedRows == BigInt.zero) {
          return json({'pesan': 'Pesanan tidak bisa dihapus'}, 404);
        }
        if (lama.rows.isNotEmpty) await hapusDesain(lama.rows.first.colAt(0));
        return json({'pesan': 'ok'});
      }

      return json({'pesan': 'Tidak ditemukan'}, 404);
    } catch (e) {
      print('Galat server: $e');
      return json({'pesan': 'Terjadi kesalahan di server'}, 500);
    }
  }, InternetAddress.anyIPv4, portServer); // bisa diakses HP dan internet
  print('API jalan di http://localhost:$portServer');
}
