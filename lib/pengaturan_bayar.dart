import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'auth.dart';
import 'pembayaran.dart';
import 'tema.dart';

/// Halaman admin: kelola rekening bank, dompet digital, teks QRIS, dan besar DP.
class PengaturanBayarPage extends StatefulWidget {
  const PengaturanBayarPage({super.key});
  @override
  State<PengaturanBayarPage> createState() => _PengaturanBayarState();
}

class _PengaturanBayarState extends State<PengaturanBayarPage> {
  final dp = TextEditingController(), qris = TextEditingController();
  var memuat = true, sibuk = false;
  String? galat;

  @override
  void initState() {
    super.initState();
    muatAwal();
  }

  @override
  void dispose() {
    dp.dispose();
    qris.dispose();
    super.dispose();
  }

  Future<void> muatAwal() async {
    try {
      await muatPengaturanBayar();
      if (!mounted) return;
      setState(() {
        dp.text = '$persenDp';
        qris.text = qrisStatis;
        memuat = false;
        galat = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        memuat = false;
        galat = 'Tidak bisa memuat pengaturan. Pastikan server berjalan dan Anda masuk sebagai admin.';
      });
    }
  }

  /// Memuat ulang daftar rekening tanpa menimpa isian DP dan QRIS yang sedang diketik.
  Future<void> muatDaftar() async {
    try {
      await muatPengaturanBayar();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Map<String, String> get _header => {
        'content-type': 'application/json',
        if (Sesi.token != null) 'authorization': 'Bearer ${Sesi.token}',
      };

  Future<void> _kirim(String metode, String rute, Map<String, Object?> data) async {
    final uri = Uri.parse('${alamatApiBayar()}/api/pengaturan-bayar$rute');
    final isi = jsonEncode(data);
    final r = metode == 'PUT'
        ? await http.put(uri, headers: _header, body: isi)
        : await http.post(uri, headers: _header, body: isi);
    if (r.statusCode != 200) {
      var pesan = 'Gagal menyimpan (${r.statusCode})';
      try {
        final d = jsonDecode(r.body);
        if (d is Map && d['pesan'] != null) pesan = '${d['pesan']}';
      } catch (_) {}
      throw Exception(pesan);
    }
  }

  String _pesan(Object e) {
    final s = '$e';
    return s.startsWith('Exception: ') ? s.substring(11) : 'Tidak bisa terhubung ke server.';
  }

  void info(String teks) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(teks)));
  }

  Future<void> simpanUmum() async {
    final p = int.tryParse(dp.text.trim());
    if (p == null || p < 1 || p > 99) return info('Besar DP harus berupa angka 1 sampai 99.');
    setState(() => sibuk = true);
    try {
      await _kirim('PUT', '', {'persen_dp': p, 'qris_statis': qris.text.trim()});
      await muatPengaturanBayar();
      if (!mounted) return;
      setState(() => sibuk = false);
      info('Pengaturan umum tersimpan.');
    } catch (e) {
      if (!mounted) return;
      setState(() => sibuk = false);
      info(_pesan(e));
    }
  }

  Future<void> formRekening(String jenis, [RekeningBayar? lama]) async {
    final nama = TextEditingController(text: lama?.nama);
    final nomor = TextEditingController(text: lama?.nomor);
    final atas = TextEditingController(text: lama?.atasNama);
    final bank = jenis == 'bank';
    String? galatForm;
    var menyimpan = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (_, setD) => AlertDialog(
          title: Text(lama == null
              ? (bank ? 'Tambah Rekening Bank' : 'Tambah Dompet Digital')
              : (bank ? 'Edit Rekening Bank' : 'Edit Dompet Digital')),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 6),
              child: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
                TextField(
                    controller: nama,
                    decoration: InputDecoration(
                        border: const OutlineInputBorder(),
                        labelText: bank ? 'Nama bank (contoh: BRI, BSI)' : 'Nama dompet (contoh: DANA)')),
                TextField(
                    controller: nomor,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Nomor')),
                TextField(
                    controller: atas,
                    decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Atas nama')),
                if (galatForm != null)
                  Text(galatForm!, style: gaya(12, const Color(0xFFDC2626), FontWeight.w600)),
              ]),
            ),
          ),
          actions: [
            TextButton(
                onPressed: menyimpan ? null : () => Navigator.of(dialogCtx).pop(false),
                child: const Text('Batal')),
            FilledButton(
              onPressed: menyimpan
                  ? null
                  : () async {
                      setD(() {
                        menyimpan = true;
                        galatForm = null;
                      });
                      try {
                        final data = <String, Object?>{
                          'nama': nama.text,
                          'nomor': nomor.text,
                          'atas_nama': atas.text,
                        };
                        if (lama == null) {
                          await _kirim('POST', '/rekening', {...data, 'jenis': jenis});
                        } else {
                          await _kirim('PUT', '/rekening', {...data, 'id': lama.id});
                        }
                        if (dialogCtx.mounted) Navigator.of(dialogCtx).pop(true);
                      } catch (e) {
                        setD(() {
                          menyimpan = false;
                          galatForm = _pesan(e);
                        });
                      }
                    },
              child: Text(menyimpan ? 'Menyimpan...' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      await muatDaftar();
      info(lama == null ? 'Berhasil ditambahkan.' : 'Perubahan tersimpan.');
    }
  }

  Future<void> hapus(RekeningBayar r) async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Hapus data ini?'),
        content: Text('${r.nama} - ${r.nomor} akan hilang dari pilihan pembayaran pelanggan.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogCtx).pop(false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.of(dialogCtx).pop(true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ya != true) return;
    try {
      await _kirim('POST', '/rekening/hapus', {'id': r.id});
      await muatDaftar();
      info('Berhasil dihapus.');
    } catch (e) {
      info(_pesan(e));
    }
  }

  Widget kartu(String judul, Widget isi, {Widget? aksi}) => Container(
        padding: const EdgeInsets.all(20),
        decoration: kotak(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          Row(children: [
            Expanded(child: Text(judul, style: gaya(15, indigoTua, FontWeight.w700))),
            if (aksi != null) aksi,
          ]),
          isi,
        ]),
      );

  Widget daftarRekening(String jenis) {
    final list = semuaRekening.where((r) => r.jenis == jenis).toList();
    if (list.isEmpty) return Text('Belum ada data. Klik Tambah.', style: gaya(12, abu));
    return Column(spacing: 8, children: [
      for (final r in list)
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          decoration: kotak(latar),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.nama, style: gaya(12, abu, FontWeight.w700)),
                SelectableText(r.nomor, style: gaya(15, gelap, FontWeight.w800)),
                Text('a.n. ${r.atasNama}', style: gaya(11, abu)),
              ]),
            ),
            IconButton(
                tooltip: 'Edit',
                icon: const Icon(Icons.edit, size: 18),
                onPressed: () => formRekening(jenis, r)),
            IconButton(
                tooltip: 'Hapus',
                icon: const Icon(Icons.delete_outline, size: 20, color: Color(0xFFDC2626)),
                onPressed: () => hapus(r)),
          ]),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: latar,
        appBar: AppBar(
          title: const Text('Pengaturan Pembayaran'),
          backgroundColor: indigo,
          foregroundColor: Colors.white,
        ),
        body: memuat
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
                        if (galat != null) Text(galat!, style: gaya(12, const Color(0xFFDC2626), FontWeight.w600)),
                        kartu(
                          'Pengaturan Umum',
                          Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                            TextField(
                                controller: dp,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                    border: OutlineInputBorder(),
                                    labelText: 'Besar DP (%)',
                                    helperText: 'Angka 1 sampai 99')),
                            TextField(
                                controller: qris,
                                minLines: 3,
                                maxLines: 5,
                                decoration: const InputDecoration(
                                    border: OutlineInputBorder(),
                                    labelText: 'Teks QRIS statis',
                                    helperText:
                                        'Hasil scan gambar QRIS toko, diawali 000201. Kosongkan untuk memakai gambar qris.jpeg.')),
                            Align(
                              alignment: Alignment.centerRight,
                              child: tombol(sibuk ? 'Menyimpan...' : 'Simpan', sibuk ? () {} : simpanUmum,
                                  ikon: Icons.save),
                            ),
                          ]),
                        ),
                        kartu('Rekening Bank', daftarRekening('bank'),
                            aksi: tombol('Tambah', () => formRekening('bank'), ikon: Icons.add)),
                        kartu('Dompet Digital', daftarRekening('ewallet'),
                            aksi: tombol('Tambah', () => formRekening('ewallet'), ikon: Icons.add)),
                      ]),
                    ),
                  ),
                ),
              ),
      );
}
