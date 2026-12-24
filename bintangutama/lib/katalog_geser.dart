import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'api_service.dart';
import 'auth.dart';
import 'form_produk.dart';
import 'foto.dart';
import 'galeri.dart';
import 'hero.dart';
import 'login_page.dart';
import 'produk_model.dart';
import 'tema.dart';

/// Katalog bergaya aplikasi: tiap kategori satu baris kartu yang digeser ke
/// samping. Ada kotak cari dan tombol kategori. Fitur admin (tambah, edit, hapus,
/// pin unggulan) dan pesan lewat form tetap ada di sini.
class KatalogGeser extends StatefulWidget {
  const KatalogGeser({super.key});
  @override
  State<KatalogGeser> createState() => _KatalogGeserState();
}

// Supaya baris bisa digeser dengan mouse/trackpad di laptop, bukan hanya sentuhan.
ScrollBehavior _bisaDiseret(BuildContext c) => ScrollConfiguration.of(c).copyWith(
      dragDevices: {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      },
      scrollbars: false,
    );

double _tinggiKartu(bool desk) => desk ? 312 : 292;

class _KatalogGeserState extends State<KatalogGeser> {
  var data = ApiService.produk();
  final cari = TextEditingController();
  var kategori = 'Semua';
  bool get admin => Sesi.kini?.admin == true;

  @override
  void dispose() {
    cari.dispose();
    super.dispose();
  }

  List<ProdukModel> saring(List<ProdukModel> semua) {
    final q = cari.text.trim().toLowerCase();
    return semua
        .where((p) =>
            (kategori == 'Semua' || p.kategori == kategori) &&
            (q.isEmpty || p.nama.toLowerCase().contains(q) || p.spesifikasi.toLowerCase().contains(q)))
        .toList();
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

  // Pesan lewat form supaya pesanan tercatat di Data Pesanan.
  Future<void> pesan(ProdukModel p) async {
    if (await wajibMasuk(context)) produkDipesan.value = (produk: p, jumlah: null, detail: null);
  }

  Widget kartu(ProdukModel p, double w, bool desk) => Container(
        width: w,
        height: _tinggiKartu(desk),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: garis),
          boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 8, offset: Offset(0, 3))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: desk ? 130 : 108,
            child: Stack(fit: StackFit.expand, children: [
              gambar(p.gambar),
              const DecoratedBox(
                  decoration: BoxDecoration(
                      gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [Color(0x880F172A), Colors.transparent]))),
              Positioned(left: 8, bottom: 8, child: LabelKartu(p)),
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
              padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.nama,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: gaya(desk ? 14 : 13, gelap, FontWeight.w800)),
                const SizedBox(height: 4),
                Text(p.spesifikasi, maxLines: 2, overflow: TextOverflow.ellipsis, style: gaya(11, abu)),
                const Spacer(),
                Text.rich(
                  TextSpan(
                      text: rupiah(p.harga),
                      style: gaya(desk ? 16 : 15, indigo, FontWeight.w900),
                      children: [TextSpan(text: ' /${p.satuan}', style: gaya(10, abu))]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                if (admin)
                  SizedBox(
                    height: 34,
                    child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      IconButton(
                          tooltip: 'Edit produk',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                          icon: const Icon(Icons.edit, size: 18, color: indigo),
                          onPressed: () => form(p)),
                      IconButton(
                          tooltip: 'Hapus produk',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                          icon: const Icon(Icons.delete, size: 18, color: Color(0xFFDC2626)),
                          onPressed: () => hapus(p)),
                    ]),
                  )
                else
                  SizedBox(
                  height: 34,
                  child: OutlinedButton(
                    onPressed: () => pesan(p),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: indigo,
                        side: const BorderSide(color: indigo, width: 1.4),
                        shape: const StadiumBorder(),
                        padding: EdgeInsets.zero),
                    child: Text('Pesan', style: gaya(12, indigo, FontWeight.w800)),
                  ),
                ),
              ]),
            ),
          ),
        ]),
      );

  // Kartu terakhir di tiap baris, seperti "Lihat Semua" di contoh.
  Widget kartuSemua(String kat, bool gelapBand, bool desk) {
    final warna = gelapBand ? Colors.white : indigo;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => setState(() => kategori = kat),
      child: Container(
        width: desk ? 140 : 116,
        height: _tinggiKartu(desk),
        decoration: kotak(
            gelapBand ? const Color(0x22FFFFFF) : Colors.white, gelapBand ? const Color(0x44FFFFFF) : garis, 14),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: warna, width: 1.5)),
            child: Icon(Icons.chevron_right, color: warna),
          ),
          const SizedBox(height: 10),
          Text('Lihat Semua', style: gaya(12, warna, FontWeight.w700)),
        ]),
      ),
    );
  }

  // Satu kategori: pita berwarna, judul, "Lihat Semua", dan baris kartu yang bisa digeser.
  Widget bagian(String kat, List<ProdukModel> list, int indeks, bool desk, {bool unggulan = false}) {
    final gelapBand = !unggulan && indeks.isEven;
    final lebarKartu = desk ? 200.0 : 156.0;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 22),
      decoration: gelapBand
          ? const BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [indigoTua, indigo]))
          : (unggulan ? const BoxDecoration(color: Color(0xFFFFFBEB)) : null),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1072),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                if (unggulan)
                  const Padding(padding: EdgeInsets.only(right: 6), child: Icon(Icons.star, color: kuning, size: 22))
                else ...[
                  Container(width: 4, height: 20, decoration: BoxDecoration(color: kuning, borderRadius: BorderRadius.circular(2))),
                  const SizedBox(width: 8),
                ],
                Expanded(
                    child: Text(kat,
                        style: gaya(desk ? 20 : 17, gelapBand ? Colors.white : indigoTua, FontWeight.w800))),
                if (!unggulan)
                  InkWell(
                    onTap: () => setState(() => kategori = kat),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Text('Lihat Semua', style: gaya(12, gelapBand ? kuningMuda : indigo, FontWeight.w700)),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 14),
            _BarisGeser(
              tinggi: _tinggiKartu(desk) + 12,
              anak: [for (final p in list) kartu(p, lebarKartu, desk)],
              akhir: unggulan ? null : kartuSemua(kat, gelapBand, desk),
            ),
          ]),
        ),
      ),
    );
  }

  // Tampilan daftar (grid) kalau sedang memilih kategori atau mencari.
  Widget grid(List<ProdukModel> list, bool desk) {
    final ket = kategori == 'Semua' ? '${list.length} produk' : '${list.length} produk - $kategori';
    return wadah(
      atas: 8,
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(ket, style: gaya(12, abu, FontWeight.w600)),
        const SizedBox(height: 12),
        if (list.isEmpty)
          Padding(
              padding: const EdgeInsets.all(32),
              child: Text('Produk tidak ditemukan.', textAlign: TextAlign.center, style: gaya(13, abu)))
        else
          LayoutBuilder(builder: (_, c) {
            final kolom = c.maxWidth >= 960 ? 5 : (c.maxWidth >= 720 ? 4 : (c.maxWidth >= 480 ? 3 : 2));
            final w = (c.maxWidth - 12 * (kolom - 1)) / kolom;
            return Wrap(spacing: 12, runSpacing: 12, children: [for (final p in list) kartu(p, w, desk)]);
          }),
      ]),
    );
  }

  Widget chip(String teks, bool aktif, VoidCallback aksi) => InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: aksi,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: kotak(aktif ? indigo : Colors.white, aktif ? indigo : garis, 20),
          child: Text(teks, style: gaya(12, aktif ? Colors.white : slate, FontWeight.w700)),
        ),
      );

  Widget geserBaris(List<Widget> isi) => ScrollConfiguration(
        behavior: _bisaDiseret(context),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final w in isi) Padding(padding: const EdgeInsets.only(right: 8), child: w),
          ]),
        ),
      );

  Widget kepala(List<String> kats, bool desk) => wadah(
        atas: desk ? 40 : 24,
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Katalog Produk & Jasa',
              textAlign: TextAlign.center, style: gaya(desk ? 26 : 22, indigoTua, FontWeight.w800)),
          const SizedBox(height: 6),
          Text('Geser ke samping untuk melihat produk lainnya.',
              textAlign: TextAlign.center, style: gaya(13, abu)),
          const SizedBox(height: 18),
          TextField(
            controller: cari,
            onChanged: (_) => setState(() {}),
            style: gaya(14, gelap),
            decoration: InputDecoration(
              hintText: 'Cari produk...',
              hintStyle: gaya(13, const Color(0xFF94A3B8)),
              prefixIcon: const Icon(Icons.search, color: abu),
              suffixIcon: cari.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close, size: 18, color: abu),
                      onPressed: () => setState(cari.clear)),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: garis)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: indigo, width: 1.6)),
            ),
          ),
          const SizedBox(height: 12),
          geserBaris([
            chip('Semua', kategori == 'Semua', () => setState(() => kategori = 'Semua')),
            for (final k in kats) chip(k, kategori == k, () => setState(() => kategori = k)),
          ]),
          if (admin) ...[
            const SizedBox(height: 14),
            Align(alignment: Alignment.centerRight, child: tombol('Tambah Produk', () => form(), ikon: Icons.add)),
          ],
        ]),
      );

  @override
  Widget build(BuildContext context) => FutureBuilder<List<ProdukModel>>(
        future: data,
        builder: (context, s) {
          if (s.hasError) return wadah(const Text('Server API belum jalan.', textAlign: TextAlign.center));
          if (!s.hasData) return wadah(const Center(child: CircularProgressIndicator()));
          final semua = s.data!;
          final desk = MediaQuery.sizeOf(context).width >= 860;
          final kats = <String>[for (final p in semua) p.kategori].toSet().toList();
          final modeBaris = kategori == 'Semua' && cari.text.trim().isEmpty;
          final unggulan = semua.where((p) => p.unggulan).toList()
            ..sort((a, b) {
              final c = a.unggulanPada.compareTo(b.unggulanPada);
              return c != 0 ? c : (int.tryParse(a.id) ?? 0).compareTo(int.tryParse(b.id) ?? 0);
            });
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            kepala(kats, desk),
            if (modeBaris) ...[
              if (unggulan.isNotEmpty) bagian('Produk Unggulan', unggulan, 0, desk, unggulan: true),
              for (var i = 0; i < kats.length; i++)
                bagian(kats[i], semua.where((p) => p.kategori == kats[i]).toList(), i, desk),
            ] else
              grid(saring(semua), desk),
            const SizedBox(height: 24),
          ]);
        },
      );
}

/// Baris kartu yang bisa digeser. Di laptop muncul tombol panah kiri/kanan.
class _BarisGeser extends StatefulWidget {
  const _BarisGeser({required this.tinggi, required this.anak, this.akhir});
  final double tinggi;
  final List<Widget> anak;
  final Widget? akhir;
  @override
  State<_BarisGeser> createState() => _BarisGeserState();
}

class _BarisGeserState extends State<_BarisGeser> {
  final c = ScrollController();
  var kiri = false, kanan = true;

  @override
  void initState() {
    super.initState();
    c.addListener(_cek);
    WidgetsBinding.instance.addPostFrameCallback((_) => _cek());
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  void _cek() {
    if (!mounted || !c.hasClients) return;
    final k = c.offset > 4;
    final r = c.offset < c.position.maxScrollExtent - 4;
    if (k != kiri || r != kanan) {
      setState(() {
        kiri = k;
        kanan = r;
      });
    }
  }

  void _geser(double arah) {
    final tujuan = (c.offset + arah * 320).clamp(0.0, c.position.maxScrollExtent).toDouble();
    c.animateTo(tujuan, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final lebar = MediaQuery.sizeOf(context).width >= 860;
    return SizedBox(
      height: widget.tinggi,
      child: Stack(children: [
        ScrollConfiguration(
          behavior: _bisaDiseret(context),
          child: ListView(
            controller: c,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
            children: [
              for (final a in widget.anak) Padding(padding: const EdgeInsets.only(right: 12), child: a),
              if (widget.akhir != null) widget.akhir!,
            ],
          ),
        ),
        if (lebar && kiri)
          Positioned(left: 6, top: 0, bottom: 0, child: Center(child: _Panah(Icons.chevron_left, () => _geser(-1)))),
        if (lebar && kanan)
          Positioned(right: 6, top: 0, bottom: 0, child: Center(child: _Panah(Icons.chevron_right, () => _geser(1)))),
      ]),
    );
  }
}

class _Panah extends StatelessWidget {
  const _Panah(this.ikon, this.aksi);
  final IconData ikon;
  final VoidCallback aksi;
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        elevation: 4,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: aksi,
          child: Padding(padding: const EdgeInsets.all(8), child: Icon(ikon, color: indigoTua)),
        ),
      );
}
