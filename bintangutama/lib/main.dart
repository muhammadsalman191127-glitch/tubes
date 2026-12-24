import 'package:flutter/widgets.dart' show WidgetsFlutterBinding;
import 'package:material_ui/material_ui.dart';
import 'auth.dart';
import 'home_page.dart';
import 'tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Auth.pulihkan(); // tetap login setelah refresh
  runApp(const BintangUtamaApp());
}

class BintangUtamaApp extends StatefulWidget {
  const BintangUtamaApp({super.key});
  @override
  State<BintangUtamaApp> createState() => _AppState();
}

class _AppState extends State<BintangUtamaApp> {
  @override
  void initState() {
    super.initState();
    Sesi.berubah.addListener(_segarkan);
  }

  @override
  void dispose() {
    Sesi.berubah.removeListener(_segarkan);
    super.dispose();
  }

  void _segarkan() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Percetakan & Bengkel Las Bintang Utama',
        theme: ThemeData(colorSchemeSeed: indigo, scaffoldBackgroundColor: latar),
        // Beranda terbuka untuk semua orang. Login hanya diminta saat memesan.
        home: HomePage(keluar: () => Auth.keluar()),
      );
}
