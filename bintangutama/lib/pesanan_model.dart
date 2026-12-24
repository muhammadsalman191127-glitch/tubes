class PesananModel {
  final String id;
  final String nama;
  final String whatsapp;
  final String produk;
  final String detail;
  final String total;
  final String tanggal;
  final String status; // pengerjaan produk
  final String statusBayar; // Belum Bayar | DP Diterima | Lunas (hanya untuk admin dan pemilik)
  final bool milik; // pesanan buatan pengguna yang sedang login
  final String desain; // alamat file desain (kosong kalau tidak ada); hanya dikirim ke admin
  final String metodeBayar; // qris | bank | ewallet | tempat (kosong = belum dipilih)
  final String tipeBayar; // lunas | dp

  PesananModel({
    required this.id,
    required this.nama,
    required this.whatsapp,
    required this.produk,
    required this.detail,
    required this.total,
    required this.tanggal,
    required this.status,
    this.statusBayar = 'Belum Bayar',
    this.milik = false,
    this.desain = '',
    this.metodeBayar = '',
    this.tipeBayar = '',
  });

  factory PesananModel.fromJson(Map<String, dynamic> json) => PesananModel(
        id: '${json['id'] ?? ''}',
        nama: '${json['nama_pemesan'] ?? ''}',
        whatsapp: '${json['whatsapp'] ?? ''}',
        produk: '${json['produk'] ?? ''}',
        detail: '${json['detail_pesanan'] ?? ''}',
        total: '${json['total_harga'] ?? ''}',
        tanggal: '${json['tanggal'] ?? ''}',
        status: '${json['status'] ?? ''}',
        statusBayar: json['status_bayar'] == null ? 'Belum Bayar' : '${json['status_bayar']}',
        milik: '${json['milik']}' == '1',
        desain: json['desain'] == null ? '' : '${json['desain']}',
        metodeBayar: json['metode_bayar'] == null ? '' : '${json['metode_bayar']}',
        tipeBayar: json['tipe_bayar'] == null ? '' : '${json['tipe_bayar']}',
      );
}
