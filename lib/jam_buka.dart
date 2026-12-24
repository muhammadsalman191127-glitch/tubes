import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'tema.dart';

// Jam operasional toko (WIB). Ubah di sini kalau jamnya berganti.
const _jamBuka = 8 * 60; // 08.00
const _jamTutup = 17 * 60; // 17.00
const _hari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
const jadwalToko = 'Jam buka: Senin - Sabtu pukul 08.00 - 17.00 WIB, Minggu libur';

/// Status toko saat ini, dihitung dengan waktu WIB (UTC+7) walaupun jam perangkat
/// pengunjung berbeda zona.
class StatusToko {
  const StatusToko(this.buka, this.pesan);
  final bool buka;
  final String pesan;

  static StatusToko hitung([DateTime? sekarang]) {
    final w = (sekarang ?? DateTime.now()).toUtc().add(const Duration(hours: 7));
    final menit = w.hour * 60 + w.minute;
    final hariKerja = w.weekday <= 6; // Senin - Sabtu

    if (hariKerja && menit >= _jamBuka && menit < _jamTutup) {
      final sisa = _jamTutup - menit;
      final jam = sisa ~/ 60, mnt = sisa % 60;
      final teks = jam > 0 ? '$jam jam $mnt menit' : '$mnt menit';
      return StatusToko(true, 'Tutup hari ini pukul 17.00 WIB (sisa $teks)');
    }
    if (hariKerja && menit < _jamBuka) {
      return const StatusToko(false, 'Buka hari ini pukul 08.00 WIB');
    }
    // Sudah lewat jam tutup, atau hari Minggu: cari hari buka berikutnya.
    final besok = w.weekday % 7 + 1; // 1 = Senin ... 7 = Minggu
    final buka = besok == 7 ? 1 : besok; // Minggu libur, lompat ke Senin
    final label = buka == besok ? 'besok (${_hari[buka - 1]})' : _hari[buka - 1];
    return StatusToko(false, 'Buka kembali $label pukul 08.00 WIB');
  }
}

/// Bilah hitam di paling atas dengan tulisan berjalan: hijau kalau toko buka, merah kalau tutup.
class BilahJamBuka extends StatefulWidget {
  const BilahJamBuka({super.key});
  @override
  State<BilahJamBuka> createState() => _BilahJamBukaState();
}

class _BilahJamBukaState extends State<BilahJamBuka> with SingleTickerProviderStateMixin {
  // Satu putaran = tulisan bergeser sepanjang satu salinan teks, lalu mengulang mulus.
  late final _jalan = AnimationController(vsync: this, duration: const Duration(seconds: 20));
  Timer? _perbarui;
  var _status = StatusToko.hitung();

  @override
  void initState() {
    super.initState();
    _jalan.repeat();
    // Status diperiksa ulang tiap 20 detik supaya berganti tepat waktu.
    _perbarui = Timer.periodic(const Duration(seconds: 20), (_) {
      final baru = StatusToko.hitung();
      if (mounted && (baru.pesan != _status.pesan || baru.buka != _status.buka)) setState(() => _status = baru);
    });
  }

  @override
  void dispose() {
    _perbarui?.cancel();
    _jalan.dispose();
    super.dispose();
  }

  // Tulisan yang berjalan: salinan teks diulang sampai memenuhi lebar bilah.
  Widget tulisanBerjalan(String satuan, TextStyle gayaTeks, double kecepatan) => LayoutBuilder(builder: (_, c) {
        final ukur = TextPainter(
            text: TextSpan(text: satuan, style: gayaTeks), maxLines: 1, textDirection: TextDirection.ltr)
          ..layout();
        final lebarTeks = ukur.width;
        if (lebarTeks <= 0 || !c.maxWidth.isFinite) return const SizedBox.shrink();
        // Durasi satu putaran mengikuti panjang teks, supaya kecepatannya tetap (piksel per detik).
        final durasi = Duration(milliseconds: (lebarTeks / kecepatan * 1000).round());
        if (_jalan.duration != durasi) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _jalan.duration = durasi;
            _jalan.repeat();
          });
        }
        final salinan = (c.maxWidth / lebarTeks).ceil() + 2;
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.centerLeft,
            minWidth: 0,
            maxWidth: double.infinity,
            child: AnimatedBuilder(
              animation: _jalan,
              builder: (_, anak) => Transform.translate(offset: Offset(-_jalan.value * lebarTeks, 0), child: anak),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < salinan; i++) Text(satuan, maxLines: 1, softWrap: false, style: gayaTeks),
              ]),
            ),
          ),
        );
      });

  @override
  Widget build(BuildContext context) {
    final sempit = MediaQuery.sizeOf(context).width < 600;
    final tinggi = sempit ? 32.0 : 38.0;
    final huruf = sempit ? 12.0 : 14.0;
    final warna = _status.buka ? const Color(0xFF22C55E) : const Color(0xFFEF4444);
    final warnaTeks = _status.buka ? const Color(0xFF4ADE80) : const Color(0xFFF87171);
    final satuan = '${_status.pesan}     •     $jadwalToko     •     ';

    return Container(
      height: tinggi,
      color: Colors.black,
      child: Row(children: [
        // Penanda tetap di kiri: BUKA (hijau) atau TUTUP (merah).
        Container(
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(horizontal: sempit ? 10 : 16),
          color: warna,
          child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
            Icon(Icons.circle, size: sempit ? 8 : 10, color: Colors.white),
            Text(_status.buka ? 'BUKA' : 'TUTUP', style: gaya(huruf, Colors.white, FontWeight.w900).copyWith(fontStyle: FontStyle.italic)),
          ]),
        ),
        Expanded(child: tulisanBerjalan(satuan, gaya(huruf, warnaTeks, FontWeight.w700).copyWith(fontStyle: FontStyle.italic), sempit ? 45 : 60)),
      ]),
    );
  }
}
