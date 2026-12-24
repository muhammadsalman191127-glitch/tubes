import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'auth.dart';
import 'config.dart';
import 'pesanan_model.dart';
import 'produk_model.dart';

class ApiService {
  static final _url = Uri.parse('$alamatServer/api/pesanan');
  static Map<String, String> get _header => {
        'content-type': 'application/json',
        if (Sesi.token != null) 'authorization': 'Bearer ${Sesi.token}',
      };

  static Future<List<dynamic>> _ambil(Uri url) async {
    final r = await http.get(url, headers: _header);
    if (r.statusCode != 200) throw Exception('Gagal mengambil data');
    return jsonDecode(r.body);
  }

  static Future<List<ProdukModel>> produk() async =>
      (await _ambil(Uri.parse('$alamatServer/api/produk')))
          .map((e) => ProdukModel.fromJson(e))
          .toList();

  static final _produk = Uri.parse('$alamatServer/api/produk');
  static final _foto = Uri.parse('$alamatServer/api/produk/foto');

  /// Melempar pesan dari server kalau permintaan gagal.
  static void _cek(http.Response r) {
    if (r.statusCode == 200) return;
    var pesan = 'Permintaan gagal (${r.statusCode})';
    try {
      pesan = '${jsonDecode(r.body)['pesan'] ?? pesan}';
    } catch (_) {}
    throw Exception(pesan);
  }

  /// Dinaikkan setiap produk berubah, supaya kalkulator dan form ikut diperbarui.
  static final produkBerubah = ValueNotifier<int>(0);

  // Tanpa "id" berarti produk baru.
  static Future<void> simpanProduk(Map<String, Object> data) async {
    _cek(data.containsKey('id')
        ? await http.put(_produk, headers: _header, body: jsonEncode(data))
        : await http.post(_produk, headers: _header, body: jsonEncode(data)));
    produkBerubah.value++;
  }

  /// Admin mem-pin (true) atau melepas pin (false) produk unggulan.
  static Future<void> setUnggulan(String id, bool unggulan) async => _cek(await http.put(
      Uri.parse('$_produk/unggulan'),
      headers: _header,
      body: jsonEncode({'id': id, 'unggulan': unggulan})));

  static Future<void> hapusProduk(String id) async {
    _cek(await http.delete(_produk.replace(queryParameters: {'id': id}), headers: _header));
    produkBerubah.value++;
  }

  static Future<List<dynamic>> fotoProduk(String produkId) =>
      _ambil(_foto.replace(queryParameters: {'produk': produkId}));

  static Future<void> tambahFoto(String produkId, String base64Foto) async => _cek(await http.post(_foto,
      headers: _header, body: jsonEncode({'produk_id': produkId, 'foto': base64Foto})));

  static Future<void> hapusFoto(String id) async =>
      _cek(await http.delete(_foto.replace(queryParameters: {'id': id}), headers: _header));

  static Future<List<PesananModel>> pesanan() async =>
      (await _ambil(_url)).map((e) => PesananModel.fromJson(e)).toList();

  static Future<List<PesananModel>> pesananSaya() async =>
      (await _ambil(Uri.parse('$alamatServer/api/pesanan/saya')))
          .map((e) => PesananModel.fromJson(e))
          .toList();

  static Future<void> tambah(Map<String, Object> data) async {
    // _cek meneruskan pesan dari server (mis. "Desain harus JPG, PNG, atau PDF ...").
    _cek(await http.post(_url, headers: _header, body: jsonEncode(data)));
  }

  /// Pelanggan memilih cara bayar untuk pesanannya (pesanan sudah dikonfirmasi dan belum dibayar).
  static Future<void> bayar(String id, String metode, String tipe) async => _cek(await http.post(
      Uri.parse('$_url/bayar'),
      headers: _header,
      body: jsonEncode({'id': id, 'metode': metode, 'tipe': tipe})));

  static Future<void> ubahStatus(String id, String status) async {
    final r = await http.put(_url,
        headers: _header, body: jsonEncode({'id': id, 'status': status}));
    if (r.statusCode != 200) throw Exception('Gagal mengubah status');
  }

  static Future<void> ubahStatusBayar(String id, String statusBayar) async {
    final r = await http.put(_url,
        headers: _header, body: jsonEncode({'id': id, 'status_bayar': statusBayar}));
    if (r.statusCode != 200) throw Exception('Gagal mengubah status pembayaran');
  }

  static Future<void> ubah(Map<String, Object> data) async {
    final r = await http.put(Uri.parse('$_url/edit'), headers: _header, body: jsonEncode(data));
    if (r.statusCode != 200) throw Exception('Gagal menyimpan perubahan');
  }

  static Future<void> hapus(String id) async {
    final r = await http.delete(_url.replace(queryParameters: {'id': id}), headers: _header);
    if (r.statusCode != 200) throw Exception('Gagal menghapus pesanan');
  }
}

String rupiah(Object? n) =>
    'Rp ${(double.tryParse('$n') ?? 0).round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
