import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

const indigo = Color(0xFF312E81), indigoTua = Color(0xFF1E1B4B), kuning = Color(0xFFF59E0B);
const kuningMuda = Color(0xFFFBBF24), gelap = Color(0xFF0F172A), abu = Color(0xFF64748B);
const garis = Color(0xFFE2E8F0), latar = Color(0xFFF8FAFC), slate = Color(0xFF334155);

TextStyle gaya(double ukuran, [Color warna = gelap, FontWeight tebal = FontWeight.w400]) =>
    TextStyle(fontSize: ukuran, color: warna, fontWeight: tebal);

Widget wadah(Widget isi, {double lebar = 1040, double atas = 56}) => Center(
    child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: lebar + 32),
        child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: atas),
            child: SizedBox(width: double.infinity, child: isi))));

Widget dua(bool lebar, Widget a, Widget b, [double jarak = 40]) => lebar
    ? Row(children: [Expanded(child: a), SizedBox(width: jarak), Expanded(child: b)])
    : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, SizedBox(height: jarak), b]);

BoxDecoration kotak([Color warna = Colors.white, Color tepi = garis, double r = 14]) =>
    BoxDecoration(color: warna, border: Border.all(color: tepi), borderRadius: BorderRadius.circular(r));

Widget tombol(String teks, VoidCallback aksi,
        {IconData? ikon, Color latar = kuning, Color warna = indigoTua}) =>
    FilledButton(
      onPressed: aksi,
      style: FilledButton.styleFrom(
          backgroundColor: latar,
          foregroundColor: warna,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (ikon != null) ...[Icon(ikon, size: 16), const SizedBox(width: 6)],
        Flexible(child: Text(teks, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
      ]),
    );

InputDecoration isian(String petunjuk) => InputDecoration(
      hintText: petunjuk,
      hintStyle: gaya(13, const Color(0xFF94A3B8)),
      filled: true,
      fillColor: const Color(0x990F172A),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF475569))),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: kuningMuda, width: 2)),
    );

Widget label(String teks, Widget isi) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(teks, style: gaya(12, const Color(0xFFCBD5E1), FontWeight.w700)),
      const SizedBox(height: 4),
      isi,
    ]);

Future<void> bukaWa(String pesan) =>
    launchUrl(Uri.https('wa.me', '/6287796176551', {'text': pesan}),
        mode: LaunchMode.externalApplication);
