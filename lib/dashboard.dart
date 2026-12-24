import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api_service.dart';
import 'cari.dart';
import 'config.dart';
import 'edit_pesanan.dart';
import 'pembayaran.dart';
import 'pesanan_model.dart';
import 'tema.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, required this.kembali});
  final VoidCallback kembali;
  @override
  State<DashboardPage> createState() => _DashboardState();
}

class _DashboardState extends State<DashboardPage> {
  var data = ApiService.pesanan();
  final pencarian = TextEditingController();
  static const status = labelStatus;

  @override
  void dispose() {
    pencarian.dispose();
    super.dispose();
  }

  void muatUlang() {
    if (mounted) {
      setState(() {
        data = ApiService.pesanan();
      });
    }
  }

  Future<void> edit(PesananModel p) async {
    final tersimpan = await showDialog<bool>(
        context: context, barrierDismissible: false, builder: (_) => EditPesanan(p));
    if (tersimpan == true) muatUlang();
  }

  Future<void> hapus(PesananModel p) async {
    if (await hapusPesanan(context, p)) muatUlang();
  }

  // Pratinjau desain di dalam aplikasi, dengan tombol Kembali. PDF dan file Corel dibuka/diunduh lewat tombol.
  void lihatDesain(PesananModel p) {
    final alamat = Uri.parse('$alamatServer/${p.desain}');
    final gambarBiasa = RegExp(r'\.(jpg|png)$').hasMatch(p.desain);
    final jenisFile = p.desain.split('.').last.toUpperCase();
    showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720, maxHeight: 640),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
              child: Row(children: [
                Expanded(
                    child: Text('Desain: ${p.produk} - ${p.nama}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: gaya(14, indigoTua, FontWeight.w700))),
                IconButton(tooltip: 'Tutup', icon: const Icon(Icons.close), onPressed: () => Navigator.of(c).pop()),
              ]),
            ),
            Flexible(
              child: !gambarBiasa
                  ? SizedBox(
                      height: 200,
                      child: Center(
                          child: Column(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
                        Icon(jenisFile == 'PDF' ? Icons.picture_as_pdf : Icons.draw,
                            size: 48, color: jenisFile == 'PDF' ? const Color(0xFFDC2626) : const Color(0xFF059669)),
                        Text(
                            jenisFile == 'PDF'
                                ? 'File PDF. Klik "Buka / Unduh" untuk melihatnya.'
                                : 'File CorelDRAW (.$jenisFile). Klik "Buka / Unduh", lalu buka dengan CorelDRAW.',
                            textAlign: TextAlign.center,
                            style: gaya(12, abu)),
                      ])))
                  : InteractiveViewer(
                      child: Image.network(alamat.toString(),
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const SizedBox(
                              height: 200, child: Center(child: Text('Desain tidak bisa ditampilkan.'))))),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                tombol('Kembali', () => Navigator.of(c).pop(), ikon: Icons.arrow_back, latar: garis, warna: slate),
                const Spacer(),
                tombol('Buka / Unduh', () => launchUrl(alamat, mode: LaunchMode.externalApplication),
                    ikon: Icons.open_in_new),
              ]),
            ),
          ]),
        ),
      ),
    );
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

  Widget pesanan(PesananModel p) {
    final nomor = p.whatsapp.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^(62|0)'), '');
    return baris([
      Text(p.tanggal, style: gaya(11, abu)),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(p.nama, style: gaya(13, gelap, FontWeight.w700)),
        InkWell(
            onTap: () => launchUrl(Uri.parse('https://wa.me/62$nomor'), mode: LaunchMode.externalApplication),
            child: Text(p.whatsapp, style: gaya(11, const Color(0xFF059669), FontWeight.w700))),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(p.produk, style: gaya(13, indigo, FontWeight.w600)),
        Text(p.detail, style: gaya(11, abu)),
        if (p.metodeBayar.isNotEmpty)
          Text(ringkasBayar(p), style: gaya(11, const Color(0xFF7C3AED), FontWeight.w700)),
        if (p.desain.isNotEmpty)
          InkWell(
              onTap: () => lihatDesain(p),
              child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
                    const Icon(Icons.attach_file, size: 14, color: indigo),
                    Text('Lihat Desain', style: gaya(11, indigo, FontWeight.w700)),
                  ]))),
      ]),
      Text(rupiah(p.total), style: gaya(13, slate, FontWeight.w700)),
      DropdownButton<String>(
        value: status.containsKey(p.status) ? p.status : null,
        isExpanded: true,
        hint: Text(p.status),
        style: gaya(12, warnaStatusPesanan[p.status] ?? gelap, FontWeight.w700),
        items: [for (final e in status.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
        onChanged: (v) async {
          await ApiService.ubahStatus(p.id, v!);
          muatUlang();
        },
      ),
      DropdownButton<String>(
        value: labelBayar.containsKey(p.statusBayar) ? p.statusBayar : null,
        isExpanded: true,
        hint: Text(p.statusBayar),
        style: gaya(12, warnaStatusBayar[p.statusBayar] ?? gelap, FontWeight.w700),
        items: [for (final e in labelBayar.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
        onChanged: (v) async {
          await ApiService.ubahStatusBayar(p.id, v!);
          muatUlang();
        },
      ),
      Row(children: [
        IconButton(
            tooltip: 'Edit pesanan',
            icon: const Icon(Icons.edit, size: 18, color: indigo),
            onPressed: () => edit(p)),
        IconButton(
            tooltip: 'Hapus pesanan',
            icon: const Icon(Icons.delete, size: 18, color: Color(0xFFDC2626)),
            onPressed: () => hapus(p)),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        child: wadah(
          atas: 32,
          FutureBuilder<List<PesananModel>>(
            future: data,
            builder: (_, s) {
              if (s.hasError) return const Text('Server API belum jalan.');
              if (!s.hasData) return const Center(child: CircularProgressIndicator());
              final list = s.data!;
              final menunggu = list.where((p) => p.status == 'Menunggu Konfirmasi').length;
              final hasil = list.where((p) => cocok(pencarian.text, [p.nama, p.whatsapp, p.produk])).toList();
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Dashboard Pesanan', style: gaya(22, indigoTua, FontWeight.w700)),
                      Text('Pantau pesanan masuk secara real-time.', style: gaya(12, abu)),
                    ]),
                  ),
                  tombol('Kembali ke Beranda', widget.kembali, ikon: Icons.arrow_back, latar: garis, warna: slate),
                ]),
                dua(
                  MediaQuery.sizeOf(context).width >= 600,
                  statistik('TOTAL PESANAN MASUK', '${list.length} Order', indigo),
                  statistik('PERLU DIKONFIRMASI', '$menunggu Pesanan', const Color(0xFFD97706)),
                  20,
                ),
                kotakCari(pencarian, 'Cari nama pemesan, nomor WhatsApp, atau produk...', () => setState(() {})),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Container(
                    width: (MediaQuery.sizeOf(context).width - 32).clamp(1000.0, 1100.0),
                    clipBehavior: Clip.antiAlias,
                    decoration: kotak(),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text('Antrean Pesanan Klien', style: gaya(14, slate, FontWeight.w700))),
                      baris([
                        for (final t in ['WAKTU', 'PEMESAN & WHATSAPP', 'PRODUK & DETAIL', 'EST. HARGA', 'STATUS PESANAN', 'STATUS PEMBAYARAN', 'AKSI'])
                          Text(t, style: gaya(11, slate, FontWeight.w700)),
                      ], const Color(0xFFF1F5F9)),
                      if (list.isEmpty)
                        Padding(
                            padding: const EdgeInsets.all(22),
                            child: Text('Belum ada pesanan masuk.',
                                textAlign: TextAlign.center, style: gaya(12, const Color(0xFF94A3B8)))),
                      if (list.isNotEmpty && hasil.isEmpty)
                        Padding(
                            padding: const EdgeInsets.all(22),
                            child: Text('Pesanan tidak ditemukan.',
                                textAlign: TextAlign.center, style: gaya(12, abu))),
                      for (final p in hasil) pesanan(p),
                    ]),
                  ),
                ),
              ]);
            },
          ),
        ),
      );
}
