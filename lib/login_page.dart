import 'package:material_ui/material_ui.dart';
import 'auth.dart';
import 'tema.dart';
import 'verifikasi_email.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.sukses, this.bisaKembali = false});
  final VoidCallback sukses;
  final bool bisaKembali; // true kalau dibuka dari beranda (ada tombol kembali)
  @override
  State<LoginPage> createState() => _LoginState();
}

class _LoginState extends State<LoginPage> {
  final akun = TextEditingController(), sandi = TextEditingController(), ulang = TextEditingController();
  var daftar = false, sibuk = false, lihat = false;
  String? galat, berhasil;

  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  @override
  void dispose() {
    for (final c in [akun, sandi, ulang]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget input(TextEditingController c, String petunjuk,
          {bool rahasia = false, TextInputType? jenis}) =>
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
        sandi.clear();
        ulang.clear();
      });

  Future<void> kirim() async {
    if (sibuk) return;
    final a = akun.text.trim();
    String? pesan;
    if (a.isEmpty || sandi.text.isEmpty) {
      pesan = daftar ? 'Email dan kata sandi wajib diisi.' : 'Email/username dan kata sandi wajib diisi.';
    } else if (daftar) {
      if (!_email.hasMatch(a)) {
        pesan = 'Format email tidak valid.';
      } else if (sandi.text.length < 6) {
        pesan = 'Kata sandi minimal 6 karakter.';
      } else if (sandi.text != ulang.text) {
        pesan = 'Konfirmasi kata sandi tidak sama.';
      }
    }
    if (pesan != null) return setState(() => galat = pesan);

    setState(() {
      sibuk = true;
      galat = null;
      berhasil = null;
    });
    try {
      if (daftar) {
        final perluKode = await Auth.daftar(email: a, sandi: sandi.text);
        if (!mounted) return;
        if (!perluKode) {
          // Tanpa verifikasi kode: akun langsung aktif, pelanggan langsung masuk.
          await Auth.masuk(a, sandi.text);
          widget.sukses();
          return;
        }
        // Verifikasi aktif: pelanggan memasukkan kode yang dikirim ke emailnya.
        final ok = await bukaVerifikasi(context, a);
        if (!mounted) return;
        setState(() {
          daftar = false;
          sibuk = false;
          sandi.clear();
          ulang.clear();
          berhasil = ok
              ? 'Email terverifikasi. Silakan masuk dengan email dan kata sandi Anda.'
              : 'Pendaftaran tersimpan. Verifikasi emailnya saat masuk.';
        });
      } else {
        await Auth.masuk(a, sandi.text);
        widget.sukses();
      }
    } on AuthGalat catch (e) {
      // Sandi benar tapi email belum diverifikasi: kirim kode baru dan minta kodenya.
      if (e.perluVerifikasi && mounted) {
        try {
          await Auth.kirimKode(a, 'daftar');
        } catch (_) {}
        if (!mounted) return;
        final ok = await bukaVerifikasi(context, a);
        if (!mounted) return;
        setState(() {
          sibuk = false;
          berhasil = ok ? 'Email terverifikasi. Silakan masuk lagi.' : null;
          galat = ok ? null : 'Email belum diverifikasi.';
        });
        return;
      }
      if (mounted) {
        setState(() {
          galat = e.pesan;
          sibuk = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          galat = 'Tidak bisa terhubung ke server. Pastikan server Dart sudah berjalan.';
          sibuk = false;
        });
      }
    }
  }

  // Lupa kata sandi: kode dikirim ke email (ada pilihan hubungi admin kalau kode tidak masuk).
  void lupaSandi() => bukaLupaSandi(context, akun.text.trim());

  Widget pesanBox(String teks, Color warna) => Container(
        padding: const EdgeInsets.all(12),
        decoration: kotak(warna.withAlpha(40), warna, 8),
        child: Text(teks, style: gaya(12, Colors.white, FontWeight.w600)),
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
        Text('BINTANG UTAMA',
            textAlign: TextAlign.center, style: gaya(20, Colors.white, FontWeight.w800)),
        Text('PERCETAKAN & BENGKEL LAS',
            textAlign: TextAlign.center, style: gaya(10, kuningMuda, FontWeight.w700)),
        const SizedBox(height: 6),
        Text(daftar ? 'Buat Akun Baru' : 'Masuk ke Akun Anda',
            textAlign: TextAlign.center, style: gaya(16, Colors.white, FontWeight.w700)),
        if (berhasil != null) pesanBox(berhasil!, const Color(0xFF10B981)),
        if (galat != null) pesanBox(galat!, const Color(0xFFEF4444)),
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
            Text(daftar ? 'Sudah punya akun? ' : 'Belum punya akun? ',
                style: gaya(12, const Color(0xFFCBD5E1))),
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
