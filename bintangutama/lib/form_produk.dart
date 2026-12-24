import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'api_service.dart';
import 'foto.dart';
import 'produk_model.dart';
import 'tema.dart';

/// Form tambah/edit produk (khusus admin). Menutup dengan true kalau tersimpan.
class FormProduk extends StatefulWidget {
  const FormProduk({super.key, this.produk});
  final ProdukModel? produk; // null = produk baru
  @override
  State<FormProduk> createState() => _FormProdukState();
}

class _FormProdukState extends State<FormProduk> {
  static const daftarKategori = ['Cetak Digital', 'Bengkel Las', 'Souvenir & Merch'];
  late var kategori = daftarKategori.contains(widget.produk?.kategori)
      ? widget.produk!.kategori
      : daftarKategori.first;
  late final nama = TextEditingController(text: widget.produk?.nama);
  late final spesifikasi = TextEditingController(text: widget.produk?.spesifikasi);
  late final satuan = TextEditingController(text: widget.produk?.satuan ?? 'pcs');
  late final harga = TextEditingController(
      text: widget.produk == null ? '' : (double.tryParse(widget.produk!.harga) ?? 0).round().toString());
  Uint8List? fotoBaru;
  var sibuk = false;
  String? galat;

  @override
  void dispose() {
    for (final c in [nama, spesifikasi, satuan, harga]) {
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

  Future<void> tempel() async {
    try {
      final b = await tempelFoto();
      if (!mounted) return;
      if (b == null) return setState(() => galat = 'Belum ada gambar yang disalin.');
      pakai(b);
    } catch (_) {
      if (mounted) setState(() => galat = 'Tidak bisa membaca salinan. Izinkan akses clipboard di browser.');
    }
  }

  Future<void> pilih() async {
    final b = await pilihFoto();
    if (b == null || !mounted) return;
    pakai(b);
  }

  void pakai(Uint8List b) {
    if (b.length > 5 * 1024 * 1024) return setState(() => galat = 'Ukuran foto maksimal 5 MB.');
    setState(() {
      fotoBaru = b;
      galat = null;
    });
  }

  Future<void> simpan() async {
    final angka = int.tryParse(harga.text.trim());
    if (nama.text.trim().isEmpty || satuan.text.trim().isEmpty) {
      return setState(() => galat = 'Nama produk dan satuan wajib diisi.');
    }
    if (angka == null || angka < 0) {
      return setState(() => galat = 'Harga diisi angka saja, tanpa titik. Contoh: 25000');
    }
    setState(() {
      sibuk = true;
      galat = null;
    });
    try {
      await ApiService.simpanProduk({
        if (widget.produk != null) 'id': widget.produk!.id,
        'kategori': kategori,
        'nama': nama.text.trim(),
        'spesifikasi': spesifikasi.text.trim(),
        'harga': angka,
        'satuan': satuan.text.trim(),
        if (fotoBaru != null) 'foto': base64Encode(fotoBaru!),
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          sibuk = false;
          galat = '$e'.replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.produk == null ? 'Tambah Produk' : 'Edit Produk'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 6),
            child: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
              Container(
                height: 150,
                width: double.infinity,
                clipBehavior: Clip.antiAlias,
                decoration: kotak(latar),
                child: fotoBaru != null
                    ? Image.memory(fotoBaru!, fit: BoxFit.contain)
                    : widget.produk != null
                        ? gambar(widget.produk!.gambar, fit: BoxFit.contain)
                        : InkWell(
                            onTap: sibuk ? null : pilih,
                            child: Center(
                                child: Column(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.add_photo_alternate_outlined, size: 42, color: indigo),
                              const SizedBox(height: 6),
                              Text('Tambah foto', style: gaya(14, indigo, FontWeight.w700)),
                            ])),
                          ),
              ),
              // Tombol foto: tiga ubin sama lebar, rapi dan berikon (sama seperti Atur Popup Promo).
              Row(spacing: 8, children: [
                Expanded(
                    child: _AksiFoto(
                        ikon: Icons.add_photo_alternate_outlined,
                        teks: fotoBaru != null || widget.produk != null ? 'Ganti' : 'Pilih Foto',
                        aksi: sibuk ? null : pilih)),
                if (kIsWeb)
                  Expanded(
                      child: _AksiFoto(
                          ikon: Icons.content_paste_go_outlined, teks: 'Tempel', aksi: sibuk ? null : tempel)),
                Expanded(
                    child: _AksiFoto(
                        ikon: Icons.delete_outline,
                        teks: 'Hapus',
                        warna: const Color(0xFFDC2626),
                        aksi: sibuk || fotoBaru == null ? null : () => setState(() => fotoBaru = null))),
              ]),
              DropdownButtonFormField<String>(
                initialValue: kategori,
                decoration: const InputDecoration(labelText: 'Kategori', border: OutlineInputBorder()),
                items: [for (final k in daftarKategori) DropdownMenuItem(value: k, child: Text(k))],
                onChanged: (v) => kategori = v!,
              ),
              isianTeks(nama, 'Nama produk'),
              isianTeks(spesifikasi, 'Deskripsi', baris: 2),
              isianTeks(harga, 'Harga (Rp)', jenis: TextInputType.number),
              isianTeks(satuan, 'Satuan (pcs, meter, box, ...)'),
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

/// Ubin tombol foto: ikon di atas, tulisan di bawah.
class _AksiFoto extends StatelessWidget {
  const _AksiFoto({required this.ikon, required this.teks, required this.aksi, this.warna = indigo});
  final IconData ikon;
  final String teks;
  final VoidCallback? aksi;
  final Color warna;
  @override
  Widget build(BuildContext context) {
    final c = aksi == null ? const Color(0xFF94A3B8) : warna;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: aksi,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: kotak(Colors.white, aksi == null ? garis : c.withAlpha(110), 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(ikon, size: 22, color: c),
          const SizedBox(height: 4),
          Text(teks, style: gaya(12, c, FontWeight.w700)),
        ]),
      ),
    );
  }
}
