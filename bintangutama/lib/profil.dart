import 'package:material_ui/material_ui.dart';
import 'auth.dart';
import 'tema.dart';

/// Edit profil sendiri (admin dan pelanggan): nama dan nomor WhatsApp.
Future<void> ubahProfil(BuildContext context) async {
  final pesan = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(
      context: context, barrierDismissible: false, builder: (_) => const _DialogProfil());
  if (ok == true) pesan.showSnackBar(const SnackBar(content: Text('Profil berhasil disimpan.')));
}

InputDecoration _hias(String judul, {String? bantuan}) =>
    InputDecoration(labelText: judul, helperText: bantuan, border: const OutlineInputBorder());

class _DialogProfil extends StatefulWidget {
  const _DialogProfil();
  @override
  State<_DialogProfil> createState() => _ProfilState();
}

class _ProfilState extends State<_DialogProfil> {
  final akun = Sesi.kini!;
  late final nama = TextEditingController(text: akun.nama);
  late final wa = TextEditingController(text: akun.whatsapp);
  var sibuk = false;
  String? galat;

  @override
  void dispose() {
    nama.dispose();
    wa.dispose();
    super.dispose();
  }

  Future<void> simpan() async {
    if (nama.text.trim().isEmpty) return setState(() => galat = 'Nama wajib diisi.');
    final nomor = wa.text.replaceAll(RegExp(r'[\s-]'), '');
    if (nomor.isNotEmpty && !RegExp(r'^(\+62|62|0)8\d{8,11}$').hasMatch(nomor)) {
      return setState(() => galat = 'Nomor WhatsApp tidak valid. Contoh: 081234567890');
    }
    setState(() {
      sibuk = true;
      galat = null;
    });
    try {
      await Auth.ubahProfil(nama.text.trim(), nomor);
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
        title: const Text('Profil Saya'),
        content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 6),
            child: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
              TextField(controller: nama, maxLength: 100, decoration: _hias('Nama')),
              TextField(
                  controller: wa,
                  keyboardType: TextInputType.phone,
                  decoration: _hias('Nomor WhatsApp', bantuan: 'Contoh: 081234567890. Dipakai mengisi form pesanan.')),
              TextFormField(
                  initialValue: akun.email.isNotEmpty ? akun.email : akun.username,
                  enabled: false,
                  decoration: _hias(akun.email.isNotEmpty ? 'Email (tidak bisa diubah)' : 'Username (tidak bisa diubah)')),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Peran: ${akun.admin ? 'Admin' : 'Pelanggan'}', style: gaya(12, abu, FontWeight.w600)),
              ),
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
