import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

/// Membuka dialog pilih file di browser. Null kalau dibatalkan.
Future<Uint8List?> pilihFoto() {
  final selesai = Completer<Uint8List?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/jpeg,image/png,image/webp';
  input.addEventListener(
      'change',
      ((web.Event _) {
        final file = input.files?.item(0);
        if (file == null) {
          selesai.complete(null);
          return;
        }
        file.arrayBuffer().toDart.then((b) => selesai.complete(b.toDart.asUint8List()));
      }).toJS);
  input.addEventListener('cancel', ((web.Event _) => selesai.complete(null)).toJS);
  input.click();
  return selesai.future;
}

/// Membuka dialog pilih file desain (JPG, PNG, PDF, atau CorelDRAW: CDR, CDT, CMX). Null kalau dibatalkan.
Future<({Uint8List isi, String nama})?> pilihDesain() {
  final selesai = Completer<({Uint8List isi, String nama})?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/jpeg,image/png,application/pdf,.pdf,.cdr,.cdt,.cmx';
  input.addEventListener(
      'change',
      ((web.Event _) {
        final file = input.files?.item(0);
        if (file == null) {
          selesai.complete(null);
          return;
        }
        file.arrayBuffer().toDart.then((b) => selesai.complete((isi: b.toDart.asUint8List(), nama: file.name)));
      }).toJS);
  input.addEventListener('cancel', ((web.Event _) => selesai.complete(null)).toJS);
  input.click();
  return selesai.future;
}

/// Mengambil gambar yang sedang disalin (clipboard), tanpa menyimpan file.
/// Null kalau clipboard tidak berisi gambar. Browser bisa meminta izin dulu.
Future<Uint8List?> tempelFoto() async {
  final isi = await web.window.navigator.clipboard.read().toDart;
  for (final item in isi.toDart) {
    for (final jenis in item.types.toDart) {
      if (jenis.toDart.startsWith('image/')) {
        final blob = await item.getType(jenis.toDart).toDart;
        return (await blob.arrayBuffer().toDart).toDart.asUint8List();
      }
    }
  }
  return null;
}
