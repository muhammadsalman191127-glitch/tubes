import 'package:mysql_client_plus/mysql_client_plus.dart';
import 'auth.dart';
import 'data_awal.dart';
import 'env.dart';

// Pengaturan database dibaca dari file ".env" di folder server (atau variabel
// lingkungan saat hosting): DB_HOST, DB_PORT, DB_USER, DB_PASSWORD, DB_NAME.
// Password TIDAK lagi ditulis di kode.
final host = ambilEnv('DB_HOST') ?? '127.0.0.1';
final port = int.parse(ambilEnv('DB_PORT') ?? '3306');
final user = ambilEnv('DB_USER') ?? 'bu';
final namaDb = ambilEnv('DB_NAME') ?? 'bintang_utama';
final String _password = ambilEnv('DB_PASSWORD') ?? '';

Future<MySQLConnection> _sambung() async {
  if (ambilEnv('DB_PASSWORD') == null) {
    throw Exception('DB_PASSWORD belum diisi. Buat file .env di folder server '
        'berisi baris: DB_PASSWORD=passwordnya');
  }
  final c = await MySQLConnection.createConnection(
      host: host, port: port, userName: user, password: _password, secure: false);
  try {
    await c.connect();
    print('Terhubung ke MySQL (user: $user)');
    return c;
  } catch (e) {
    try {
      await c.close();
    } catch (_) {}
    throw Exception('Gagal masuk MySQL sebagai "$user". Periksa DB_PASSWORD di .env '
        'dan pastikan MySQL menyala. Detail: $e');
  }
}

Future<MySQLConnectionPool> siapkanDatabase() async {
  final awal = await _sambung();
  await awal.execute('CREATE DATABASE IF NOT EXISTS $namaDb');
  await awal.close();

  final db = MySQLConnectionPool(
      host: host,
      port: port,
      userName: user,
      password: _password,
      databaseName: namaDb,
      maxConnections: 5,
      secure: false);

  await db.execute('''CREATE TABLE IF NOT EXISTS produk (
    id INT AUTO_INCREMENT PRIMARY KEY,
    kategori VARCHAR(100), nama_produk VARCHAR(200), spesifikasi TEXT,
    harga_satuan DOUBLE, satuan VARCHAR(30), gambar VARCHAR(255))''');
  await db.execute('''CREATE TABLE IF NOT EXISTS pesanan (
    id INT AUTO_INCREMENT PRIMARY KEY,
    nama_pemesan VARCHAR(200), whatsapp VARCHAR(30), produk VARCHAR(200),
    detail_pesanan TEXT, total_harga DOUBLE,
    tanggal TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    status VARCHAR(50) DEFAULT 'Menunggu Konfirmasi')''');

  await siapkanAkun(db);

  final jumlah = await db.execute('SELECT COUNT(*) FROM produk');
  if (jumlah.rows.first.colAt(0) == '0') {
    for (final p in produkAwal) {
      await db.execute(
          'INSERT INTO produk (kategori, nama_produk, spesifikasi, harga_satuan, satuan, gambar) '
          'VALUES (:k, :n, :s, :h, :u, :g)',
          {'k': p[0], 'n': p[1], 's': p[2], 'h': p[3], 'u': p[4], 'g': p[5]});
    }
  }
  return db;
}
