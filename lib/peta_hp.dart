import 'package:material_ui/material_ui.dart';
import 'tema.dart';

/// Di APK peta diganti gambar ikon; tombol "Buka di Maps" membuka petanya.
Widget petaTertanam(String url) => const ColoredBox(
      color: latar,
      child: Align(alignment: Alignment(0, -0.6), child: Icon(Icons.map, size: 72, color: abu)),
    );
