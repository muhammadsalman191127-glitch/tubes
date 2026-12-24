import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'auth.dart';
import 'config.dart';
import 'foto.dart';
import 'tema.dart';

/// Popup promo di beranda. Isinya diatur admin lewat menu akun > "Atur Popup Promo".
class Promo {
  const Promo({
    this.aktif = false,
    this.label = '',
    this.judul = '',
    this.teks = '',
    this.gambar = '',
    this.labelTombol = 'Lihat Katalog',
    this.tujuan = 'katalog',
    this.berlaku = '',
    this.diskon = '',
    this.berakhir,
  });

  final bool aktif;
  final String label, judul, teks, gambar, labelTombol, tujuan, berlaku, diskon;
  final int? berakhir; // waktu berakhir (epoch milidetik), null = tanpa batas waktu

  bool get sudahBerakhir => berakhir != null && DateTime.now().millisecondsSinceEpoch >= berakhir!;

  factory Promo.fromJson(Map<String, dynamic> j) {
    String s(String k) => j[k] == null ? '' : '${j[k]}';
    return Promo(
      aktif: '${j['aktif']}' == '1',
      label: s('label'),
      judul: s('judul'),
      teks: s('teks'),
      gambar: s('gambar'),
      labelTombol: s('label_tombol').isEmpty ? 'Lihat Katalog' : s('label_tombol'),
      tujuan: s('tujuan').isEmpty ? 'katalog' : s('tujuan'),
      berlaku: s('berlaku'),
      diskon: s('diskon'),
      berakhir: int.tryParse(s('berakhir')),
    );
  }
}

/// Mengambil popup dari server. Null kalau server tidak bisa dihubungi.
Future<Promo?> muatPromo() async {
  try {
    final r = await http.get(Uri.parse('$alamatServer/api/promo'));
    if (r.statusCode != 200) return null;
    return Promo.fromJson(jsonDecode(r.body) as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
}

Future<void> simpanPromo(Map<String, Object> data) async {
  final r = await http.put(Uri.parse('$alamatServer/api/promo'),
      headers: {
        'content-type': 'application/json',
        if (Sesi.token != null) 'authorization': 'Bearer ${Sesi.token}',
      },
      body: jsonEncode(data));
  if (r.statusCode == 200) return;
  var pesan = 'Gagal menyimpan (${r.statusCode})';
  try {
    pesan = '${jsonDecode(r.body)['pesan'] ?? pesan}';
  } catch (_) {}
  throw Exception(pesan);
}

/// Menampilkan popup. [aksi] dipanggil setelah tombol utama ditekan (popup sudah tertutup).
Future<void> tampilkanPromo(BuildContext context, Promo p,
        {required void Function(Promo) aksi, Uint8List? gambarMemori}) =>
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup',
      barrierColor: Colors.black.withAlpha(170),
      transitionDuration: const Duration(milliseconds: 380),
      pageBuilder: (c, _, _) => Center(
        child: Material(
          type: MaterialType.transparency,
          child: _IsiPromo(p, aksi: aksi, gambarMemori: gambarMemori),
        ),
      ),
      // Muncul membesar dengan sedikit memantul, seperti popup promo pada umumnya.
      transitionBuilder: (_, anim, _, anak) => FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
        child: ScaleTransition(scale: CurvedAnimation(parent: anim, curve: Curves.easeOutBack), child: anak),
      ),
    );

class _IsiPromo extends StatefulWidget {
  const _IsiPromo(this.p, {required this.aksi, this.gambarMemori});
  final Promo p;
  final void Function(Promo) aksi;
  final Uint8List? gambarMemori;
  @override
  State<_IsiPromo> createState() => _IsiPromoState();
}

class _IsiPromoState extends State<_IsiPromo> with SingleTickerProviderStateMixin {
  static const oranye = Color(0xFFEA580C);
  late final denyut = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);
  Timer? _waktu;

  Promo get p => widget.p;
  Duration get sisa => p.berakhir == null
      ? Duration.zero
      : Duration(milliseconds: p.berakhir! - DateTime.now().millisecondsSinceEpoch);
  bool get habis => p.berakhir != null && sisa <= Duration.zero;

  @override
  void initState() {
    super.initState();
    // Hitung mundur diperbarui setiap detik.
    if (p.berakhir != null) _waktu = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _waktu?.cancel();
    denyut.dispose();
    super.dispose();
  }

  String dua2(int n) => n.toString().padLeft(2, '0');

  Widget kotakWaktu(String nilai, String satuan) => Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 62,
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: const LinearGradient(
                begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x66000000), Color(0x33000000)]),
            border: Border.all(color: const Color(0x44FBBF24)),
          ),
          child: Text(nilai, style: gaya(26, kuningMuda, FontWeight.w900)),
        ),
        const SizedBox(height: 4),
        Text(satuan, style: gaya(9, const Color(0xFFCBD5E1), FontWeight.w800)),
      ]);

  Widget hitungMundur() {
    final s = sisa < Duration.zero ? Duration.zero : sisa;
    final titik = Padding(
        padding: const EdgeInsets.only(bottom: 18, left: 4, right: 4),
        child: Text(':', style: gaya(22, kuningMuda, FontWeight.w900)));
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0x22FFFFFF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
        Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
          Icon(habis ? Icons.event_busy : Icons.timer, size: 16, color: kuningMuda),
          Text(habis ? 'PROMO TELAH BERAKHIR' : 'PENAWARAN BERAKHIR DALAM',
              style: gaya(11, Colors.white, FontWeight.w800)),
        ]),
        if (!habis)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              kotakWaktu(dua2(s.inDays), 'HARI'),
              titik,
              kotakWaktu(dua2(s.inHours % 24), 'JAM'),
              titik,
              kotakWaktu(dua2(s.inMinutes % 60), 'MENIT'),
              titik,
              kotakWaktu(dua2(s.inSeconds % 60), 'DETIK'),
            ]),
          ),
      ]),
    );
  }

  // Lencana diskon bulat miring di pojok gambar.
  Widget lencana() => Transform.rotate(
        angle: 0.2,
        child: Container(
          width: 92,
          height: 92,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
                begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFEF4444), Color(0xFFB91C1C)]),
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 6))],
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('DISKON', style: gaya(10, Colors.white, FontWeight.w800)),
            FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(p.diskon, style: gaya(26, Colors.white, FontWeight.w900)))),
          ]),
        ),
      );

  Widget kepala() {
    final ada = widget.gambarMemori != null || p.gambar.isNotEmpty;
    return Stack(children: [
      AspectRatio(
        aspectRatio: 16 / 9,
        child: ada
            ? (widget.gambarMemori != null
                ? Image.memory(widget.gambarMemori!, fit: BoxFit.cover)
                : gambar(p.gambar))
            // Tanpa gambar: latar berhias bintang dan ikon.
            : Stack(alignment: Alignment.center, children: [
                Container(
                    decoration: const BoxDecoration(
                        gradient: LinearGradient(
                            begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)]))),
                const Positioned(left: 24, top: 18, child: Icon(Icons.auto_awesome, color: Color(0x88FBBF24), size: 26)),
                const Positioned(right: 120, top: 40, child: Icon(Icons.star, color: Color(0x66FFFFFF), size: 16)),
                const Positioned(left: 80, bottom: 18, child: Icon(Icons.star, color: Color(0x66FFFFFF), size: 14)),
                const Icon(Icons.local_offer, size: 72, color: Color(0xCCFFFFFF)),
              ]),
      ),
      // Gambar memudar ke warna kartu supaya menyatu dengan isi di bawahnya.
      Positioned.fill(
        child: DecoratedBox(
          decoration: const BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.center, end: Alignment.bottomCenter, colors: [Color(0x00312E81), Color(0xFF312E81)])),
        ),
      ),
      if (p.label.isNotEmpty)
        Positioned(
          left: 14,
          top: 14,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [kuningMuda, oranye]),
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 8, offset: Offset(0, 3))],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
              const Icon(Icons.local_fire_department, size: 15, color: indigoTua),
              Text(p.label, style: gaya(11, indigoTua, FontWeight.w900)),
            ]),
          ),
        ),
      if (p.diskon.isNotEmpty) Positioned(right: 12, top: 12, child: lencana()),
    ]);
  }

  Widget tombolUtama(BuildContext c) => ScaleTransition(
        scale: habis
            ? const AlwaysStoppedAnimation<double>(1)
            : Tween<double>(begin: 1, end: 1.04).animate(CurvedAnimation(parent: denyut, curve: Curves.easeInOut)),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: LinearGradient(colors: habis ? [abu, abu] : [kuningMuda, oranye]),
            boxShadow: habis ? null : const [BoxShadow(color: Color(0x88F59E0B), blurRadius: 20, offset: Offset(0, 6))],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(30),
              onTap: habis
                  ? null
                  : () {
                      Navigator.of(c).pop();
                      widget.aksi(p);
                    },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 8, children: [
                  Flexible(
                      child: Text(habis ? 'Promo Berakhir' : p.labelTombol.toUpperCase(),
                          textAlign: TextAlign.center, style: gaya(15, indigoTua, FontWeight.w900))),
                  if (!habis) const Icon(Icons.arrow_forward, color: indigoTua, size: 20),
                ]),
              ),
            ),
          ),
        ),
      );

  static const _bulan = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];

  String get tanggalBerakhir {
    final t = DateTime.fromMillisecondsSinceEpoch(p.berakhir!);
    return '${t.day} ${_bulan[t.month - 1]} ${t.year}, ${dua2(t.hour)}.${dua2(t.minute)}';
  }

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: const LinearGradient(
                      begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [indigo, indigoTua]),
                  border: Border.all(color: const Color(0x66FBBF24), width: 1.5),
                  boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 40, offset: Offset(0, 16))],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  kepala(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
                    child: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
                      Text(p.judul,
                          textAlign: TextAlign.center,
                          style: gaya(27, Colors.white, FontWeight.w900).copyWith(height: 1.12)),
                      if (p.teks.isNotEmpty)
                        Text(p.teks,
                            textAlign: TextAlign.center,
                            style: gaya(13, const Color(0xFFCBD5E1)).copyWith(height: 1.5)),
                      if (p.berakhir != null) hitungMundur(),
                      if (p.berakhir != null && !habis)
                        Text('Berlaku sampai $tanggalBerakhir',
                            textAlign: TextAlign.center, style: gaya(11, const Color(0xFF94A3B8))),
                      if (p.berlaku.isNotEmpty)
                        Text(p.berlaku, textAlign: TextAlign.center, style: gaya(12, kuningMuda, FontWeight.w700)),
                      const SizedBox(height: 2),
                      tombolUtama(context),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              CircleAvatar(
                radius: 20,
                backgroundColor: Colors.white,
                child: IconButton(
                    tooltip: 'Tutup',
                    icon: const Icon(Icons.close, color: indigoTua),
                    onPressed: () => Navigator.of(context).pop()),
              ),
            ]),
          ),
        ),
      );
}

/// Popup kecil berbentuk petak di pojok layar (seperti kotak promo melayang di web toko).
/// Melayang naik-turun pelan dan bercahaya. Diklik untuk membuka popup besar,
/// ditutup dengan tombol X kecil.
class PromoMini extends StatefulWidget {
  const PromoMini(this.p, {super.key, required this.buka, required this.tutup});
  final Promo p;
  final VoidCallback buka, tutup;
  @override
  State<PromoMini> createState() => _PromoMiniState();
}

class _PromoMiniState extends State<PromoMini> with SingleTickerProviderStateMixin {
  late final _naik = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
    ..repeat(reverse: true);
  Timer? _waktu;

  @override
  void initState() {
    super.initState();
    if (widget.p.berakhir != null) _waktu = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _waktu?.cancel();
    _naik.dispose();
    super.dispose();
  }

  String dua2(int n) => n.toString().padLeft(2, '0');

  String get sisaSingkat {
    if (widget.p.berakhir == null) return 'Lihat promo';
    final s = Duration(milliseconds: widget.p.berakhir! - DateTime.now().millisecondsSinceEpoch);
    if (s.inDays > 0) return '${s.inDays} hari ${s.inHours % 24} jam';
    return '${dua2(s.inHours)}:${dua2(s.inMinutes % 60)}:${dua2(s.inSeconds % 60)}';
  }

  // Latar petak: gambar promo, atau latar ungu berhias kalau tidak ada gambar.
  Widget latarPetak(Promo p) {
    if (p.gambar.isNotEmpty) return gambar(p.gambar);
    return Container(
      decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)])),
      child: Stack(children: [
        const Positioned(right: 10, top: 28, child: Icon(Icons.star, size: 14, color: Color(0x88FBBF24))),
        const Positioned(left: 12, top: 56, child: Icon(Icons.auto_awesome, size: 16, color: Color(0x66FFFFFF))),
        Align(
          alignment: const Alignment(0, -0.35),
          child: p.diskon.isNotEmpty
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('DISKON', style: gaya(10, Colors.white, FontWeight.w800)),
                  FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(p.diskon, style: gaya(34, kuningMuda, FontWeight.w900)))),
                ])
              : const Icon(Icons.local_offer, size: 44, color: Color(0xCCFFFFFF)),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    if (p.sudahBerakhir) return const SizedBox.shrink();
    final sisi = MediaQuery.sizeOf(context).width < 500 ? 132.0 : 164.0;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutBack,
      builder: (_, v, anak) => Transform.translate(
          offset: Offset((1 - v) * 90, 0), child: Opacity(opacity: v < 0 ? 0.0 : (v > 1 ? 1.0 : v), child: anak)),
      child: AnimatedBuilder(
        animation: _naik,
        builder: (_, _) {
          final v = Curves.easeInOut.transform(_naik.value);
          return Transform.translate(
            offset: Offset(0, -6 * v),
            child: SizedBox(
              width: sisi,
              height: sisi,
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: kuningMuda, width: 2),
                      boxShadow: [
                        BoxShadow(color: Color.fromARGB((70 + 90 * v).round(), 245, 158, 11), blurRadius: 14 + 10 * v, offset: const Offset(0, 6)),
                        const BoxShadow(color: Color(0x55000000), blurRadius: 12, offset: Offset(0, 6)),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Material(
                        color: indigo,
                        child: InkWell(
                          onTap: widget.buka,
                          child: Stack(fit: StackFit.expand, children: [
                            latarPetak(p),
                            // Bagian bawah digelapkan supaya tulisan terbaca di atas gambar apa pun.
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                    begin: Alignment(0, -0.1), end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xDD1E1B4B)]),
                              ),
                            ),
                            if (p.diskon.isNotEmpty && p.gambar.isNotEmpty)
                              Positioned(
                                left: 6,
                                top: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFB91C1C)]),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text('DISKON ${p.diskon}', style: gaya(10, Colors.white, FontWeight.w900)),
                                ),
                              ),
                            Positioned(
                              left: 8,
                              right: 8,
                              bottom: 8,
                              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 5, children: [
                                Text(p.judul,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: gaya(12, Colors.white, FontWeight.w800).copyWith(height: 1.15)),
                                Container(
                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(colors: [kuningMuda, Color(0xFFEA580C)]),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 4, children: [
                                    const Icon(Icons.timer, size: 13, color: indigoTua),
                                    Flexible(
                                        child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(sisaSingkat, style: gaya(12, indigoTua, FontWeight.w900)))),
                                  ]),
                                ),
                              ]),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: -7,
                  top: -7,
                  child: GestureDetector(
                    onTap: widget.tutup,
                    child: const CircleAvatar(
                        radius: 12,
                        backgroundColor: Colors.white,
                        child: Icon(Icons.close, size: 15, color: indigoTua)),
                  ),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }
}

/// Form admin untuk mengatur popup. Menutup dengan true kalau tersimpan.
class EditPromo extends StatefulWidget {
  const EditPromo(this.promo, {super.key});
  final Promo promo;
  @override
  State<EditPromo> createState() => _EditPromoState();
}

class _EditPromoState extends State<EditPromo> {
  late var aktif = widget.promo.aktif;
  late var tujuan = const ['katalog', 'kalkulator', 'wa'].contains(widget.promo.tujuan) ? widget.promo.tujuan : 'katalog';
  late final label = TextEditingController(text: widget.promo.label);
  late final judul = TextEditingController(text: widget.promo.judul);
  late final teks = TextEditingController(text: widget.promo.teks);
  late final berlaku = TextEditingController(text: widget.promo.berlaku);
  late final diskon = TextEditingController(text: widget.promo.diskon);
  late DateTime? berakhir =
      widget.promo.berakhir == null ? null : DateTime.fromMillisecondsSinceEpoch(widget.promo.berakhir!);
  late final tombolTeks = TextEditingController(text: widget.promo.labelTombol);
  Uint8List? fotoBaru;
  var hapusFoto = false;
  var sibuk = false;
  String? galat;

  @override
  void dispose() {
    for (final c in [label, judul, teks, berlaku, diskon, tombolTeks]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get adaFoto => fotoBaru != null || (!hapusFoto && widget.promo.gambar.isNotEmpty);

  Promo get sekarang => Promo(
        aktif: aktif,
        label: label.text.trim(),
        judul: judul.text.trim(),
        teks: teks.text.trim(),
        gambar: hapusFoto ? '' : widget.promo.gambar,
        labelTombol: tombolTeks.text.trim().isEmpty ? 'Lihat Katalog' : tombolTeks.text.trim(),
        tujuan: tujuan,
        berlaku: berlaku.text.trim(),
        diskon: diskon.text.trim(),
        berakhir: berakhir?.millisecondsSinceEpoch,
      );

  Widget isianTeks(TextEditingController c, String judulIsian, {int baris = 1, int? maks}) => TextField(
        controller: c,
        maxLines: baris,
        maxLength: maks,
        style: gaya(13),
        decoration: InputDecoration(labelText: judulIsian, border: const OutlineInputBorder(), counterText: ''),
      );

  void pakai(Uint8List b) {
    if (b.length > 5 * 1024 * 1024) return setState(() => galat = 'Ukuran foto maksimal 5 MB.');
    setState(() {
      fotoBaru = b;
      hapusFoto = false;
      galat = null;
    });
  }

  Future<void> pilih() async {
    final b = await pilihFoto();
    if (b == null || !mounted) return;
    pakai(b);
  }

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

  String get teksBerakhir {
    final t = berakhir;
    if (t == null) return 'Belum diatur (tanpa hitung mundur)';
    String d(int n) => n.toString().padLeft(2, '0');
    return '${d(t.day)}/${d(t.month)}/${t.year}  ${d(t.hour)}.${d(t.minute)}';
  }

  Future<void> pilihWaktu() async {
    final sekarangWaktu = DateTime.now();
    final awal = berakhir ?? sekarangWaktu.add(const Duration(days: 7));
    final tanggal = await showDatePicker(
        context: context,
        initialDate: awal.isBefore(sekarangWaktu) ? sekarangWaktu : awal,
        firstDate: sekarangWaktu,
        lastDate: sekarangWaktu.add(const Duration(days: 365 * 3)),
        helpText: 'Promo berakhir pada tanggal');
    if (tanggal == null || !mounted) return;
    final jam = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(awal), helpText: 'Promo berakhir pada jam');
    if (jam == null || !mounted) return;
    setState(() {
      berakhir = DateTime(tanggal.year, tanggal.month, tanggal.day, jam.hour, jam.minute);
      galat = null;
    });
  }

  Future<void> simpan() async {
    if (aktif && judul.text.trim().isEmpty) {
      return setState(() => galat = 'Judul wajib diisi kalau popup ditampilkan.');
    }
    setState(() {
      sibuk = true;
      galat = null;
    });
    final s = sekarang;
    try {
      await simpanPromo({
        'aktif': aktif,
        'label': s.label,
        'judul': s.judul,
        'teks': s.teks,
        'berlaku': s.berlaku,
        'diskon': s.diskon,
        if (s.berakhir != null) 'berakhir': s.berakhir!,
        'label_tombol': s.labelTombol,
        'tujuan': s.tujuan,
        if (fotoBaru != null) 'foto': base64Encode(fotoBaru!),
        if (hapusFoto && fotoBaru == null) 'hapus_foto': true,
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
        title: const Text('Atur Popup Promo'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 6),
            child: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Tampilkan popup di web'),
                subtitle: const Text('Muncul saat pengunjung membuka web.'),
                value: aktif,
                onChanged: sibuk ? null : (v) => setState(() => aktif = v),
              ),
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: kotak(latar),
                  child: fotoBaru != null
                      ? Image.memory(fotoBaru!, fit: BoxFit.cover)
                      : adaFoto
                          ? gambar(widget.promo.gambar)
                          : InkWell(
                              onTap: sibuk ? null : pilih,
                              child: Center(
                                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                                const Icon(Icons.add_photo_alternate_outlined, size: 42, color: indigo),
                                const SizedBox(height: 6),
                                Text('Tambah foto', style: gaya(14, indigo, FontWeight.w700)),
                                Text('Ukuran ideal 1280 x 720', style: gaya(11, abu)),
                              ])),
                            ),
                ),
              ),
              // Tombol foto: tiga ubin sama lebar, rapi dan berikon.
              Row(spacing: 8, children: [
                Expanded(
                    child: _AksiFoto(
                        ikon: Icons.add_photo_alternate_outlined,
                        teks: adaFoto ? 'Ganti' : 'Pilih Foto',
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
                        aksi: sibuk || !adaFoto
                            ? null
                            : () => setState(() {
                                  fotoBaru = null;
                                  hapusFoto = true;
                                }))),
              ]),
              isianTeks(label, 'Label kecil (contoh: PROMO SPESIAL)', maks: 60),
              isianTeks(diskon, 'Besar diskon di lencana (contoh: 20% atau 50rb)', maks: 30),
              isianTeks(judul, 'Judul (contoh: Diskon 20% Cetak Spanduk)', maks: 120),
              isianTeks(teks, 'Deskripsi singkat', baris: 3, maks: 500),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: kotak(latar),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
                  Text('Promo berakhir pada (hitung mundur)', style: gaya(12, slate, FontWeight.w700)),
                  Text(teksBerakhir, style: gaya(13, berakhir == null ? abu : indigoTua, FontWeight.w600)),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    OutlinedButton.icon(
                        onPressed: sibuk ? null : pilihWaktu,
                        icon: const Icon(Icons.event, size: 18),
                        label: Text(berakhir == null ? 'Pilih Tanggal & Jam' : 'Ubah')),
                    if (berakhir != null)
                      OutlinedButton.icon(
                          onPressed: sibuk ? null : () => setState(() => berakhir = null),
                          icon: const Icon(Icons.timer_off, size: 18),
                          label: const Text('Tanpa Batas Waktu')),
                  ]),
                  Text('Setelah waktu habis, popup otomatis tidak ditampilkan lagi.', style: gaya(11, abu)),
                ]),
              ),
              isianTeks(berlaku, 'Catatan kecil (opsional, contoh: S&K berlaku)', maks: 80),
              isianTeks(tombolTeks, 'Tulisan tombol (contoh: Pesan Sekarang)', maks: 40),
              DropdownButtonFormField<String>(
                initialValue: tujuan,
                decoration: const InputDecoration(labelText: 'Tombol membuka', border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'katalog', child: Text('Katalog produk')),
                  DropdownMenuItem(value: 'kalkulator', child: Text('Kalkulator harga')),
                  DropdownMenuItem(value: 'wa', child: Text('Chat WhatsApp')),
                ],
                onChanged: (v) => tujuan = v!,
              ),
              if (galat != null) Text(galat!, style: gaya(12, const Color(0xFFDC2626), FontWeight.w600)),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: sibuk ? null : () => Navigator.of(context).pop(false), child: const Text('Batal')),
          OutlinedButton(
              onPressed: sibuk ? null : () => tampilkanPromo(context, sekarang, aksi: (_) {}, gambarMemori: fotoBaru),
              child: const Text('Pratinjau')),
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
