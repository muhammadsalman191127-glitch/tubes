import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'api_service.dart';
import 'cari.dart';
import 'edit_pesanan.dart';
import 'pembayaran.dart';
import 'pesanan_model.dart';
import 'tema.dart';

/// Data pesanan untuk pelanggan: semua pesanan tanpa nomor WhatsApp dan harga,
/// tetapi hanya pesanan miliknya sendiri yang bisa dihapus. Status hanya dibaca (diubah oleh admin) dan diperbarui
/// otomatis setiap 10 detik.
class PesananSayaPage extends StatefulWidget {
  const PesananSayaPage({super.key, required this.kembali});
  final VoidCallback kembali;
  @override
  State<PesananSayaPage> createState() => _PesananSayaState();
}

class _PesananSayaState extends State<PesananSayaPage> {
  List<PesananModel>? data;
  var galat = false;
  final pencarian = TextEditingController();
  Timer? _timer;

  static const status = labelStatus;
  static const warnaStatus = warnaStatusPesanan;

  @override
  void initState() {
    super.initState();
    muat();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => muat());
  }

  @override
  void dispose() {
    _timer?.cancel();
    pencarian.dispose();
    super.dispose();
  }

  Future<void> muat() async {
    try {
      final d = await ApiService.pesananSaya();
      if (mounted) {
        setState(() {
          data = d;
          galat = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => galat = true);
    }
  }

  Future<void> bayar(PesananModel p) async {
    await showDialog<bool>(context: context, barrierDismissible: false, builder: (_) => DialogBayar(p));
    await muat();
  }

  Future<void> hapus(PesananModel p) async {
    await hapusPesanan(context, p);
    // Dimuat ulang juga kalau gagal: statusnya mungkin baru diubah admin.
    await muat();
  }

  Widget baris(List<Widget> sel, [Color warna = Colors.white]) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: warna, border: const Border(top: BorderSide(color: garis))),
        // Kolom terakhir (AKSI) dibuat sempit, kolom lain membagi sisa lebar.
        child: Row(spacing: 12, children: [
          for (final s in sel.take(sel.length - 1)) Expanded(child: s),
          SizedBox(width: 96, child: sel.last),
        ]),
      );

  Widget statistik(String judul, String nilai, Color warna) => Container(
        padding: const EdgeInsets.all(20),
        decoration: kotak(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(judul, style: gaya(11, const Color(0xFF94A3B8), FontWeight.w700)),
          Text(nilai, style: gaya(26, warna, FontWeight.w800)),
        ]),
      );

  Widget lencana(String s, {bool bayar = false}) {
    final warna = (bayar ? warnaStatusBayar : warnaStatus)[s] ?? abu;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: kotak(warna.withAlpha(30), warna, 20),
        child: Text((bayar ? labelBayar : status)[s] ?? s, style: gaya(12, warna, FontWeight.w700)),
      ),
    );
  }

  Widget pesanan(PesananModel p) => baris([
        Text(p.tanggal, style: gaya(11, abu)),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.nama, style: gaya(13, gelap, FontWeight.w700)),
          if (p.milik) Text('Pesanan Anda', style: gaya(10, const Color(0xFF059669), FontWeight.w700)),
        ]),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.produk, style: gaya(13, indigo, FontWeight.w600)),
          Text(p.detail, style: gaya(11, abu)),
          if (p.milik && (double.tryParse(p.total) ?? 0) > 0)
            Text('Total: ${rupiah(p.total)}', style: gaya(11, slate, FontWeight.w700)),
          if (p.milik && p.metodeBayar.isNotEmpty)
            Text(ringkasBayar(p), style: gaya(11, const Color(0xFF7C3AED), FontWeight.w700)),
        ]),
        // Status pesanan untuk semua orang; status pembayaran hanya untuk pemiliknya.
        Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
          Text('Pesanan', style: gaya(9, abu, FontWeight.w700)),
          lencana(p.status),
          if (p.milik) ...[
            Text('Pembayaran', style: gaya(9, abu, FontWeight.w700)),
            lencana(p.statusBayar, bayar: true),
          ],
        ]),
        // Bayar muncul setelah admin mengonfirmasi; hapus hanya selama pesanan masih menunggu.
        Align(
          alignment: Alignment.centerLeft,
          child: p.milik &&
                  (p.status == 'Dikonfirmasi' || p.status == 'Sedang Dikerjakan') &&
                  p.statusBayar == 'Belum Bayar'
              ? FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: kuning,
                      foregroundColor: indigoTua,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                  onPressed: () => bayar(p),
                  icon: const Icon(Icons.payments, size: 16),
                  label: const Text('Bayar', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)))
              : (p.milik && p.status == 'Menunggu Konfirmasi'
                  ? IconButton(
                      tooltip: 'Hapus pesanan',
                      icon: const Icon(Icons.delete, size: 18, color: Color(0xFFDC2626)),
                      onPressed: () => hapus(p))
                  : const SizedBox.shrink()),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    Widget isi;
    final list = data;
    if (list == null) {
      isi = galat
          ? const Text('Tidak bisa memuat pesanan. Pastikan server API berjalan.')
          : const Center(child: CircularProgressIndicator());
    } else {
      final menunggu = list.where((p) => p.status == 'Menunggu Konfirmasi').length;
      final hasil = list.where((p) => cocok(pencarian.text, [p.nama, p.produk, p.detail])).toList();
      isi = Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [
        dua(
          MediaQuery.sizeOf(context).width >= 600,
          statistik('TOTAL PESANAN', '${list.length} Order', indigo),
          statistik('MENUNGGU KONFIRMASI', '$menunggu Pesanan', const Color(0xFFD97706)),
          20,
        ),
        kotakCari(pencarian, 'Cari nama pemesan atau produk...', () => setState(() {})),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Container(
            width: (MediaQuery.sizeOf(context).width - 32).clamp(700.0, 1040.0),
            clipBehavior: Clip.antiAlias,
            decoration: kotak(),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Daftar Pesanan', style: gaya(14, slate, FontWeight.w700))),
              baris([
                for (final t in ['WAKTU', 'PEMESAN', 'PRODUK & DETAIL', 'STATUS PESANAN / PEMBAYARAN', 'AKSI'])
                  Text(t, style: gaya(11, slate, FontWeight.w700)),
              ], const Color(0xFFF1F5F9)),
              if (list.isEmpty)
                Padding(
                    padding: const EdgeInsets.all(22),
                    child: Text('Belum ada pesanan. Kirim pesanan lewat form "Pesan Cepat via WhatsApp" di beranda.',
                        textAlign: TextAlign.center, style: gaya(12, const Color(0xFF94A3B8)))),
              if (list.isNotEmpty && hasil.isEmpty)
                Padding(
                    padding: const EdgeInsets.all(22),
                    child: Text('Pesanan tidak ditemukan.', textAlign: TextAlign.center, style: gaya(12, abu))),
              for (final p in hasil) pesanan(p),
            ]),
          ),
        ),
      ]);
    }
    return SingleChildScrollView(
      child: wadah(
        atas: 32,
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Data Pesanan', style: gaya(22, indigoTua, FontWeight.w700)),
                Text('Status mengikuti pembaruan dari admin dan diperbarui otomatis. Tombol Bayar muncul setelah pesanan dikonfirmasi.', style: gaya(12, abu)),
              ]),
            ),
            tombol('Kembali ke Beranda', widget.kembali, ikon: Icons.arrow_back, latar: garis, warna: slate),
          ]),
          isi,
        ]),
      ),
    );
  }
}
