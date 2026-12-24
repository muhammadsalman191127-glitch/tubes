import 'package:flutter/rendering.dart' show RenderBox;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'akun_sandi.dart';
import 'auth.dart';
import 'dashboard.dart';
import 'hero.dart';
import 'jam_buka.dart';
import 'kalkulator.dart';
import 'login_page.dart';
import 'pesanan_saya.dart';
import 'promo.dart';
import 'katalog.dart';
import 'lokasi.dart';
import 'tema.dart';

// Popup promo hanya muncul sekali setiap web dibuka.
var _promoSudahTampil = false;

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.keluar});
  final VoidCallback keluar;
  @override
  State<HomePage> createState() => _HomeState();
}

class _HomeState extends State<HomePage> {
  final katalog = GlobalKey(), kalkulator = GlobalKey(), lokasi = GlobalKey();
  var admin = false;
  var lihatWeb = false; // admin sedang melihat tampilan pelanggan
  var tabAdmin = 0; // 0 pesanan, 1 produk (mode admin)
  var bagian = 0; // bagian halaman yang sedang tampil: 0 beranda, 1 katalog, 2 kalkulator, 3 lokasi
  final gulir = ScrollController();

  // Admin yang sudah login bekerja di mode admin (menu khusus), kecuali sedang melihat tampilan pelanggan.
  bool get modeAdmin => Sesi.masuk && Sesi.kini?.admin == true && !lihatWeb;

  Promo? promo; // popup yang sedang berlaku (null kalau tidak ada)
  var miniDitutup = false;
  var _sudahMasuk = Sesi.masuk;

  @override
  void initState() {
    super.initState();
    Sesi.berubah.addListener(_sesiBerubah);
    gulir.addListener(_sinkronBagian);
    WidgetsBinding.instance.addPostFrameCallback((_) => bukaPromoAwal());
  }

  @override
  void dispose() {
    Sesi.berubah.removeListener(_sesiBerubah);
    gulir.removeListener(_sinkronBagian);
    gulir.dispose();
    super.dispose();
  }

  // Memuat popup terbaru. Hasilnya dipakai popup besar dan popup kecil di pojok.
  Future<Promo?> segarkanPromo() async {
    final p = await muatPromo();
    final berlaku = p != null && p.aktif && !p.sudahBerakhir ? p : null;
    if (mounted) setState(() => promo = berlaku);
    return berlaku;
  }

  // Popup besar muncul saat web dibuka (sebelum login).
  Future<void> bukaPromoAwal() async {
    if (_promoSudahTampil) return;
    _promoSudahTampil = true;
    final p = await segarkanPromo();
    if (!mounted || p == null) return;
    await tampilkanPromo(context, p, aksi: aksiPromo);
  }

  // Setelah login: popup kecil muncul lagi, dan popup besar tampil untuk pelanggan
  // (admin tidak perlu, karena admin yang mengaturnya).
  void _sesiBerubah() {
    final baruMasuk = Sesi.masuk && !_sudahMasuk;
    _sudahMasuk = Sesi.masuk;
    if (!baruMasuk) return;
    setState(() => miniDitutup = false);
    if (Sesi.kini?.admin != true) _tampilSetelahLogin();
  }

  Future<void> _tampilSetelahLogin() async {
    // Tunggu sampai halaman login benar-benar tertutup (maksimal sekitar 6 detik).
    for (var i = 0; i < 20; i++) {
      await Future.delayed(const Duration(milliseconds: 300));
      if (!mounted) return;
      if (ModalRoute.of(context)?.isCurrent == true) break;
      if (i == 19) return;
    }
    final p = await segarkanPromo();
    if (!mounted || p == null) return;
    await tampilkanPromo(context, p, aksi: aksiPromo);
  }

  // Tujuan tombol popup sesuai pilihan admin.
  void aksiPromo(Promo p) {
    if (p.tujuan == 'kalkulator') {
      ke(kalkulator);
    } else if (p.tujuan == 'wa') {
      bukaWa('Halo Bintang Utama, saya tertarik dengan promo: ${p.judul}. Boleh minta info lebih lanjut?');
    } else {
      ke(katalog);
    }
  }

  Future<void> aturPromo() async {
    final pesan = ScaffoldMessenger.of(context);
    final p = await muatPromo();
    if (!mounted) return;
    if (p == null) {
      pesan.showSnackBar(const SnackBar(content: Text('Gagal memuat popup. Cek server API.')));
      return;
    }
    final tersimpan = await showDialog<bool>(
        context: context, barrierDismissible: false, builder: (_) => EditPromo(p));
    if (tersimpan == true) {
      miniDitutup = false;
      await segarkanPromo();
      pesan.showSnackBar(const SnackBar(content: Text('Popup promo disimpan.')));
    }
  }

  // Menandai menu bawah sesuai bagian yang sedang terlihat saat halaman digulir.
  void _sinkronBagian() {
    if (!mounted || admin || modeAdmin) return;
    var pilih = 0;
    final urut = [katalog, kalkulator, lokasi];
    for (var i = 0; i < urut.length; i++) {
      final box = urut[i].currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      if (box.localToGlobal(Offset.zero).dy <= 220) pilih = i + 1;
    }
    if (pilih != bagian) setState(() => bagian = pilih);
  }

  void ke(GlobalKey? tujuan) {
    setState(() {
      admin = false;
      bagian = tujuan == null ? 0 : (tujuan == katalog ? 1 : (tujuan == kalkulator ? 2 : 3));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      const lama = Duration(milliseconds: 500);
      final c = tujuan?.currentContext;
      if (c != null) {
        Scrollable.ensureVisible(c, duration: lama);
      } else if (tujuan == null && gulir.hasClients) {
        gulir.animateTo(0, duration: lama, curve: Curves.easeInOut); // Beranda = paling atas
      }
    });
  }

  Widget menu(String teks, GlobalKey? tujuan) => TextButton(
      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16)),
      onPressed: () => ke(tujuan), child: Text(teks, style: gaya(16, Colors.white, FontWeight.w600)));

  Widget menuTab(String teks, VoidCallback aksi) => TextButton(
      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16)),
      onPressed: aksi, child: Text(teks, style: gaya(16, Colors.white, FontWeight.w600)));

  // Tombol khusus navbar: lebih besar dari tombol biasa.
  Widget tombolNav(String teks, VoidCallback aksi, IconData ikon, {Color latar = kuning, Color warna = indigoTua}) =>
      FilledButton.icon(
        onPressed: aksi,
        icon: Icon(ikon, size: 20),
        label: Text(teks, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        style: FilledButton.styleFrom(
            backgroundColor: latar,
            foregroundColor: warna,
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
      );

  PopupMenuEntry<String> butirMenu(String nilai, IconData ikon, String teks) => PopupMenuItem<String>(
        value: nilai,
        child: Row(children: [
          Icon(ikon, size: 18, color: slate),
          const SizedBox(width: 10),
          Text(teks, style: gaya(13, gelap, FontWeight.w600)),
        ]),
      );

  // Pilihan menu akun. Dipakai menu avatar (laptop) dan lembar Akun di menu bawah (HP).
  void pilihAkun(String v) {
    if (v == 'pesanan') {
      setState(() => admin = true);
    } else if (v == 'promo') {
      aturPromo();
    } else if (v == 'webmaster') {
      launchUrl(Uri.parse('https://www.bintangutama.bangkawebmaster.com/login/'));
    } else if (v == 'sandi') {
      gantiSandi(context);
    } else if (v == 'atursandi') {
      aturUlangSandi(context);
    } else if (v == 'lihatweb') {
      setState(() {
        lihatWeb = !lihatWeb;
        admin = false;
      });
    } else if (v == 'keluar') {
      setState(() {
        admin = false;
        lihatWeb = false;
        tabAdmin = 0;
      });
      widget.keluar();
    }
  }

  // Menu akun: avatar + nama, berisi Data Pesanan / Login Webmaster (admin) dan Keluar.
  Widget menuAkun(bool lebar) {
    final isAdmin = Sesi.kini?.admin == true;
    final nama = Sesi.kini?.tampil ?? '';
    final peran = isAdmin ? 'ADMIN' : 'PELANGGAN';
    return PopupMenuButton<String>(
      tooltip: 'Menu akun',
      offset: const Offset(0, 52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onSelected: pilihAkun,
      itemBuilder: (_) => <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          enabled: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nama, maxLines: 1, overflow: TextOverflow.ellipsis, style: gaya(13, gelap, FontWeight.w700)),
            Text(peran, style: gaya(10, const Color(0xFFD97706), FontWeight.w700)),
          ]),
        ),
        const PopupMenuDivider(),
        butirMenu('sandi', Icons.lock_outline, 'Ganti Kata Sandi'),
        if (isAdmin) ...[
          butirMenu('atursandi', Icons.vpn_key, 'Atur Ulang Sandi Pelanggan'),
          butirMenu('lihatweb', lihatWeb ? Icons.admin_panel_settings : Icons.visibility,
              lihatWeb ? 'Kembali ke Mode Admin' : 'Lihat Tampilan Pelanggan'),
          butirMenu('promo', Icons.campaign, 'Atur Popup Promo'),
          butirMenu('webmaster', Icons.open_in_new, 'Login Webmaster'),
          const PopupMenuDivider(),
        ],
        butirMenu('keluar', Icons.logout, 'Keluar'),
      ],
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 6, 10, 6),
        decoration: kotak(const Color(0x1AFFFFFF), const Color(0x33FFFFFF), 30),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: kuning,
            child: Text(nama.isNotEmpty ? nama[0].toUpperCase() : '?',
                style: gaya(13, indigoTua, FontWeight.w800)),
          ),
          if (lebar) ...[
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(nama, maxLines: 1, overflow: TextOverflow.ellipsis, style: gaya(14, Colors.white, FontWeight.w700)),
                Text(peran, style: gaya(11, kuningMuda, FontWeight.w700)),
              ]),
            ),
          ],
          const Icon(Icons.arrow_drop_down, color: Colors.white),
        ]),
      ),
    );
  }

  // Kerangka menu bawah: daftar (ikon biasa, ikon aktif, teks, aksi) dan nomor yang aktif.
  Widget barBawah(List<(IconData, IconData, String, VoidCallback)> item, int terpilih) => Material(
        color: indigo,
        elevation: 8,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(children: [
              for (var i = 0; i < item.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: item[i].$4,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(i == terpilih ? item[i].$2 : item[i].$1,
                          size: 24, color: i == terpilih ? kuning : const Color(0xFFCBD5E1)),
                      const SizedBox(height: 2),
                      Text(item[i].$3,
                          maxLines: 1,
                          style: gaya(11, i == terpilih ? kuning : const Color(0xFFCBD5E1),
                              i == terpilih ? FontWeight.w800 : FontWeight.w600)),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
      );

  // Menu bawah pelanggan dan pengunjung (HP). Di laptop dipakai menu atas.
  Widget menuBawah() {
    final masuk = Sesi.masuk;
    return barBawah([
      (Icons.home_outlined, Icons.home, 'Beranda', () => ke(null)),
      (Icons.storefront_outlined, Icons.storefront, 'Katalog', () => ke(katalog)),
      (Icons.calculate_outlined, Icons.calculate, 'Kalkulator', () => ke(kalkulator)),
      (Icons.location_on_outlined, Icons.location_on, 'Lokasi', () => ke(lokasi)),
      masuk
          ? (Icons.list_alt_outlined, Icons.list_alt, 'Pesanan', () => setState(() => admin = true))
          : (Icons.login, Icons.login, 'Masuk', () => wajibMasuk(context)),
    ], admin && masuk ? 4 : bagian);
  }

  // Menu bawah admin (HP): Pesanan, Produk, Promo, Akun.
  Widget menuBawahAdmin() => barBawah([
        (Icons.list_alt_outlined, Icons.list_alt, 'Pesanan', () => setState(() => tabAdmin = 0)),
        (Icons.inventory_2_outlined, Icons.inventory_2, 'Produk', () => setState(() => tabAdmin = 1)),
        (Icons.campaign_outlined, Icons.campaign, 'Promo', aturPromo),
        (Icons.person_outline, Icons.person, 'Akun', lembarAkunAdmin),
      ], tabAdmin);

  // Lembar Akun admin di HP: pengganti menu avatar.
  void lembarAkunAdmin() {
    Widget baris(IconData ikon, String teks, String nilai) => ListTile(
          leading: Icon(ikon, color: slate),
          title: Text(teks, style: gaya(14, gelap, FontWeight.w600)),
          onTap: () {
            Navigator.of(context).pop();
            pilihAkun(nilai);
          },
        );
    showModalBottomSheet<void>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.person, color: indigo),
            title: Text(Sesi.kini?.tampil ?? '', style: gaya(15, gelap, FontWeight.w700)),
            subtitle: Text('ADMIN', style: gaya(11, const Color(0xFFD97706), FontWeight.w700)),
          ),
          const Divider(height: 1),
          baris(Icons.lock_outline, 'Ganti Kata Sandi', 'sandi'),
          baris(Icons.vpn_key, 'Atur Ulang Sandi Pelanggan', 'atursandi'),
          baris(Icons.visibility, 'Lihat Tampilan Pelanggan', 'lihatweb'),
          baris(Icons.open_in_new, 'Login Webmaster', 'webmaster'),
          baris(Icons.logout, 'Keluar', 'keluar'),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lebar = MediaQuery.sizeOf(context).width >= 860;
    return Scaffold(
      bottomNavigationBar: lebar ? null : (modeAdmin ? menuBawahAdmin() : menuBawah()),
      body: Stack(children: [
        SafeArea(
        child: Column(children: [
        const BilahJamBuka(),
        Material(
          color: indigo,
          elevation: 4,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: lebar ? 32 : 16, vertical: 10),
            child: Row(children: [
              ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset('assets/images/logo_BU.jpeg', width: 46, height: 46, fit: BoxFit.cover)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(fit: BoxFit.scaleDown, child: Text('BINTANG UTAMA', style: gaya(21, Colors.white, FontWeight.w800))),
                  FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('PERCETAKAN & BENGKEL LAS', style: gaya(11, kuningMuda, FontWeight.w700))),
                ]),
              ),
              if (lebar && modeAdmin) ...[
                menuTab('Pesanan', () => setState(() => tabAdmin = 0)),
                menuTab('Produk', () => setState(() => tabAdmin = 1)),
                menuTab('Promo', aturPromo),
                menuTab('Lihat Web', () => pilihAkun('lihatweb')),
              ] else if (lebar) ...[
                menu('Beranda & Katalog', null),
                menu('Kalkulator', kalkulator),
                menu('Lokasi', lokasi),
              ],
              const SizedBox(width: 12),
              if (Sesi.masuk) ...[
                if (lebar && !modeAdmin) ...[
                  tombolNav('Data Pesanan', () => setState(() => admin = true), Icons.list_alt,
                      latar: slate, warna: Colors.white),
                  const SizedBox(width: 12),
                ],
                menuAkun(lebar),
              ] else if (lebar)
                tombolNav('Masuk / Daftar', () => wajibMasuk(context), Icons.login),
            ]),
          ),
        ),
        Expanded(
          child: modeAdmin
              ? (tabAdmin == 0
                  ? DashboardPage(kembali: () => pilihAkun('lihatweb'))
                  : SingleChildScrollView(child: Katalog(key: katalog)))
              : admin && Sesi.masuk
              ? (Sesi.kini?.admin == true
                  ? DashboardPage(kembali: () => ke(null))
                  : PesananSayaPage(kembali: () => ke(null)))
              : SingleChildScrollView(
                  controller: gulir,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    HeroSection(lihatKatalog: () => ke(katalog)),
                    Katalog(key: katalog),
                    Kalkulator(key: kalkulator, konsultasi: () => ke(lokasi)),
                    Lokasi(key: lokasi),
                  ]),
                ),
        ),
      ]),
      ),
        // Popup kecil di pojok kanan bawah. Diklik untuk membuka popup besar.
        // Tampil juga untuk pelanggan yang sudah login (tidak di dasbor admin).
        if (promo != null && !miniDitutup && !modeAdmin && !(admin && Sesi.kini?.admin == true))
          Positioned(
            right: 16,
            bottom: 16,
            child: PromoMini(promo!,
                buka: () => tampilkanPromo(context, promo!, aksi: aksiPromo),
                tutup: () => setState(() => miniDitutup = true)),
          ),
      ]),
    );
  }
}
