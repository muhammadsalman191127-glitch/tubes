import 'package:material_ui/material_ui.dart';
import 'config.dart';
import 'tema.dart';

// Chrome memakai foto_web.dart, APK memakai foto_hp.dart.
export 'foto_hp.dart' if (dart.library.js_interop) 'foto_web.dart';

/// Menampilkan foto dari assets maupun foto unggahan admin di server.
Widget gambar(String path, {BoxFit fit = BoxFit.cover}) {
  Widget rusak(BuildContext _, Object _, StackTrace? _) =>
      const Center(child: Icon(Icons.broken_image, color: abu));
  return path.startsWith('uploads/')
      ? Image.network('$alamatServer/$path', fit: fit, errorBuilder: rusak)
      : Image.asset(path, fit: fit, errorBuilder: rusak);
}
