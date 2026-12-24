import 'package:material_ui/material_ui.dart';
import 'tema.dart';

/// Kotak pencarian dengan tombol hapus isian.
Widget kotakCari(TextEditingController c, String petunjuk, VoidCallback berubah) => TextField(
      controller: c,
      onChanged: (_) => berubah(),
      style: gaya(13),
      decoration: InputDecoration(
        hintText: petunjuk,
        hintStyle: gaya(13, abu),
        prefixIcon: const Icon(Icons.search, size: 20, color: abu),
        suffixIcon: c.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Bersihkan',
                icon: const Icon(Icons.close, size: 18, color: abu),
                onPressed: () {
                  c.clear();
                  berubah();
                }),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );

/// Benar kalau kata yang dicari ada di salah satu isian (huruf besar/kecil diabaikan).
bool cocok(String cari, List<String> isian) =>
    isian.join(' ').toLowerCase().contains(cari.trim().toLowerCase());
