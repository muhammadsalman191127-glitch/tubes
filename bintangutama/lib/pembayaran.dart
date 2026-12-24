import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'api_service.dart';
import 'auth.dart';
import 'jam_buka.dart';
import 'pesanan_model.dart';
import 'qris_dinamis.dart';
import 'tema.dart';

// =====================================================================
// DATA PEMBAYARAN TOKO.
// Sekarang diatur admin lewat menu akun > "Pengaturan Pembayaran" dan
// disimpan di MySQL. Nilai di bawah terisi otomatis dari server.
// Gambar QRIS statis tetap diletakkan di assets/images/qris.jpeg.
// =====================================================================
int persenDp = 50; // besar DP (persen dari total)
const gambarQris = 'assets/images/qris.jpeg';

// Teks isi QRIS statis toko (diawali 000201...). Kalau kosong, aplikasi
// memakai gambar QRIS statis di atas.
String qrisStatis = '';

// (nama bank, nomor rekening, atas nama) dan (nama dompet, nomor, atas nama)
List<(String, String, String)> daftarBank = [];
List<(String, String, String)> daftarDompet = [];

/// Satu baris rekening lengkap dengan id (dipakai halaman pengaturan admin).
class RekeningBayar {
  const RekeningBayar({
    required this.id,
    required this.jenis,
    required this.nama,
    required this.nomor,
    required this.atasNama,
  });
  final int id;
  final String jenis, nama, nomor, atasNama; // jenis: 'bank' atau 'ewallet'
}

List<RekeningBayar> semuaRekening = [];

/// Alamat server API (sama dengan aturan di config.dart).
String alamatApiBayar() {
  const dari = String.fromEnvironment('API');
  if (dari.isNotEmpty) return dari;
  final h = Uri.base.host;
  return h == 'localhost' || h == '127.0.0.1' ? 'http://localhost:8080' : Uri.base.origin;
}

/// Mengambil pengaturan pembayaran dari server dan mengisi variabel di atas.
Future<void> muatPengaturanBayar() async {
  final r = await http.get(
    Uri.parse('${alamatApiBayar()}/api/pengaturan-bayar'),
    headers: {if (Sesi.token != null) 'authorization': 'Bearer ${Sesi.token}'},
  );
  if (r.statusCode != 200) throw Exception('Gagal memuat pengaturan pembayaran (${r.statusCode})');
  final d = jsonDecode(r.body) as Map<String, dynamic>;
  persenDp = int.tryParse('${d['persen_dp']}') ?? 50;
  qrisStatis = '${d['qris_statis'] ?? ''}';
  final daftar = <RekeningBayar>[
    for (final e in (d['rekening'] as List? ?? []))
      RekeningBayar(
        id: int.tryParse('${e['id']}') ?? 0,
        jenis: '${e['jenis']}',
        nama: '${e['nama']}',
        nomor: '${e['nomor']}',
        atasNama: '${e['atas_nama']}',
      ),
  ];
  semuaRekening = daftar;
  daftarBank = [for (final x in daftar) if (x.jenis == 'bank') (x.nama, x.nomor, x.atasNama)];
  daftarDompet = [for (final x in daftar) if (x.jenis == 'ewallet') (x.nama, x.nomor, x.atasNama)];
}

const namaMetode = {
  'qris': 'QRIS',
  'bank': 'Transfer Bank',
  'ewallet': 'Dompet Digital',
  'tempat': 'Bayar di Tempat',
};

/// Status pesanan (pengerjaan produk). Kunci = nilai di database.
const labelStatus = {
  'Menunggu Konfirmasi': 'Menunggu',
  'Dikonfirmasi': 'Dikonfirmasi',
  'Sedang Dikerjakan': 'Diproses',
  'Selesai': 'Selesai',
};

const warnaStatusPesanan = {
  'Menunggu Konfirmasi': Color(0xFFD97706),
  'Dikonfirmasi': Color(0xFF7C3AED),
  'Sedang Dikerjakan': Color(0xFF2563EB),
  'Selesai': Color(0xFF059669),
};

/// Status pembayaran, terpisah dari status pesanan.
const labelBayar = {
  'Belum Bayar': 'Belum Bayar',
  'DP Diterima': 'DP Diterima',
  'Lunas': 'Lunas',
};

const warnaStatusBayar = {
  'Belum Bayar': Color(0xFF64748B),
  'DP Diterima': Color(0xFF0891B2),
  'Lunas': Color(0xFF0D9488),
};

/// Contoh: "QRIS - DP 50%". Kosong kalau pelanggan belum memilih cara bayar.
String ringkasBayar(PesananModel p) {
  if (p.metodeBayar.isEmpty) return '';
  final tipe = p.tipeBayar == 'dp' ? 'DP $persenDp%' : 'Lunas';
  return 'Bayar: ${namaMetode[p.metodeBayar] ?? p.metodeBayar} - $tipe';
}

/// Jendela pembayaran untuk pelanggan. Menutup dengan true kalau pilihan terkirim.
class DialogBayar extends StatefulWidget {
  const DialogBayar(this.pesanan, {super.key});
  final PesananModel pesanan;
  @override
  State<DialogBayar> createState() => _DialogBayarState();
}

class _DialogBayarState extends State<DialogBayar> {
  var metode = 'qris', tipe = 'lunas', sibuk = false;
  String? galat;

  PesananModel get p => widget.pesanan;
  double get total => double.tryParse(p.total) ?? 0;
  double get bayar => tipe == 'dp' ? (total * persenDp / 100).roundToDouble() : total;

  @override
  void initState() {
    super.initState();
    // Ambil data rekening/QRIS/DP terbaru yang diatur admin.
    muatPengaturanBayar().then((_) {
      if (mounted) setState(() {});
    }).catchError((_) {});
  }

  Widget pilihan(String teks, bool aktif, VoidCallback aksi) => InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: aksi,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: kotak(aktif ? indigo : Colors.white, aktif ? indigo : garis, 20),
          child: Text(teks, style: gaya(12, aktif ? Colors.white : slate, FontWeight.w700)),
        ),
      );

  void salin(String teks) {
    Clipboard.setData(ClipboardData(text: teks));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Disalin: $teks')));
  }

  Widget kosongBayar(String teks) => Container(
        padding: const EdgeInsets.all(12),
        decoration: kotak(latar),
        child: Text(teks, style: gaya(12, abu)),
      );

  Widget barisRekening(String nama, String nomor, String atasNama) => Container(
        padding: const EdgeInsets.all(12),
        decoration: kotak(latar),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nama, style: gaya(12, abu, FontWeight.w700)),
              SelectableText(nomor, style: gaya(16, gelap, FontWeight.w800)),
              Text('a.n. $atasNama', style: gaya(11, abu)),
            ]),
          ),
          tombol('Salin', () => salin(nomor), ikon: Icons.copy, latar: garis, warna: slate),
        ]),
      );

  Widget petunjukMetode() {
    switch (metode) {
      case 'qris':
        final dinamis = bangunQrisDinamis(qrisStatis, bayar);
        if (dinamis != null) {
          return Column(spacing: 10, children: [
            Container(
              padding: const EdgeInsets.all(10),
              color: Colors.white,
              child: QrImageView(data: dinamis, size: 220, backgroundColor: Colors.white),
            ),
            Text('Nominal ${rupiah(bayar)} sudah terisi otomatis saat di-scan.',
                textAlign: TextAlign.center, style: gaya(12, slate, FontWeight.w700)),
            tombol('Salin nominal', () => salin('${bayar.round()}'), ikon: Icons.copy, latar: garis, warna: slate),
            Text('Scan dengan DANA, OVO, GoPay, atau aplikasi bank. Jika nominal tidak muncul, ketik sesuai jumlah di atas.',
                textAlign: TextAlign.center, style: gaya(11, abu)),
          ]);
        }
        return Column(spacing: 10, children: [
          Image.asset(gambarQris,
              width: 220,
              errorBuilder: (_, _, _) => Container(
                  width: 220,
                  height: 120,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(12),
                  decoration: kotak(),
                  child: Text('Gambar QRIS belum dipasang.\nTaruh file qris.png di assets/images/',
                      textAlign: TextAlign.center, style: gaya(11, abu)))),
          tombol('Salin nominal', () => salin('${bayar.round()}'), ikon: Icons.copy, latar: garis, warna: slate),
          Text('Scan dengan aplikasi bank atau dompet digital apa pun, lalu ketik nominal sesuai jumlah di atas.',
              textAlign: TextAlign.center, style: gaya(12, abu)),
        ]);
      case 'bank':
        if (daftarBank.isEmpty) return kosongBayar('Belum ada rekening bank. Silakan hubungi admin.');
        return Column(spacing: 8, children: [
          for (final b in daftarBank) barisRekening(b.$1, b.$2, b.$3),
        ]);
      case 'ewallet':
        if (daftarDompet.isEmpty) return kosongBayar('Belum ada dompet digital. Silakan hubungi admin.');
        return Column(spacing: 8, children: [
          for (final d in daftarDompet) barisRekening(d.$1, d.$2, d.$3),
        ]);
      default:
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: kotak(latar),
          child: Text(
              'Bayar langsung di toko saat mengambil pesanan.\nKuday Parit 4, Bangka Belitung.\n$jadwalToko',
              style: gaya(12, slate)),
        );
    }
  }

  Future<void> kirim() async {
    setState(() {
      sibuk = true;
      galat = null;
    });
    try {
      await ApiService.bayar(p.id, metode, tipe);
      final jenis = tipe == 'dp' ? 'DP $persenDp% (${rupiah(bayar)})' : 'Lunas (${rupiah(bayar)})';
      final penutup = metode == 'tempat'
          ? 'Saya akan membayar di tempat saat mengambil pesanan.'
          : 'Bukti pembayaran saya lampirkan di chat ini.';
      final pesan = 'Halo Admin Percetakan Bintang Utama, saya ingin konfirmasi pembayaran:\n\n'
          '*Pesanan:* #${p.id} - ${p.produk}\n*Nama:* ${p.nama}\n'
          '*Metode:* ${namaMetode[metode]}\n*Pembayaran:* $jenis\n'
          '*Total pesanan:* ${rupiah(total)}\n\n$penutup';
      if (mounted) Navigator.of(context).pop(true);
      await bukaWa(pesan);
    } catch (e) {
      if (mounted) {
        final s = '$e';
        setState(() {
          sibuk = false;
          galat = s.startsWith('Exception: ') ? s.substring(11) : 'Gagal mengirim. Cek koneksi ke server.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Pembayaran Pesanan #${p.id}'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
              Text(p.produk, style: gaya(13, indigo, FontWeight.w600)),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: kotak(const Color(0xFFEEF2FF), const Color(0xFFC7D2FE)),
                child: Column(children: [
                  Text('Total pesanan ${rupiah(total)}', style: gaya(12, abu, FontWeight.w600)),
                  Text('Bayar sekarang', style: gaya(11, abu)),
                  Text(rupiah(bayar), style: gaya(28, indigoTua, FontWeight.w800)),
                ]),
              ),
              Wrap(spacing: 8, runSpacing: 8, children: [
                pilihan('Lunas', tipe == 'lunas', () => setState(() => tipe = 'lunas')),
                pilihan('DP $persenDp%', tipe == 'dp', () => setState(() => tipe = 'dp')),
              ]),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final e in namaMetode.entries)
                  pilihan(e.value, metode == e.key, () => setState(() => metode = e.key)),
              ]),
              petunjukMetode(),
              if (galat != null) Text(galat!, style: gaya(12, const Color(0xFFDC2626), FontWeight.w600)),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: sibuk ? null : () => Navigator.of(context).pop(false), child: const Text('Batal')),
          FilledButton(
            onPressed: sibuk || total <= 0 ? null : kirim,
            child: Text(sibuk
                ? 'Memproses...'
                : (metode == 'tempat' ? 'Konfirmasi ke WhatsApp' : 'Kirim Bukti Bayar via WhatsApp')),
          ),
        ],
      );
}
