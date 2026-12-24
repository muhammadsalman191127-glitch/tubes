import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';

/// Memilih foto dari galeri HP. Null kalau dibatalkan.
Future<Uint8List?> pilihFoto() async {
  final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
  return file?.readAsBytes();
}

/// Memilih desain dari galeri HP (gambar saja; PDF lewat versi web).
Future<({Uint8List isi, String nama})?> pilihDesain() async {
  final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2400, imageQuality: 90);
  if (file == null) return null;
  return (isi: await file.readAsBytes(), nama: file.name);
}

/// Tempel foto hanya ada di versi web.
Future<Uint8List?> tempelFoto() async => null;
