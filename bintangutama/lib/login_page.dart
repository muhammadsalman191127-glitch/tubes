import 'package:material_ui/material_ui.dart';
import 'auth.dart';
import 'firebase_rest.dart';
import 'tema.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.sukses, this.bisaKembali = false});
  final VoidCallback sukses;
  final bool bisaKembali; // true kalau dibuka dari beranda (ada tombol kembali)
  @override
  State<LoginPage> createState() => _LoginState();
}

class _LoginState extends State<LoginPage> {
  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  final nama = TextEditingController(),
      akun = TextEditingController(),
      sandi = TextEditingController(),
      ulang = TextEditingController();
  var daftar = false, sibuk = false, lihat = false;
  String? galat, berhasil;
  String? tokenTertunda; // token Firebase untuk kirim ulang tautan verifikasi
  var perluVerifikasi = false;

  @override
  void dispose() {
    for (final c in [nama, akun, sandi, ulang]) {
      c.dispose();
    }
    super.dispose();
  }

  InputDecoration dekor(String petunjuk, IconData ikon, {Widget? akhir}) {
    OutlineInputBorder garisKotak(Color warna, [double tebal = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: warna, width: tebal));
    return InputDecoration(
      hintText: petunjuk,
      hintStyle: gaya(13, abu),
      prefixIcon: Icon(ikon, size: 18, color: indigo),
      suffixIcon: akhir,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12),
      border: garisKotak(garis),
      enabledBorder: garisKotak(garis),
      focusedBorder: garisKotak(indigo, 1.6),
    );
  }

  Widget lab(String teks, Widget isi) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(teks, style: gaya(11, indigo, FontWeight.w800).copyWith(letterSpacing: 0.6)),
        const SizedBox(height: 6),
        isi,
      ]);

  Widget kolom(TextEditingController c, String petunjuk, IconData ikon,
          {bool rahasia = false, TextInputType? jenis}) =>
      TextField(
        controller: c,
        obscureText: rahasia && !lihat,
        keyboardType: jenis,
        style: gaya(13, gelap),
        onSubmitted: (_) => kirim(),
        decoration: dekor(
          petunjuk,
          ikon,
          akhir: rahasia
              ? IconButton(
                  icon: Icon(lihat ? Icons.visibility_off : Icons.visibility, size: 18, color: abu),
                  onPressed: () => setState(() => lihat = !lihat),
                )
              : null,
        ),
      );

  void ganti(bool modeDaftar) => setState(() {
        daftar = modeDaftar;
        galat = null;
        berhasil = null;
        perluVerifikasi = false;
        tokenTertunda = null;
        sandi.clear();
        ulang.clear();
      });

  Future<void> kirim() async {
    if (sibuk) return;
    final a = akun.text.trim();
    String? pesan;
    if (daftar) {
      if (nama.text.trim().isEmpty) {
        pesan = 'Nama lengkap wajib diisi.';
      } else if (a.isEmpty) {
        pesan = 'Email wajib diisi.';
      } else if (firebaseAktif && !_email.hasMatch(a)) {
        pesan = 'Format email tidak valid.';
      } else if (!firebaseAktif && (a.length < 3 || a.length > 50 || a.contains(RegExp(r'\s')))) {
        pesan = 'Akun 3 sampai 50 karakter, tanpa spasi.';
      } else if (sandi.text.length < 6) {
        pesan = 'Kata sandi minimal 6 karakter.';
      } else if (sandi.text != ulang.text) {
        pesan = 'Konfirmasi kata sandi tidak sama.';
      }
    } else if (a.isEmpty || sandi.text.isEmpty) {
      pesan = 'Email/username dan kata sandi wajib diisi.';
    }
    if (pesan != null) return setState(() => galat = pesan);

    setState(() {
      sibuk = true;
      galat = null;
      berhasil = null;
      perluVerifikasi = false;
    });
    try {
      if (daftar) {
        if (firebaseAktif) {
          // Firebase membuat akun dan mengirim tautan verifikasi ke email.
          await FirebaseAuth.daftar(nama.text.trim(), a.toLowerCase(), sandi.text);
          if (!mounted) return;
          await dialogBerhasil(a);
          if (!mounted) return;
          nama.clear();
          ganti(false);
        } else {
          // Tanpa Firebase: akun bebas dan langsung aktif.
          await Auth.daftar(akun: a, sandi: sandi.text);
          await Auth.masuk(a, sandi.text);
          widget.sukses();
        }
      } else {
        if (firebaseAktif && _email.hasMatch(a)) {
          String? idToken;
          try {
            idToken = await FirebaseAuth.masuk(a.toLowerCase(), sandi.text);
          } on FirebaseGalat catch (e) {
            if (!e.salahLogin) rethrow; // salah sandi: coba akun lama di bawah
          }
          if (idToken != null) {
            tokenTertunda = idToken;
            await Auth.masukFirebase(idToken);
            widget.sukses();
            return;
          }
        }
        // Admin (username) dan akun lama masuk lewat server.
        await Auth.masuk(a, sandi.text);
        widget.sukses();
      }
    } on FirebaseGalat catch (e) {
      tampilGalat(e.pesan);
    } on AuthGalat catch (e) {
      tampilGalat(e.pesan, verifikasi: e.perluVerifikasi);
    } catch (_) {
      tampilGalat('Tidak bisa terhubung. Periksa internet dan pastikan server Dart sudah berjalan.');
    }
  }

  void tampilGalat(String pesan, {bool verifikasi = false}) {
    if (!mounted) return;
    setState(() {
      galat = pesan;
      perluVerifikasi = verifikasi && tokenTertunda != null;
      sibuk = false;
    });
  }

  Future<void> kirimUlangVerifikasi() async {
    final token = tokenTertunda;
    if (token == null || sibuk) return;
    setState(() => sibuk = true);
    try {
      await FirebaseAuth.kirimVerifikasi(token);
      if (!mounted) return;
      setState(() {
        galat = null;
        perluVerifikasi = false;
        berhasil = 'Tautan verifikasi dikirim ulang ke ${akun.text.trim()}. Cek juga folder Spam.';
      });
    } on FirebaseGalat catch (e) {
      tampilGalat(e.pesan);
    } catch (_) {
      tampilGalat('Gagal mengirim ulang tautan. Coba lagi.');
    }
    if (mounted) setState(() => sibuk = false);
  }

  Future<void> dialogBerhasil(String email) => showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (d) => AlertDialog(
          icon: const Icon(Icons.mark_email_read_outlined, size: 44, color: indigo),
          title: const Text('Registrasi Berhasil!', textAlign: TextAlign.center),
          content: Text(
              'Tautan verifikasi dikirim ke\n$email\n\n'
              'Cek email Anda (termasuk folder Spam), buka tautannya, lalu masuk.',
              textAlign: TextAlign.center,
              style: gaya(13, slate)),
          actions: [
            SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: () => Navigator.of(d).pop(), child: const Text('OK, Mengerti'))),
          ],
        ),
      );

  void hubungiAdmin() {
    final a = akun.text.trim();
    bukaWa('Halo Admin Percetakan Bintang Utama, saya lupa kata sandi akun saya'
        '${a.isEmpty ? '' : ' ($a)'}. Mohon dibantu atur ulang.');
  }

  // Lupa kata sandi: tautan reset dikirim ke email lewat Firebase. Akun lama (tanpa
  // Firebase) tetap bisa minta admin mengatur ulang lewat WhatsApp.
  Future<void> lupaSandi() async {
    if (!firebaseAktif) return hubungiAdmin();
    final c = TextEditingController(text: _email.hasMatch(akun.text.trim()) ? akun.text.trim() : '');
    final email = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Lupa Kata Sandi'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Masukkan email akun Anda. Kami kirim tautan untuk membuat kata sandi baru.',
              style: gaya(13, slate)),
          const SizedBox(height: 12),
          TextField(
              controller: c,
              keyboardType: TextInputType.emailAddress,
              style: gaya(13, gelap),
              decoration: dekor('contoh@email.com', Icons.alternate_email)),
        ]),
        actions: [
          TextButton(
              onPressed: () {
                Navigator.of(d).pop();
                hubungiAdmin();
              },
              child: const Text('Hubungi admin')),
          TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.of(d).pop(c.text.trim()), child: const Text('Kirim tautan')),
        ],
      ),
    );
    if (email == null || email.isEmpty || !mounted) return;
    if (!_email.hasMatch(email)) return setState(() => galat = 'Format email tidak valid.');
    setState(() {
      sibuk = true;
      galat = null;
      berhasil = null;
    });
    final umum = 'Jika email $email terdaftar, tautan untuk membuat kata sandi baru sudah dikirim. '
        'Cek juga folder Spam.';
    try {
      await FirebaseAuth.kirimResetSandi(email.toLowerCase());
      if (mounted) setState(() => berhasil = umum);
    } on FirebaseGalat catch (e) {
      if (e.kode == 'EMAIL_NOT_FOUND') {
        if (mounted) setState(() => berhasil = umum); // tidak membocorkan email yang terdaftar
      } else {
        tampilGalat(e.pesan);
      }
    } catch (_) {
      tampilGalat('Tidak bisa terhubung. Periksa koneksi internet Anda.');
    }
    if (mounted) setState(() => sibuk = false);
  }

  Widget pesanBox(String teks, Color warna, {Widget? aksi}) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: warna.withAlpha(25),
            border: Border.all(color: warna),
            borderRadius: BorderRadius.circular(10)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(teks, style: gaya(12, gelap, FontWeight.w600)),
          if (aksi != null) aksi,
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final form = Container(
      constraints: const BoxConstraints(maxWidth: 400),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, 10))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
        Center(
          child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset('assets/images/logo_BU.jpeg', width: 60, height: 60, fit: BoxFit.cover)),
        ),
        Text('BINTANG UTAMA', textAlign: TextAlign.center, style: gaya(19, indigoTua, FontWeight.w800)),
        Text(daftar ? 'Buat akun baru untuk mulai memesan' : 'Masuk ke akun Anda',
            textAlign: TextAlign.center, style: gaya(13, slate, FontWeight.w600)),
        if (berhasil != null) pesanBox(berhasil!, const Color(0xFF10B981)),
        if (galat != null)
          pesanBox(galat!, const Color(0xFFEF4444),
              aksi: perluVerifikasi
                  ? Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: InkWell(
                        onTap: kirimUlangVerifikasi,
                        child: Text('Kirim ulang tautan verifikasi',
                            style: gaya(12, indigo, FontWeight.w800)
                                .copyWith(decoration: TextDecoration.underline)),
                      ),
                    )
                  : null),
        if (daftar) lab('NAMA LENGKAP', kolom(nama, 'Masukkan nama lengkap', Icons.person_outline)),
        lab(daftar ? 'EMAIL' : 'EMAIL / USERNAME',
            kolom(akun, daftar ? 'contoh@email.com' : 'Email atau username',
                daftar ? Icons.alternate_email : Icons.person_outline,
                jenis: TextInputType.emailAddress)),
        lab('PASSWORD',
            kolom(sandi, daftar ? 'Minimal 6 karakter' : 'Kata sandi', Icons.lock_outline, rahasia: true)),
        if (daftar)
          lab('KONFIRMASI PASSWORD', kolom(ulang, 'Ulangi password', Icons.lock_outline, rahasia: true)),
        if (!daftar)
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              onTap: lupaSandi,
              child: Text('Lupa kata sandi?',
                  style: gaya(12, indigo, FontWeight.w700).copyWith(decoration: TextDecoration.underline)),
            ),
          ),
        const SizedBox(height: 2),
        tombol(sibuk ? 'Memproses...' : (daftar ? 'Daftar sekarang' : 'Masuk'), kirim,
            ikon: daftar ? Icons.person_add_alt_1 : Icons.login, latar: indigo, warna: Colors.white),
        Row(children: [
          const Expanded(child: Divider()),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text('atau', style: gaya(11, abu))),
          const Expanded(child: Divider()),
        ]),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(daftar ? 'Sudah punya akun? ' : 'Belum punya akun? ', style: gaya(12, slate)),
            InkWell(
              onTap: () => ganti(!daftar),
              child: Text(daftar ? 'Masuk di sini' : 'Daftar di sini',
                  style: gaya(12, indigo, FontWeight.w800).copyWith(decoration: TextDecoration.underline)),
            ),
          ],
        ),
        if (firebaseAktif) ...[
          const Divider(),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.lock_outline, size: 13, color: abu),
            const SizedBox(width: 6),
            Text('Data kamu dilindungi Firebase Authentication', style: gaya(10, abu)),
          ]),
        ],
      ]),
    );

    return Scaffold(
      body: Stack(children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: const BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [indigoTua, indigo, gelap])),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, widget.bisaKembali ? 64 : 20, 20, 20),
              child: Center(child: form),
            ),
          ),
        ),
        if (widget.bisaKembali)
          Positioned(
            top: 12,
            left: 12,
            child: SafeArea(
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).pop(false),
                icon: const Icon(Icons.arrow_back, color: Colors.white, size: 18),
                label: Text('Kembali ke beranda', style: gaya(12, Colors.white, FontWeight.w600)),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Pastikan pengguna sudah login. Kalau belum, tampilkan halaman login dan
/// tunggu sampai selesai. Mengembalikan true kalau akhirnya sudah login.
Future<bool> wajibMasuk(BuildContext context) async {
  if (Sesi.masuk) return true;
  await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (c) => LoginPage(bisaKembali: true, sukses: () => Navigator.of(c).pop(true)),
    ),
  );
  return Sesi.masuk;
}
