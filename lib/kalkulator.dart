import 'package:material_ui/material_ui.dart';
import 'api_service.dart';
import 'auth.dart';
import 'hero.dart';
import 'login_page.dart';
import 'produk_model.dart';
import 'tema.dart';

/// Pilihan dan harga diambil dari katalog, jadi ikut berubah kalau admin
/// menambah, mengedit, atau menghapus produk.
class Kalkulator extends StatefulWidget {
  const Kalkulator({super.key, required this.konsultasi});
  final VoidCallback konsultasi;
  @override
  State<Kalkulator> createState() => _KalkulatorState();
}

class _KalkulatorState extends State<Kalkulator> {
  static const kategori = ['Cetak Digital', 'Bengkel Las', 'Souvenir & Merch'];
  List<ProdukModel> daftar = [];
  ProdukModel? produk;
  var gagalMuat = false;
  final isiPanjang = TextEditingController(text: '1'), isiLebar = TextEditingController(text: '1');

  @override
  void initState() {
    super.initState();
    muat();
    ApiService.produkBerubah.addListener(muat);
  }

  @override
  void dispose() {
    ApiService.produkBerubah.removeListener(muat);
    isiPanjang.dispose();
    isiLebar.dispose();
    super.dispose();
  }

  Future<void> muat() async {
    try {
      final d = await ApiService.produk();
      if (!mounted) return;
      setState(() {
        // Tetap di produk yang sama; kalau sudah dihapus, pakai yang pertama.
        final cocok = d.where((p) => p.id == produk?.id);
        produk = cocok.isNotEmpty ? cocok.first : (d.isNotEmpty ? d.first : null);
        daftar = d;
        gagalMuat = false;
      });
    } catch (_) {
      if (mounted) setState(() => gagalMuat = true);
    }
  }

  // Cara hitung mengikuti satuan produk.
  String get satuan => (produk?.satuan ?? '').trim().toLowerCase();
  bool get pakaiLebar => ['meter', 'm', 'm2', 'm²'].contains(satuan);
  bool get pakaiPanjang => pakaiLebar || satuan == 'cm';

  double angkaDari(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0;
  double get banyak => angkaDari(isiPanjang) * (pakaiLebar ? angkaDari(isiLebar) : 1);
  double get total => (double.tryParse(produk?.harga ?? '') ?? 0) * banyak;

  // 3.0 -> "3", 4.5 -> "4.5"
  String rapi(double d) => d.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

  Widget angka(String judul, TextEditingController c) => label(judul, TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: gaya(14, Colors.white, FontWeight.w600),
        decoration: isian(''),
        onChanged: (_) => setState(() {}),
      ));

  // Membawa hasil hitungan ke form pesanan di atas.
  Future<void> pesan() async {
    final p = produk;
    if (p == null || banyak <= 0) return;
    final jumlah = rapi(banyak);
    final ukuran = pakaiLebar ? 'Ukuran ${isiPanjang.text.trim()} x ${isiLebar.text.trim()} m' : '';
    if (!await wajibMasuk(context)) return;
    produkDipesan.value = (produk: p, jumlah: jumlah, detail: ukuran);
  }

  // Pengunjung yang belum login: bertanya dulu lewat WhatsApp.
  void konsultasi() {
    final p = produk;
    if (p == null) return;
    final ukuran = pakaiLebar
        ? 'Ukuran: ${isiPanjang.text.trim()} x ${isiLebar.text.trim()} m'
        : 'Jumlah: ${isiPanjang.text.trim()} ${p.satuan}';
    bukaWa('Halo Bintang Utama, saya ingin konsultasi.\n'
        'Layanan: ${p.nama}\n'
        '$ukuran\n'
        'Estimasi biaya: ${rupiah(total)}');
  }

  @override
  Widget build(BuildContext context) {
    final lebar = MediaQuery.sizeOf(context).width >= 860;
    final input = [
      label('Pilih Layanan', DropdownButtonFormField<ProdukModel>(
        key: ObjectKey(produk),
        initialValue: produk,
        isExpanded: true,
        menuMaxHeight: 360,
        dropdownColor: gelap,
        style: gaya(13, Colors.white, FontWeight.w600),
        decoration: isian(''),
        hint: Text(gagalMuat ? 'Gagal memuat produk' : 'Memuat produk...',
            style: gaya(13, const Color(0xFF94A3B8))),
        items: [
          for (final k in kategori) ...[
            DropdownMenuItem<ProdukModel>(enabled: false, child: Text(k, style: gaya(12, kuningMuda, FontWeight.w800))),
            for (final p in daftar.where((p) => p.kategori == k))
              DropdownMenuItem(
                  value: p,
                  child: Text('${p.nama} (${rupiah(p.harga)}/${p.satuan})', overflow: TextOverflow.ellipsis)),
          ],
        ],
        onChanged: (v) => setState(() => produk = v),
      )),
      if (pakaiPanjang) ...[
        angka('Panjang ($satuan)', isiPanjang),
        if (pakaiLebar) angka('Lebar / Tinggi (meter)', isiLebar),
      ] else
        angka(produk == null ? 'Jumlah' : 'Jumlah (${produk!.satuan})', isiPanjang),
    ];
    return ColoredBox(
      color: indigo,
      child: wadah(
        lebar: 744,
        Container(
          padding: const EdgeInsets.all(32),
          decoration: kotak(const Color(0x1AFFFFFF), slate, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [
            Text('Kalkulator Estimasi Biaya Cepat',
                textAlign: TextAlign.center, style: gaya(26, kuningMuda, FontWeight.w800)),
            Text('Pilih produk atau jasa, lalu isi ukuran atau jumlahnya untuk melihat perkiraan biaya.',
                textAlign: TextAlign.center, style: gaya(12, const Color(0xFFCBD5E1))),
            if (lebar)
              Row(spacing: 20, children: [for (final w in input) Expanded(child: w)])
            else
              ...input,
            if (pakaiLebar)
              Text('Kalau harganya per meter panjang (bukan luas), biarkan Lebar = 1.',
                  style: gaya(11, const Color(0xFFCBD5E1))),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: kotak(gelap, slate, 16),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 16,
                children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('TOTAL PERKIRAAN BIAYA:', style: gaya(12, const Color(0xFF94A3B8), FontWeight.w700)),
                    Text(rupiah(total), style: gaya(30, const Color(0xFF34D399), FontWeight.w900)),
                  ]),
                  // Belum login: konsultasi. Pelanggan: pesan. Admin hanya menghitung.
                  if (!Sesi.masuk)
                    tombol('Konsultasi', konsultasi, latar: slate, warna: Colors.white)
                  else if (Sesi.kini?.admin != true)
                    tombol('Pesan Sekarang', pesan, latar: slate, warna: Colors.white),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
