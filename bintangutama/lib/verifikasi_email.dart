import 'package:material_ui/material_ui.dart';
import 'auth.dart';
import 'tema.dart';

String _pesanGalat(Object e) {
  if (e is AuthGalat) return e.pesan;
  return 'Tidak bisa terhubung ke server.';
}

InputDecoration _hias(String judul) =>
    InputDecoration(labelText: judul, border: const OutlineInputBorder());

/// Jendela memasukkan kode verifikasi yang dikirim ke email saat mendaftar.
/// Mengembalikan true kalau email berhasil diverifikasi.
Future<bool> bukaVerifikasi(BuildContext context, String email) async =>
    await showDialog<bool>(
        context: context, barrierDismissible: false, builder: (_) => _DialogVerifikasi(email)) ??
    false;

/// Lupa kata sandi: minta kode ke email, lalu buat kata sandi baru.
Future<void> bukaLupaSandi(BuildContext context, String emailAwal) async {
  final pesan = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(
      context: context, barrierDismissible: false, builder: (_) => _DialogLupaSandi(emailAwal));
  if (ok == true) {
    pesan.showSnackBar(const SnackBar(content: Text('Kata sandi berhasil diubah. Silakan masuk.')));
  }
}

class _DialogVerifikasi extends StatefulWidget {
  const _DialogVerifikasi(this.email);
  final String email;
  @override
  State<_DialogVerifikasi> createState() => _VerifikasiState();
}

class _VerifikasiState extends State<_DialogVerifikasi> {
  final kode = TextEditingController();
  var sibuk = false;
  String? galat, info;

  @override
  void dispose() {
    kode.dispose();
    super.dispose();
  }

  Future<void> verifikasi() async {
    if (kode.text.trim().isEmpty) return setState(() => galat = 'Isi kode dari email.');
    setState(() {
      sibuk = true;
      galat = null;
      info = null;
    });
    try {
      await Auth.verifikasi(widget.email, kode.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          sibuk = false;
          galat = _pesanGalat(e);
        });
      }
    }
  }

  Future<void> kirimUlang() async {
    setState(() {
      galat = null;
      info = null;
    });
    try {
      await Auth.kirimKode(widget.email, 'daftar');
      if (mounted) setState(() => info = 'Kode baru dikirim. Cek email dan folder Spam.');
    } catch (e) {
      if (mounted) setState(() => galat = _pesanGalat(e));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Verifikasi Email'),
        content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 6),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
              Text('Kami mengirim kode 6 angka ke ${widget.email}. Cek juga folder Spam. Kode berlaku 10 menit.',
                  style: gaya(12, abu)),
              TextField(
                  controller: kode,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: _hias('Kode verifikasi'),
                  onSubmitted: (_) => verifikasi()),
              if (info != null) Text(info!, style: gaya(12, const Color(0xFF059669), FontWeight.w600)),
              if (galat != null) Text(galat!, style: gaya(12, const Color(0xFFDC2626), FontWeight.w600)),
              Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(onPressed: sibuk ? null : kirimUlang, child: const Text('Kirim ulang kode'))),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: sibuk ? null : () => Navigator.of(context).pop(false), child: const Text('Nanti')),
          FilledButton(onPressed: sibuk ? null : verifikasi, child: Text(sibuk ? 'Memeriksa...' : 'Verifikasi')),
        ],
      );
}

class _DialogLupaSandi extends StatefulWidget {
  const _DialogLupaSandi(this.emailAwal);
  final String emailAwal;
  @override
  State<_DialogLupaSandi> createState() => _LupaSandiState();
}

class _LupaSandiState extends State<_DialogLupaSandi> {
  late final email = TextEditingController(text: widget.emailAwal.contains('@') ? widget.emailAwal : '');
  final kode = TextEditingController(), baru = TextEditingController(), ulang = TextEditingController();
  var langkah = 1, sibuk = false;
  String? galat, info;

  @override
  void dispose() {
    for (final c in [email, kode, baru, ulang]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> kirimKode() async {
    final a = email.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(a)) {
      return setState(() => galat = 'Isi email yang valid.');
    }
    setState(() {
      sibuk = true;
      galat = null;
      info = null;
    });
    try {
      await Auth.kirimKode(a, 'sandi');
      if (mounted) {
        setState(() {
          sibuk = false;
          langkah = 2;
          info = 'Kalau email terdaftar, kode sudah dikirim. Cek email dan folder Spam.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          sibuk = false;
          galat = _pesanGalat(e);
        });
      }
    }
  }

  Future<void> simpan() async {
    if (kode.text.trim().isEmpty) return setState(() => galat = 'Isi kode dari email.');
    if (baru.text.length < 6) return setState(() => galat = 'Kata sandi baru minimal 6 karakter.');
    if (baru.text != ulang.text) return setState(() => galat = 'Konfirmasi kata sandi tidak sama.');
    setState(() {
      sibuk = true;
      galat = null;
      info = null;
    });
    try {
      await Auth.aturSandi(email.text.trim(), kode.text.trim(), baru.text);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          sibuk = false;
          galat = _pesanGalat(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Lupa Kata Sandi'),
        content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 6),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
              if (langkah == 1) ...[
                Text('Masukkan email akun Anda. Kami kirim kode 6 angka untuk membuat kata sandi baru.',
                    style: gaya(12, abu)),
                TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: _hias('Email'),
                    onSubmitted: (_) => kirimKode()),
              ] else ...[
                Text('Kode dikirim ke ${email.text.trim()}. Berlaku 10 menit.', style: gaya(12, abu)),
                TextField(
                    controller: kode,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: _hias('Kode dari email')),
                TextField(controller: baru, obscureText: true, decoration: _hias('Kata sandi baru (min. 6 karakter)')),
                TextField(controller: ulang, obscureText: true, decoration: _hias('Ulangi kata sandi baru')),
                Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(onPressed: sibuk ? null : kirimKode, child: const Text('Kirim ulang kode'))),
              ],
              if (info != null) Text(info!, style: gaya(12, const Color(0xFF059669), FontWeight.w600)),
              if (galat != null) Text(galat!, style: gaya(12, const Color(0xFFDC2626), FontWeight.w600)),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => bukaWa('Halo Admin Percetakan Bintang Utama, saya lupa kata sandi akun saya'
                      '${email.text.trim().isEmpty ? '' : ' (${email.text.trim()})'} dan tidak menerima kode. '
                      'Mohon dibantu diatur ulang. Terima kasih.'),
                  child: const Text('Tidak menerima kode? Hubungi admin'),
                ),
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: sibuk ? null : () => Navigator.of(context).pop(false), child: const Text('Batal')),
          FilledButton(
              onPressed: sibuk ? null : (langkah == 1 ? kirimKode : simpan),
              child: Text(sibuk ? 'Memproses...' : (langkah == 1 ? 'Kirim Kode' : 'Simpan Sandi Baru'))),
        ],
      );
}
