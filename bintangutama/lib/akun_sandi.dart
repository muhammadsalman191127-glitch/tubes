import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'auth.dart';
import 'tema.dart';

/// Ganti kata sandi sendiri (admin dan pelanggan).
Future<void> gantiSandi(BuildContext context) async {
  final pesan = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(
      context: context, barrierDismissible: false, builder: (_) => const _DialogGantiSandi());
  if (ok == true) pesan.showSnackBar(const SnackBar(content: Text('Kata sandi berhasil diganti.')));
}

/// Khusus admin: buatkan sandi sementara untuk pelanggan yang lupa.
Future<void> aturUlangSandi(BuildContext context) => showDialog<void>(
    context: context, barrierDismissible: false, builder: (_) => const _DialogAturUlang());

InputDecoration _hias(String judul) =>
    InputDecoration(labelText: judul, border: const OutlineInputBorder());

class _DialogGantiSandi extends StatefulWidget {
  const _DialogGantiSandi();
  @override
  State<_DialogGantiSandi> createState() => _GantiSandiState();
}

class _GantiSandiState extends State<_DialogGantiSandi> {
  final lama = TextEditingController(), baru = TextEditingController(), ulang = TextEditingController();
  var sibuk = false;
  String? galat;

  @override
  void dispose() {
    for (final c in [lama, baru, ulang]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> simpan() async {
    if (lama.text.isEmpty || baru.text.isEmpty) {
      return setState(() => galat = 'Semua kolom wajib diisi.');
    }
    if (baru.text.length < 6) return setState(() => galat = 'Kata sandi baru minimal 6 karakter.');
    if (baru.text != ulang.text) return setState(() => galat = 'Konfirmasi kata sandi baru tidak sama.');
    setState(() {
      sibuk = true;
      galat = null;
    });
    try {
      await Auth.gantiSandi(lama.text, baru.text);
      if (mounted) Navigator.of(context).pop(true);
    } on AuthGalat catch (e) {
      if (mounted) {
        setState(() {
          sibuk = false;
          galat = e.pesan;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          sibuk = false;
          galat = 'Tidak bisa terhubung ke server.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Ganti Kata Sandi'),
        content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 6),
            child: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
              TextField(controller: lama, obscureText: true, decoration: _hias('Kata sandi lama')),
              TextField(controller: baru, obscureText: true, decoration: _hias('Kata sandi baru (min. 6 karakter)')),
              TextField(controller: ulang, obscureText: true, decoration: _hias('Ulangi kata sandi baru')),
              if (galat != null) Text(galat!, style: gaya(12, const Color(0xFFDC2626), FontWeight.w600)),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: sibuk ? null : () => Navigator.of(context).pop(false), child: const Text('Batal')),
          FilledButton(onPressed: sibuk ? null : simpan, child: Text(sibuk ? 'Menyimpan...' : 'Simpan')),
        ],
      );
}

class _DialogAturUlang extends StatefulWidget {
  const _DialogAturUlang();
  @override
  State<_DialogAturUlang> createState() => _AturUlangState();
}

class _AturUlangState extends State<_DialogAturUlang> {
  final akun = TextEditingController();
  var sibuk = false;
  String? galat, sandiBaru, untuk;

  @override
  void dispose() {
    akun.dispose();
    super.dispose();
  }

  Future<void> buat() async {
    final a = akun.text.trim();
    if (a.isEmpty) return setState(() => galat = 'Isi email pelanggan.');
    setState(() {
      sibuk = true;
      galat = null;
    });
    try {
      final s = await Auth.aturUlangSandi(a);
      if (mounted) {
        setState(() {
          sibuk = false;
          sandiBaru = s;
          untuk = a;
        });
      }
    } on AuthGalat catch (e) {
      if (mounted) {
        setState(() {
          sibuk = false;
          galat = e.pesan;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          sibuk = false;
          galat = 'Tidak bisa terhubung ke server.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final selesai = sandiBaru != null;
    return AlertDialog(
      title: const Text('Atur Ulang Sandi Pelanggan'),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 6),
          child: selesai
              ? Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                  Text('Sandi sementara untuk $untuk:', style: gaya(13, slate)),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: kotak(const Color(0xFFEEF2FF), const Color(0xFFC7D2FE)),
                    child: SelectableText(sandiBaru!,
                        textAlign: TextAlign.center, style: gaya(26, indigoTua, FontWeight.w800)),
                  ),
                  Text(
                      'Kirim sandi ini ke pelanggan lewat WhatsApp, lalu minta dia menggantinya '
                      'lewat menu "Ganti Kata Sandi" setelah masuk. Sandi ini hanya tampil sekali.',
                      style: gaya(12, abu)),
                ])
              : Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
                  TextField(
                      controller: akun,
                      keyboardType: TextInputType.emailAddress,
                      decoration: _hias('Email pelanggan'),
                      onSubmitted: (_) => buat()),
                  if (galat != null) Text(galat!, style: gaya(12, const Color(0xFFDC2626), FontWeight.w600)),
                ]),
        ),
      ),
      actions: selesai
          ? [
              TextButton(
                  onPressed: () => Clipboard.setData(ClipboardData(text: sandiBaru!)),
                  child: const Text('Salin sandi')),
              FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Selesai')),
            ]
          : [
              TextButton(onPressed: sibuk ? null : () => Navigator.of(context).pop(), child: const Text('Batal')),
              FilledButton(onPressed: sibuk ? null : buat, child: Text(sibuk ? 'Memproses...' : 'Buat Sandi Sementara')),
            ],
    );
  }
}
