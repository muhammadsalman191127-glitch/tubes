class ProdukModel {
  final String kategori;
  final String nama;
  final String spesifikasi;
  final String harga;
  final String satuan;
  final String gambar;

  final String id;
  final String unggulanPada; // waktu di-pin admin (kosong = bukan produk unggulan)

  ProdukModel({
    this.id = '',
    this.unggulanPada = '',
    required this.kategori,
    required this.nama,
    required this.spesifikasi,
    required this.harga,
    required this.satuan,
    required this.gambar,
  });

  factory ProdukModel.fromJson(Map<String, dynamic> json) => ProdukModel(
        id: '${json['id'] ?? ''}',
        kategori: '${json['kategori'] ?? ''}',
        nama: '${json['nama_produk'] ?? ''}',
        spesifikasi: '${json['spesifikasi'] ?? ''}',
        harga: '${json['harga_satuan'] ?? ''}',
        satuan: '${json['satuan'] ?? ''}',
        gambar: '${json['gambar'] ?? ''}',
        unggulanPada: json['unggulan_pada'] == null ? '' : '${json['unggulan_pada']}',
      );

  bool get unggulan => unggulanPada.isNotEmpty;
}
