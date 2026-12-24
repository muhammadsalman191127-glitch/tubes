import 'package:material_ui/material_ui.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:url_launcher/url_launcher.dart';
import 'peta_hp.dart' if (dart.library.js_interop) 'peta_web.dart';
import 'tema.dart';

class Lokasi extends StatelessWidget {
  const Lokasi({super.key});
  static const peta = 'https://maps.google.com/maps?q=Kuday,+Sungailiat,+Bangka+Belitung';

  Widget baris(IconData ikon, String judul, String isi) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Row(spacing: 10, children: [
          Icon(ikon, color: kuning, size: 18),
          Expanded(child: Text.rich(TextSpan(text: '$judul ', style: gaya(13, slate, FontWeight.w700),
              children: [TextSpan(text: isi, style: gaya(13, slate, FontWeight.w500))]))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final lebar = MediaQuery.sizeOf(context).width >= 860;
    final info = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Lokasi Workshop & Jam Operasional', style: gaya(24, indigoTua, FontWeight.w800)),
      const SizedBox(height: 16),
      Text('Kunjungi workshop kami secara langsung untuk melihat sampel bahan, konsultasi desain, atau '
          'mendiskusikan proyek pembuatan pagar dan kanopi rumah Anda.',
          style: gaya(13, const Color(0xFF475569)).copyWith(height: 1.7)),
      baris(Icons.location_on, 'Alamat:', 'Kuday Parit 4, Kec. Sungailiat, Kab. Bangka'),
      baris(Icons.access_time_filled, 'Buka:', 'Senin - Sabtu (08.00 - 17.00 WIB)'),
      baris(Icons.phone, 'Telepon / WA:', '0877-9617-6551'),
    ]);
    final map = Container(
      height: 265,
      clipBehavior: Clip.antiAlias,
      decoration: kotak(garis),
      child: Stack(children: [
        Positioned.fill(child: petaTertanam('$peta&z=13&output=embed')),
        Positioned(
          right: 14,
          bottom: 14,
          width: 210,
          child: PointerInterceptor(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: kotak(Colors.white, garis, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Workshop Bintang Utama', style: gaya(13, gelap, FontWeight.w800)),
                Text('Kuday Parit 4, Sungailiat', style: gaya(10, abu)),
                const SizedBox(height: 10),
                tombol('Buka di Maps', () => launchUrl(Uri.parse(peta), mode: LaunchMode.externalApplication),
                    ikon: Icons.near_me, latar: indigo, warna: Colors.white),
              ]),
            ),
          ),
        ),
      ]),
    );
    return wadah(Container(
      padding: EdgeInsets.all(lebar ? 34 : 20),
      decoration: kotak(Colors.white, garis, 24),
      child: dua(lebar, info, map),
    ));
  }
}
