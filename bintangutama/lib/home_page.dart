import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'akun_sandi.dart';
import 'profil.dart';
import 'auth.dart';
import 'dashboard.dart';
import 'hero.dart';
import 'jam_buka.dart';
import 'kalkulator.dart';
import 'login_page.dart';
import 'pesanan_saya.dart';
import 'promo.dart';
import 'katalog.dart';
import 'katalog_geser.dart';
import 'lokasi.dart';
import 'tema.dart';
import 'pengaturan_bayar.dart';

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
  var _tab = 0; // tab terakhir yang ditekan di bilah bawah (HP)
  final gulir = ScrollController();

  Promo? promo; // popup yang sedang berlaku (null kalau tidak ada)
  var miniDitutup = false;
  var besarTerbuka = false; // popup kecil disembunyikan selama popup besar terbuka
  var _sudahMasuk = Sesi.masuk;

  @override
  void initState() {
    super.initState();
    Sesi.berubah.addListener(_sesiBerubah);
    WidgetsBinding.instance.addPostFrameCallback((_) => bukaPromoAwal());
  }

  @override
  void dispose() {
    Sesi.berubah.removeListener(_sesiBerubah);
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
    await bukaBesar(p);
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
    await bukaBesar(p);
  }

  // Popup besar. Selama terbuka, popup kecil disembunyikan; muncul lagi setelah ditutup.
  Future<void> bukaBesar(Promo p) async {
    setState(() => besarTerbuka = true);
    try {
      await tampilkanPromo(context, p, aksi: aksiPromo);
    } finally {
      if (mounted) setState(() => besarTerbuka = false);
    }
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

  void ke(GlobalKey? tujuan) {
    setState(() => admin = false);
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

  // Menu akun: avatar + nama. Pelanggan: Profil, Ganti Sandi, Keluar. Admin: Ganti Sandi, pengaturan admin, Keluar.
  Widget menuAkun(bool lebar) {
    final isAdmin = Sesi.kini?.admin == true;
    final nama = Sesi.kini?.tampil ?? '';
    final peran = isAdmin ? 'ADMIN' : 'PELANGGAN';
    return PopupMenuButton<String>(
      tooltip: 'Menu akun',
      offset: const Offset(0, 52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onSelected: (v) {
        if (v == 'pesanan') {
          setState(() => admin = true);
        } else if (v == 'promo') {
          aturPromo();
        } else if (v == 'webmaster') {
          launchUrl(Uri.parse('https://www.bintangutama.bangkawebmaster.com/login/'));
        } else if (v == 'profil') {
          ubahProfil(context);
        } else if (v == 'sandi') {
          gantiSandi(context);
        } else if (v == 'atursandi') {
          aturUlangSandi(context);
        } else if (v == 'bayar') {
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PengaturanBayarPage()));
        } else if (v == 'keluar') {
          setState(() => admin = false);
          widget.keluar();
        }
      },
      itemBuilder: (_) => <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          enabled: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nama, maxLines: 1, overflow: TextOverflow.ellipsis, style: gaya(13, gelap, FontWeight.w700)),
            Text(peran, style: gaya(10, const Color(0xFFD97706), FontWeight.w700)),
          ]),
        ),
        const PopupMenuDivider(),
        // Profil Saya hanya untuk pelanggan (admin tidak butuh).
        if (!isAdmin) butirMenu('profil', Icons.person_outline, 'Profil Saya'),
        butirMenu('sandi', Icons.lock_outline, 'Ganti Kata Sandi'),
        if (isAdmin) ...[
          const PopupMenuDivider(),
          butirMenu('atursandi', Icons.vpn_key, 'Atur Ulang Sandi Pelanggan'),
          butirMenu('promo', Icons.campaign, 'Atur Popup Promo'),
          butirMenu('bayar', Icons.payments, 'Pengaturan Pembayaran'),
          butirMenu('webmaster', Icons.open_in_new, 'Login Webmaster'),
        ],
        const PopupMenuDivider(),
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

  // Bilah navigasi bawah untuk layar sempit (HP). Di laptop dipakai navbar atas seperti biasa.
  Widget bilahBawah() {
    final pesanan = Sesi.masuk;
    final dipilih = admin && pesanan ? 4 : _tab;
    NavigationDestination tujuan(IconData biasa, IconData aktif, String label) => NavigationDestination(
          icon: Icon(biasa, color: Colors.white70),
          selectedIcon: Icon(aktif, color: indigoTua),
          label: label,
        );
    return NavigationBarTheme(
      data: NavigationBarThemeData(
        backgroundColor: indigo,
        indicatorColor: kuningMuda,
        labelTextStyle: WidgetStateProperty.all(gaya(11, Colors.white, FontWeight.w600)),
      ),
      child: NavigationBar(
        selectedIndex: dipilih,
        height: 64,
        onDestinationSelected: (i) {
          if (i == 4) {
            // Pesanan untuk yang sudah masuk, Masuk untuk pengunjung.
            if (pesanan) {
              setState(() {
                _tab = 4;
                admin = true;
              });
            } else {
              wajibMasuk(context);
            }
            return;
          }
          setState(() => _tab = i);
          ke(i == 1 ? katalog : (i == 2 ? kalkulator : (i == 3 ? lokasi : null)));
        },
        destinations: [
          tujuan(Icons.home_outlined, Icons.home, 'Beranda'),
          tujuan(Icons.grid_view_outlined, Icons.grid_view, 'Katalog'),
          tujuan(Icons.calculate_outlined, Icons.calculate, 'Kalkulator'),
          tujuan(Icons.location_on_outlined, Icons.location_on, 'Lokasi'),
          pesanan ? tujuan(Icons.list_alt_outlined, Icons.list_alt, 'Pesanan') : tujuan(Icons.login, Icons.login, 'Masuk'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lebar = MediaQuery.sizeOf(context).width >= 860;
    return Scaffold(
      bottomNavigationBar: lebar ? null : bilahBawah(),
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
              if (lebar) ...[menu('Beranda & Katalog', null), menu('Kalkulator', kalkulator), menu('Lokasi', lokasi)],
              const SizedBox(width: 12),
              if (Sesi.masuk) ...[
                if (lebar) ...[
                  tombolNav('Data Pesanan', () => setState(() => admin = true), Icons.list_alt,
                      latar: slate, warna: Colors.white),
                  const SizedBox(width: 12),
                ],
                menuAkun(lebar),
              ] else
                tombolNav(lebar ? 'Masuk / Daftar' : 'Masuk', () => wajibMasuk(context), Icons.login),
            ]),
          ),
        ),
        Expanded(
          child: admin && Sesi.masuk
              ? (Sesi.kini?.admin == true
                  ? DashboardPage(kembali: () => ke(null))
                  : PesananSayaPage(kembali: () => ke(null)))
              : SingleChildScrollView(
                  controller: gulir,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    HeroSection(lihatKatalog: () => ke(katalog)),
                    KatalogGeser(key: katalog),
                    Kalkulator(key: kalkulator, konsultasi: () => ke(lokasi)),
                    Lokasi(key: lokasi),
                  ]),
                ),
        ),
      ]),
      ),
        // Popup kecil di pojok kanan bawah. Diklik untuk membuka popup besar.
        // Tampil juga untuk pelanggan yang sudah login (tidak di dasbor admin).
        if (promo != null && !miniDitutup && !besarTerbuka && !(admin && Sesi.kini?.admin == true))
          Positioned(
            right: 16,
            bottom: 16,
            child: PromoMini(promo!,
                buka: () => bukaBesar(promo!),
                tutup: () => setState(() => miniDitutup = true)),
          ),
      ]),
    );
  }
}
