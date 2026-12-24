import 'galeri.dart';
import 'package:material_ui/material_ui.dart';
import 'api_service.dart';
import 'auth.dart';
import 'cari.dart';
import 'form_produk.dart';
import 'foto.dart';
import 'hero.dart';
import 'login_page.dart';
import 'produk_model.dart';
import 'tema.dart';

enum Urutan {
  bawaan('Bawaan (per kategori)'),
  termurah('Harga termurah'),
  termahal('Harga termahal'),
  nama('Nama A-Z');

  const Urutan(this.label);
  final String label;
}

class Katalog extends StatefulWidget {
  const Katalog({super.key});
  @override
  State<Katalog> createState() => _KatalogState();
}

class _KatalogState extends State<Katalog> {
  var data = ApiService.produk();
  final pencarian = TextEditingController();
  String? kategoriDipilih; // null = semua kategori
  var urutan = Urutan.bawaan;
  bool get admin => Sesi.kini?.admin == true;

  @override
  void dispose() {
    pencarian.dispose();
    super.dispose();
  }

  void muatUlang() {
    if (mounted) {
      setState(() {
        data = ApiService.produk();
      });
    }
  }

  Future<void> form([ProdukModel? p]) async {
    final tersimpan = await showDialog<bool>(
        context: context, barrierDismissible: false, builder: (_) => FormProduk(produk: p));
    if (tersimpan == true) muatUlang();
  }

  Future<void> hapus(ProdukModel p) async {
    final pesan = ScaffoldMessenger.of(context);
    final yakin = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hapus produk?'),
        content: Text('"${p.nama}" beserta foto unggahannya akan dihapus permanen.'),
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
    if (yakin != true) return;
    try {
      await ApiService.hapusProduk(p.id);
      muatUlang();
    } catch (_) {
      pesan.showSnackBar(const SnackBar(content: Text('Gagal menghapus produk.')));
    }
  }

  Future<void> ubahUnggulan(ProdukModel p) async {
    final pesan = ScaffoldMessenger.of(context);
    final jadi = !p.unggulan;
    try {
      await ApiService.setUnggulan(p.id, jadi);
      muatUlang();
      pesan.showSnackBar(SnackBar(
          content: Text(jadi ? '"${p.nama}" jadi produk unggulan.' : '"${p.nama}" dilepas dari unggulan.')));
    } catch (_) {
      pesan.showSnackBar(const SnackBar(content: Text('Gagal mengubah produk unggulan.')));
    }
  }

  Widget kartu(ProdukModel p, double lebar) => Container(
        width: lebar,
        height: 318,
        clipBehavior: Clip.antiAlias,
        decoration: kotak(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // Foto bersih untuk pengunjung. Tombol pin hanya tampil untuk admin.
          SizedBox(
            height: 134,
            child: Stack(fit: StackFit.expand, children: [
              gambar(p.gambar),
              if (admin)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Material(
                    color: Colors.white.withAlpha(230),
                    shape: const CircleBorder(),
                    elevation: 1,
                    child: IconButton(
                      tooltip: p.unggulan ? 'Lepas dari unggulan' : 'Jadikan produk unggulan',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(p.unggulan ? Icons.push_pin : Icons.push_pin_outlined,
                          size: 20, color: p.unggulan ? kuning : abu),
                      onPressed: () => ubahUnggulan(p),
                    ),
                  ),
                ),
            ]),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.nama, maxLines: 2, style: gaya(15, gelap, FontWeight.w700)),
                const SizedBox(height: 8),
                Text(p.spesifikasi, maxLines: 2, overflow: TextOverflow.ellipsis, style: gaya(12, abu)),
                const SizedBox(height: 8),
                // Label "Lihat Produk Serupa" di bawah deskripsi.
                LabelKartu(p),
                const Spacer(),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('HARGA MULAI', style: gaya(9, const Color(0xFF94A3B8), FontWeight.w600)),
                      Text.rich(TextSpan(text: rupiah(p.harga), style: gaya(16, indigo, FontWeight.w900),
                          children: [TextSpan(text: ' /${p.satuan}', style: gaya(11, abu))])),
                    ]),
                  ),
                  // Admin mengelola produk, pengunjung dan pelanggan memesan.
                  if (admin) ...[
                    IconButton(
                        tooltip: 'Edit produk',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.edit, size: 18, color: indigo),
                        onPressed: () => form(p)),
                    IconButton(
                        tooltip: 'Hapus produk',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.delete, size: 18, color: Color(0xFFDC2626)),
                        onPressed: () => hapus(p)),
                  ] else
                    TextButton(
                    style: TextButton.styleFrom(
                        backgroundColor: const Color(0xFFEEF2FF),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                    onPressed: () async {
                      // Lewat form, supaya pesanan tercatat di Data Pesanan.
                      if (await wajibMasuk(context)) produkDipesan.value = (produk: p, jumlah: null, detail: null);
                    },
                    child: Text('Pesan', style: gaya(12, const Color(0xFF4338CA), FontWeight.w700)),
                  ),
                ]),
              ]),
            ),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) => wadah(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Katalog Produk & Jasa', textAlign: TextAlign.center, style: gaya(26, indigoTua, FontWeight.w800)),
        const SizedBox(height: 6),
        Text('Pilih kategori layanan yang Anda butuhkan di bawah ini.',
            textAlign: TextAlign.center, style: gaya(13, abu)),
        const SizedBox(height: 24),
        kotakCari(pencarian, 'Cari produk, contoh: stempel, kanopi, mug...', () => setState(() {})),
        const SizedBox(height: 16),
        // Filter kategori dan urutan.
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final k in [null, 'Cetak Digital', 'Bengkel Las', 'Souvenir & Merch'])
            ChoiceChip(
              label: Text(k ?? 'Semua', style: gaya(12, kategoriDipilih == k ? indigoTua : slate, FontWeight.w700)),
              selected: kategoriDipilih == k,
              selectedColor: kuningMuda,
              backgroundColor: Colors.white,
              showCheckmark: false,
              onSelected: (_) => setState(() => kategoriDipilih = k),
            ),
          const SizedBox(width: 8),
          Text('Urutkan:', style: gaya(12, abu, FontWeight.w700)),
          DropdownButton<Urutan>(
            value: urutan,
            underline: const SizedBox.shrink(),
            style: gaya(12, indigo, FontWeight.w700),
            items: [for (final u in Urutan.values) DropdownMenuItem(value: u, child: Text(u.label))],
            onChanged: (u) => setState(() => urutan = u!),
          ),
        ]),
        const SizedBox(height: 28),
        if (admin) ...[
          Align(
              alignment: Alignment.centerRight,
              child: tombol('Tambah Produk', () => form(), ikon: Icons.add)),
          const SizedBox(height: 16),
        ],
        FutureBuilder<List<ProdukModel>>(
          future: data,
          builder: (_, s) {
            if (s.hasError) return const Text('Server API belum jalan.', textAlign: TextAlign.center);
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            return LayoutBuilder(builder: (_, c) {
              final kolom = c.maxWidth >= 800 ? 4 : (c.maxWidth >= 500 ? 2 : 1);
              final w = (c.maxWidth - 22 * (kolom - 1)) / kolom;
              final hasil = s.data!
                  .where((p) => kategoriDipilih == null || p.kategori == kategoriDipilih)
                  .where((p) => cocok(pencarian.text, [p.nama, p.spesifikasi, p.kategori]))
                  .toList();
              double harga(ProdukModel p) => double.tryParse(p.harga) ?? 0;
              // Urutan selain bawaan: satu daftar rata, tanpa pengelompokan kategori.
              final urut = [...hasil];
              if (urutan == Urutan.termurah) urut.sort((a, b) => harga(a).compareTo(harga(b)));
              if (urutan == Urutan.termahal) urut.sort((a, b) => harga(b).compareTo(harga(a)));
              if (urutan == Urutan.nama) urut.sort((a, b) => a.nama.toLowerCase().compareTo(b.nama.toLowerCase()));
              // Produk unggulan hanya di tampilan penuh (semua kategori, urutan bawaan).
              final tampilUnggulan = kategoriDipilih == null && urutan == Urutan.bawaan;
              // Produk unggulan: yang paling dulu di-pin tampil paling kiri.
              final unggulan = hasil.where((p) => p.unggulan).toList()
                ..sort((a, b) {
                  final c = a.unggulanPada.compareTo(b.unggulanPada);
                  return c != 0 ? c : (int.tryParse(a.id) ?? 0).compareTo(int.tryParse(b.id) ?? 0);
                });
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (hasil.isEmpty)
                  SizedBox(
                      width: double.infinity,
                      child: Text('Produk tidak ditemukan.', textAlign: TextAlign.center, style: gaya(13, abu))),
                // Produk unggulan di paling atas (tersembunyi kalau belum ada yang di-pin).
                if (tampilUnggulan && unggulan.isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    margin: const EdgeInsets.only(bottom: 44),
                    decoration: kotak(const Color(0xFFFFFBEB), const Color(0xFFFDE68A), 18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(spacing: 8, children: [
                        const Icon(Icons.star, color: kuning, size: 26),
                        Text('Produk Unggulan', style: gaya(20, indigo, FontWeight.w800)),
                      ]),
                      const SizedBox(height: 4),
                      Text('Pilihan terbaik dari kami.', style: gaya(12, abu)),
                      const SizedBox(height: 18),
                      Wrap(spacing: 22, runSpacing: 22, children: [for (final p in unggulan) kartu(p, w - 40 / kolom)]),
                    ]),
                  ),
                ],
                if (urutan != Urutan.bawaan && urut.isNotEmpty) ...[
                  Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Text('${urut.length} produk - ${urutan.label.toLowerCase()}',
                          style: gaya(13, abu, FontWeight.w700))),
                  Wrap(spacing: 22, runSpacing: 22, children: [for (final p in urut) kartu(p, w)]),
                  const SizedBox(height: 44),
                ],
                // Kategori tanpa hasil pencarian tidak ditampilkan.
                if (urutan == Urutan.bawaan)
                for (final kat in ['Cetak Digital', 'Bengkel Las', 'Souvenir & Merch'])
                  if (hasil.any((p) => p.kategori == kat)) ...[
                  Container(
                    padding: const EdgeInsets.only(left: 12),
                    margin: const EdgeInsets.only(bottom: 22),
                    decoration: const BoxDecoration(border: Border(left: BorderSide(color: kuning, width: 4))),
                    child: Text(kat, style: gaya(20, indigo, FontWeight.w800)),
                  ),
                  Wrap(spacing: 22, runSpacing: 22, children: [
                    for (final p in hasil.where((p) => p.kategori == kat)) kartu(p, w),
                  ]),
                  const SizedBox(height: 44),
                ],
              ]);
            });
          },
        ),
      ]));
}
