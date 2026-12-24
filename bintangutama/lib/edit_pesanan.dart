import 'package:material_ui/material_ui.dart';
import 'api_service.dart';
import 'pesanan_model.dart';
import 'tema.dart';

/// Minta konfirmasi lalu hapus pesanan. Mengembalikan true kalau terhapus.
Future<bool> hapusPesanan(BuildContext context, PesananModel p) async {
  final pesan = ScaffoldMessenger.of(context);
  final yakin = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Hapus pesanan?'),
      content: Text('Pesanan "${p.produk}" atas nama ${p.nama} akan dihapus permanen.'),
      actions: [
        TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Batal')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
          onPressed: () => Navigator.of(c).pop(true),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
  if (yakin != true) return false;
  try {
    await ApiService.hapus(p.id);
    pesan.showSnackBar(const SnackBar(content: Text('Pesanan dihapus.')));
    return true;
  } catch (_) {
    pesan.showSnackBar(const SnackBar(content: Text('Gagal menghapus pesanan.')));
    return false;
  }
}

/// Form edit pesanan (khusus admin). Menutup dengan nilai true kalau tersimpan.
class EditPesanan extends StatefulWidget {
  const EditPesanan(this.pesanan, {super.key});
  final PesananModel pesanan;
  @override
  State<EditPesanan> createState() => _EditPesananState();
}

class _EditPesananState extends State<EditPesanan> {
  late final nama = TextEditingController(text: widget.pesanan.nama);
  late final wa = TextEditingController(text: widget.pesanan.whatsapp);
  late final produk = TextEditingController(text: widget.pesanan.produk);
  late final detail = TextEditingController(text: widget.pesanan.detail);
  late final total = TextEditingController(
      text: (double.tryParse(widget.pesanan.total) ?? 0).round().toString());
  var sibuk = false;
  String? galat;

  @override
  void dispose() {
    for (final c in [nama, wa, produk, detail, total]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget isianTeks(TextEditingController c, String judul, {TextInputType? jenis, int baris = 1}) => TextField(
        controller: c,
        keyboardType: jenis,
        maxLines: baris,
        style: gaya(13),
        decoration: InputDecoration(labelText: judul, border: const OutlineInputBorder()),
      );

  Future<void> simpan() async {
    final angka = int.tryParse(total.text.trim());
    if (nama.text.trim().isEmpty || wa.text.trim().isEmpty) {
      return setState(() => galat = 'Nama dan WhatsApp wajib diisi.');
    }
    if (angka == null || angka < 0) {
      return setState(() => galat = 'Total harga diisi angka saja, tanpa titik. Contoh: 150000');
    }
    setState(() {
      sibuk = true;
      galat = null;
    });
    try {
      await ApiService.ubah({
        'id': widget.pesanan.id,
        'nama': nama.text.trim(),
        'wa': wa.text.trim(),
        'produk': produk.text.trim(),
        'detail': detail.text.trim(),
        'total': angka,
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          sibuk = false;
          galat = 'Gagal menyimpan. Pastikan server berjalan dan Anda masih login.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Edit Pesanan'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 6),
            child: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
              isianTeks(nama, 'Nama pemesan'),
              isianTeks(wa, 'Nomor WhatsApp', jenis: TextInputType.phone),
              isianTeks(produk, 'Produk'),
              isianTeks(detail, 'Detail pesanan', baris: 3),
              isianTeks(total, 'Total harga (Rp)', jenis: TextInputType.number),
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
