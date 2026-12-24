import 'package:material_ui/material_ui.dart';
import 'auth.dart';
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

  final akun = TextEditingController(), sandi = TextEditingController(), ulang = TextEditingController();
  var daftar = false, sibuk = false, lihat = false;
  String? galat, berhasil;
  String? tokenTertunda; // token Firebase untuk kirim ulang tautan verifikasi
  var perluVerifikasi = false;

  @override
  void dispose() {
    for (final c in [akun, sandi, ulang]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget input(TextEditingController c, String petunjuk, {bool rahasia = false, TextInputType? jenis}) =>
      TextField(
        controller: c,
        obscureText: rahasia && !lihat,
        keyboardType: jenis,
        style: gaya(13, Colors.white),
        onSubmitted: (_) => kirim(),
        decoration: rahasia
            ? isian(petunjuk).copyWith(
                suffixIcon: IconButton(
                  icon: Icon(lihat ? Icons.visibility_off : Icons.visibility, size: 18, color: abu),
                  onPressed: () => setState(() => lihat = !lihat),
                ),
              )
            : isian(petunjuk),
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
      if (a.isEmpty || sandi.text.isEmpty) {
        pesan = 'Email dan kata sandi wajib diisi.';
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
          // Nama tampilan diambil dari bagian email sebelum tanda @.
          await FirebaseAuth.daftar(a.split('@').first, a.toLowerCase(), sandi.text);
          if (!mounted) return;
          await dialogBerhasil(a);
          if (!mounted) return;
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
              decoration: const InputDecoration(
                  hintText: 'contoh@email.com',
                  prefixIcon: Icon(Icons.alternate_email, size: 18),
                  border: OutlineInputBorder())),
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
        decoration: kotak(warna.withAlpha(40), warna, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(teks, style: gaya(12, Colors.white, FontWeight.w600)),
          if (aksi != null) aksi,
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final form = Container(
      constraints: const BoxConstraints(maxWidth: 400),
      padding: const EdgeInsets.all(28),
      decoration: kotak(const Color(0x1AFFFFFF), const Color(0x33FFFFFF), 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
        Center(
          child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset('assets/images/logo_BU.jpeg', width: 64, height: 64, fit: BoxFit.cover)),
        ),
        Text('BINTANG UTAMA', textAlign: TextAlign.center, style: gaya(20, Colors.white, FontWeight.w800)),
        Text('PERCETAKAN & BENGKEL LAS',
            textAlign: TextAlign.center, style: gaya(10, kuningMuda, FontWeight.w700)),
        const SizedBox(height: 6),
        Text(daftar ? 'Buat Akun Baru' : 'Masuk ke Akun Anda',
            textAlign: TextAlign.center, style: gaya(16, Colors.white, FontWeight.w700)),
        if (berhasil != null) pesanBox(berhasil!, const Color(0xFF10B981)),
        if (galat != null)
          pesanBox(galat!, const Color(0xFFEF4444),
              aksi: perluVerifikasi
                  ? Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: InkWell(
                        onTap: kirimUlangVerifikasi,
                        child: Text('Kirim ulang tautan verifikasi',
                            style: gaya(12, kuningMuda, FontWeight.w800)
                                .copyWith(decoration: TextDecoration.underline)),
                      ),
                    )
                  : null),
        label(daftar ? 'Email' : 'Email / Username',
            input(akun, daftar ? 'nama@email.com' : 'Email atau username', jenis: TextInputType.emailAddress)),
        label('Kata Sandi', input(sandi, daftar ? 'Minimal 6 karakter' : 'Kata sandi', rahasia: true)),
        if (daftar) label('Ulangi Kata Sandi', input(ulang, 'Ketik ulang kata sandi', rahasia: true)),
        if (!daftar)
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              onTap: lupaSandi,
              child: Text('Lupa kata sandi?',
                  style: gaya(12, kuningMuda, FontWeight.w700).copyWith(decoration: TextDecoration.underline)),
            ),
          ),
        const SizedBox(height: 4),
        tombol(sibuk ? 'Memproses...' : (daftar ? 'Daftar' : 'Masuk'), kirim,
            ikon: daftar ? Icons.person_add : Icons.login),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(daftar ? 'Sudah punya akun? ' : 'Belum punya akun? ', style: gaya(12, const Color(0xFFCBD5E1))),
            InkWell(
              onTap: () => ganti(!daftar),
              child: Text(daftar ? 'Masuk' : 'Daftar',
                  style: gaya(12, kuningMuda, FontWeight.w800).copyWith(decoration: TextDecoration.underline)),
            ),
          ],
        ),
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
