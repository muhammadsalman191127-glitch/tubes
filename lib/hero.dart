import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'api_service.dart';
import 'auth.dart';
import 'foto.dart';
import 'login_page.dart';
import 'produk_model.dart';
import 'tema.dart';

/// Diisi tombol "Pesan" di katalog atau kalkulator supaya form terisi.
final produkDipesan = ValueNotifier<({ProdukModel produk, String? jumlah, String? detail})?>(null);

class HeroSection extends StatefulWidget {
  const HeroSection({super.key, required this.lihatKatalog});
  final VoidCallback lihatKatalog;
  @override
  State<HeroSection> createState() => _HeroState();
}

class _HeroState extends State<HeroSection> {
  // Pelanggan yang sudah login: nama & WhatsApp terisi otomatis (tetap bisa diubah).
  final nama = TextEditingController();
  final wa = TextEditingController(text: Sesi.kini?.pelanggan == true ? Sesi.kini!.whatsapp : null);
  final jumlah = TextEditingController(text: '1'), detail = TextEditingController();
  static const kategori = ['Cetak Digital', 'Bengkel Las', 'Souvenir & Merch'];
  List<ProdukModel> daftar = [];
  ProdukModel? produk;
  var gagalMuat = false;
  final kunciForm = GlobalKey();
  // Desain pelanggan (opsional): JPG, PNG, PDF (maks. 5 MB) atau CorelDRAW CDR/CDT/CMX (maks. 25 MB).
  Uint8List? desain;
  String? namaDesain;
  bool get desainPdf => desain != null && desain!.length > 4 && desain![0] == 0x25 && desain![1] == 0x50;
  bool get desainGambar =>
      desain != null &&
      desain!.length > 4 &&
      ((desain![0] == 0xFF && desain![1] == 0xD8) || (desain![0] == 0x89 && desain![1] == 0x50));

  @override
  void initState() {
    super.initState();
    muatProduk();
    produkDipesan.addListener(pilihDariKatalog);
    ApiService.produkBerubah.addListener(muatProduk);
  }

  @override
  void dispose() {
    produkDipesan.removeListener(pilihDariKatalog);
    ApiService.produkBerubah.removeListener(muatProduk);
    super.dispose();
  }

  // Cari produk di daftar berdasarkan id (null kalau tidak ada).
  ProdukModel? cari(List<ProdukModel> d, String? id) {
    for (final p in d) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> pilihDariKatalog() async {
    final dipesan = produkDipesan.value;
    if (dipesan == null) return;
    produkDipesan.value = null; // supaya produk yang sama bisa dipilih lagi
    await muatProduk(); // ambil daftar terbaru (harga atau produk baru)
    if (!mounted) return;
    setState(() {
      produk = cari(daftar, dipesan.produk.id);
      if (dipesan.jumlah != null) jumlah.text = dipesan.jumlah!;
      if (dipesan.detail != null) detail.text = dipesan.detail!;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = kunciForm.currentContext;
      if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 500));
    });
  }

  // Isi pilihan produk diambil dari database, sama seperti katalog.
  Future<void> muatProduk() async {
    try {
      final d = await ApiService.produk();
      if (mounted) {
        setState(() {
          daftar = d;
          produk = cari(d, produk?.id); // pilihan harus menunjuk ke daftar yang baru
          gagalMuat = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => gagalMuat = true);
    }
  }

  double get banyak => double.tryParse(jumlah.text.trim().replaceAll(',', '.')) ?? 0;
  double get estimasi => (double.tryParse(produk?.harga ?? '') ?? 0) * banyak;

  Widget input(TextEditingController c, String petunjuk, [int baris = 1]) =>
      TextField(controller: c, maxLines: baris, style: gaya(13, Colors.white), decoration: isian(petunjuk));

  void info(String teks) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(teks)));

  // Nomor HP Indonesia: diawali 08, 628, atau +628, total 10-13 digit (versi 08).
  String get nomorWa => wa.text.replaceAll(RegExp(r'[\s-]'), '');
  bool get waValid => RegExp(r'^(\+62|62|0)8\d{8,11}$').hasMatch(nomorWa);

  Future<void> pilihBerkas() async {
    final b = await pilihDesain();
    if (b == null || !mounted) return;
    final nama = b.nama.toLowerCase();
    if (!RegExp(r'\.(jpe?g|png|pdf|cdr|cdt|cmx)$').hasMatch(nama)) {
      return info('Desain harus JPG, PNG, PDF, CDR, CDT, atau CMX.');
    }
    final corel = RegExp(r'\.(cdr|cdt|cmx)$').hasMatch(nama);
    if (b.isi.length > (corel ? 25 : 5) * 1024 * 1024) {
      return info('Ukuran desain maksimal ${corel ? 25 : 5} MB.');
    }
    setState(() {
      desain = b.isi;
      namaDesain = b.nama;
    });
  }

  Future<void> kirim() async {
    if (nama.text.trim().isEmpty || wa.text.trim().isEmpty) return info('Nama dan Nomor WhatsApp wajib diisi!');
    if (!waValid) return info('Nomor WhatsApp tidak valid. Contoh: 081234567890');
    final p = produk;
    if (p == null) return info('Pilih produk atau jasa dulu!');
    if (banyak <= 0) return info('Jumlah harus lebih dari 0!');
    // Memesan butuh akun: kalau belum login, tampilkan halaman login dulu.
    if (!await wajibMasuk(context)) return;
    if (!mounted) return;
    final harga = estimasi;
    final banyaknya = '${jumlah.text.trim()} ${p.satuan}';
    final catatan = detail.text.trim();
    try {
      await ApiService.tambah({'nama': nama.text.trim(), 'wa': nomorWa, 'produk': p.nama,
        'detail': 'Jumlah: $banyaknya${catatan.isEmpty ? '' : '. $catatan'}', 'total': harga,
        if (desain != null) ...{'desain': base64Encode(desain!), 'desain_nama': namaDesain ?? ''}});
      await bukaWa('Halo Admin Percetakan Bintang Utama (Kuday Parit 4), saya ingin memesan:\n\n'
          '*Nama:* ${nama.text.trim()}\n*Kategori:* ${p.kategori}\n*Produk:* ${p.nama}\n'
          '*Jumlah:* $banyaknya\n*Detail:* ${catatan.isEmpty ? '-' : catatan}\n'
          '*Estimasi Harga:* ${rupiah(harga)}\n'
          '${desain != null ? '*Desain:* sudah diunggah (lihat di Data Pesanan)\n' : ''}'
          '\nMohon konfirmasinya, terima kasih.');
      if (mounted) {
        setState(() {
          desain = null;
          namaDesain = null;
        });
        info('Pesanan terkirim! Tunggu konfirmasi admin di WhatsApp. '
            'Setelah dikonfirmasi, bayar lewat menu Data Pesanan.');
      }
    } catch (e) {
      // Pesan dari server (mis. format desain salah) ditampilkan apa adanya.
      final s = '$e';
      if (mounted) info(s.startsWith('Exception: ') ? s.substring(11) : 'Gagal mengirim. Cek server API.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final lebar = MediaQuery.sizeOf(context).width >= 860;
    final teks = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: kotak(const Color(0x804338CA), const Color(0xFF6366F1), 20),
        child: Text('KUDAY PARIT 4, BANGKA BELITUNG', style: gaya(11, kuningMuda, FontWeight.w700)),
      ),
      const SizedBox(height: 24),
      Text('Pusat Cetak Digital &\nBengkel Las Profesional',
          style: gaya(lebar ? 40 : 30, Colors.white, FontWeight.w800).copyWith(height: 1.1)),
      const SizedBox(height: 16),
      Text('Mengerjakan pembuatan spanduk, baliho, neon box, nota, stiker, hingga konstruksi besi teralis, '
          'pagar, dan kanopi berkualitas dengan pengerjaan cepat dan harga bersahabat.',
          style: gaya(14, const Color(0xFFCBD5E1)).copyWith(height: 1.6)),
      const SizedBox(height: 32),
      tombol('Lihat Katalog', widget.lihatKatalog, ikon: Icons.grid_view),
    ]);
    final form = Container(
      key: kunciForm,
      padding: const EdgeInsets.all(20),
      decoration: kotak(const Color(0x1AFFFFFF), const Color(0x33FFFFFF), 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
        Row(spacing: 8, children: [
          const Icon(Icons.send, color: kuningMuda, size: 18),
          Flexible(child: Text('Pesan Cepat via WhatsApp', style: gaya(16, kuningMuda, FontWeight.w700))),
        ]),
        label('Nama Pemesan / Instansi', input(nama, 'Contoh: Toko Berkah')),
        label(
            'Nomor WhatsApp',
            TextField(
              controller: wa,
              keyboardType: TextInputType.phone,
              // Huruf tidak bisa diketik.
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s-]'))],
              style: gaya(13, Colors.white),
              decoration: isian('0812...'),
            )),
        label('Pilih Produk / Jasa', DropdownButtonFormField<ProdukModel>(
          key: ObjectKey(produk), // gambar ulang saat dipilih dari katalog
          initialValue: produk,
          isExpanded: true,
          menuMaxHeight: 360,
          dropdownColor: gelap,
          style: gaya(13, Colors.white),
          decoration: isian(''),
          hint: Text(gagalMuat ? 'Gagal memuat produk' : 'Pilih produk atau jasa',
              style: gaya(13, const Color(0xFF94A3B8))),
          items: [
            for (final k in kategori) ...[
              // Judul kategori, tidak bisa dipilih.
              DropdownMenuItem<ProdukModel>(enabled: false, child: Text(k, style: gaya(12, kuningMuda, FontWeight.w800))),
              for (final p in daftar.where((p) => p.kategori == k))
                DropdownMenuItem(value: p, child: Text(p.nama, overflow: TextOverflow.ellipsis)),
            ],
          ],
          onChanged: (v) => setState(() => produk = v),
        )),
        dua(
          lebar,
          label(
              produk == null ? 'Jumlah' : 'Jumlah (${produk!.satuan})',
              TextField(
                controller: jumlah,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: gaya(13, Colors.white),
                // Satuan di dalam kotak mengikuti produk yang dipilih.
                decoration: isian('1').copyWith(
                    suffixIcon: Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Center(
                            widthFactor: 1,
                            child: Text(produk?.satuan ?? '', style: gaya(13, kuningMuda, FontWeight.w700))))),
                onChanged: (_) => setState(() {}),
              )),
          label(
              'Estimasi Harga',
              InputDecorator(
                decoration: isian(''),
                child: Text(produk == null ? '-' : rupiah(estimasi),
                    style: gaya(13, Colors.white, FontWeight.w700)),
              )),
          14,
        ),
        label('Detail Spesifikasi / Ukuran',
            input(detail, 'Tuliskan ukuran panjang x lebar atau bahan yang diinginkan...', 2)),
        label(
            'Unggah Desain (opsional)',
            Row(spacing: 12, children: [
              tombol(desain == null ? 'Pilih File' : 'Ganti File', pilihBerkas,
                  ikon: Icons.attach_file, latar: slate, warna: Colors.white),
              if (desain != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: desainGambar
                        ? Image.memory(desain!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.image))
                        : ColoredBox(
                            color: Colors.white,
                            child: Icon(desainPdf ? Icons.picture_as_pdf : Icons.draw,
                                color: desainPdf ? const Color(0xFFDC2626) : const Color(0xFF059669))),
                  ),
                ),
                Expanded(
                    child: Text(namaDesain ?? '',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: gaya(12, const Color(0xFFCBD5E1)))),
                IconButton(
                    tooltip: 'Hapus file',
                    icon: const Icon(Icons.close, color: Colors.white, size: 18),
                    onPressed: () => setState(() {
                          desain = null;
                          namaDesain = null;
                        })),
              ] else
                Expanded(child: Text('JPG, PNG, PDF (maks. 5 MB), CDR, CDT, CMX (maks. 25 MB)', style: gaya(11, const Color(0xFF94A3B8)))),
            ])),
        tombol('Kirim Data & Lanjutkan ke WhatsApp', kirim),
      ]),
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [indigoTua, indigo, gelap])),
      // Admin penerima pesanan, jadi form pesan cepat tidak ditampilkan untuknya.
      child: wadah(Sesi.kini?.admin == true ? teks : dua(lebar, teks, form)),
    );
  }
}
