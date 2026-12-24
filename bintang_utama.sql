-- MySQL dump 10.13  Distrib 8.0.30, for Win64 (x86_64)
--
-- Host: localhost    Database: bintang_utama
-- ------------------------------------------------------
-- Server version	8.0.30

/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!50503 SET NAMES utf8mb4 */;
/*!40103 SET @OLD_TIME_ZONE=@@TIME_ZONE */;
/*!40103 SET TIME_ZONE='+00:00' */;
/*!40014 SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0 */;
/*!40014 SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0 */;
/*!40101 SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO' */;
/*!40111 SET @OLD_SQL_NOTES=@@SQL_NOTES, SQL_NOTES=0 */;

--
-- Current Database: `bintang_utama`
--

CREATE DATABASE /*!32312 IF NOT EXISTS*/ `bintang_utama` /*!40100 DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci */ /*!80016 DEFAULT ENCRYPTION='N' */;

USE `bintang_utama`;

--
-- Table structure for table `pesanan`
--

DROP TABLE IF EXISTS `pesanan`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `pesanan` (
  `id` int NOT NULL AUTO_INCREMENT,
  `nama_pemesan` varchar(200) DEFAULT NULL,
  `whatsapp` varchar(30) DEFAULT NULL,
  `produk` varchar(200) DEFAULT NULL,
  `detail_pesanan` text,
  `total_harga` double DEFAULT NULL,
  `tanggal` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `status` varchar(50) DEFAULT 'Menunggu Konfirmasi',
  `user_id` int DEFAULT NULL,
  `desain` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=27 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `pesanan`
--

LOCK TABLES `pesanan` WRITE;
/*!40000 ALTER TABLE `pesanan` DISABLE KEYS */;
INSERT INTO `pesanan` VALUES (22,'salman','085267284649','Buku Nota / Buku Kas','Jumlah: 1 buku',15000,'2026-12-14 05:31:08','Menunggu Konfirmasi',4,NULL),(23,'salman','085267284649','Buku Nota / Buku Kas','Jumlah: 1 buku',15000,'2026-12-14 05:31:25','Menunggu Konfirmasi',4,NULL),(24,'salman111111','085267284649','Spanduk & Banner Flexi','Jumlah: 1 meter',25000,'2026-12-14 06:04:10','Menunggu Konfirmasi',4,'desain/376b0875cab89bebbc5ff920783eb207.jpg'),(25,'salman111111','085267284649','Spanduk & Banner Flexi','Jumlah: 1 meter',25000,'2026-12-14 06:04:41','Menunggu Konfirmasi',4,'desain/e05d64aac248ccca5470a6812464284b.jpg'),(26,'jhonatan123','082738273823','Baliho & Billboard','Jumlah: 1 unit',500000,'2026-12-14 06:11:14','Menunggu Konfirmasi',4,'desain/022e657c3413ef21d4557e2dccef41f5.jpg');
/*!40000 ALTER TABLE `pesanan` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `produk`
--

DROP TABLE IF EXISTS `produk`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `produk` (
  `id` int NOT NULL AUTO_INCREMENT,
  `kategori` varchar(100) DEFAULT NULL,
  `nama_produk` varchar(200) DEFAULT NULL,
  `spesifikasi` text,
  `harga_satuan` double DEFAULT NULL,
  `satuan` varchar(30) DEFAULT NULL,
  `gambar` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=39 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `produk`
--

LOCK TABLES `produk` WRITE;
/*!40000 ALTER TABLE `produk` DISABLE KEYS */;
INSERT INTO `produk` VALUES (1,'Cetak Digital','Spanduk & Banner Flexi','Bahan Flexi 280g / 340g High Res',25000,'meter','assets/images/spanduk.jpeg'),(2,'Cetak Digital','Neon Box Akrilik / Backlight','Termasuk lampu LED & kerangka',350000,'unit','assets/images/neon_box.jpeg'),(3,'Cetak Digital','Papan Nama Toko','Plang nama kantor & usaha tahan cuaca',200000,'unit','assets/images/papan_namatoko.jpeg'),(4,'Cetak Digital','Huruf Timbul (Letter Sign)','Bahan Akrilik, Stainless, / Galvanis',15000,'cm','assets/images/huruf_timbul.jpeg'),(5,'Cetak Digital','Baliho & Billboard','Papan reklame luar ruang ukuran besar',500000,'unit','assets/images/baliho.jpeg'),(6,'Cetak Digital','X Banner & Roll Banner','Termasuk kaki penyangga (stand)',75000,'pcs','assets/images/x_roll_benner.jpeg'),(7,'Cetak Digital','Kartu Nama','Art Carton 260g (isi 100 pcs)',35000,'box','assets/images/kartu_nama.jpeg'),(8,'Cetak Digital','Brosur & Booklet','Art Paper 150g full color',250000,'rim','assets/images/brosur.jpeg'),(9,'Cetak Digital','Buku Nota / Buku Kas','Rangkap 2 / 3 NCR tembus warna',15000,'buku','assets/images/buku_nota.jpeg'),(11,'Bengkel Las','Teralis Jendela Minimalis','Besi nako/kotak kuat & rapi',350000,'meter','assets/images/teralis.jpeg'),(12,'Bengkel Las','Pagar Besi Dorong / Lipat','Desain minimalis modern anti karat',450000,'meter','assets/images/pagar_besi.jpeg'),(13,'Bengkel Las','Kanopi Besi Hollow','Atap spandek / polycarbonate',350000,'meter','assets/images/kanopi.jpeg'),(14,'Souvenir & Merch','Mug Custom Sablon','Cetak foto / logo perusahaan di mug',25000,'pcs','assets/images/mug.jpeg'),(15,'Souvenir & Merch','Kaos Promosi / Sablon','Bahan katun combed nyaman dipakai',65000,'pcs','assets/images/baju.jpeg'),(16,'Souvenir & Merch','Plakat Akrilik','Kenang-kenangan eksklusif',75000,'pcs','assets/images/plakat_aklirik.jpeg'),(17,'Souvenir & Merch','Gantungan Kunci','Akrilik / MDF, cetak logo atau foto dua sisi',8000,'pcs','assets/images/gantungan_kunci.jpeg'),(18,'Cetak Digital','Stiker','Vinyl / Chromo, bisa cutting sesuai bentuk',30000,'meter','assets/images/logo_BU.jpeg'),(19,'Cetak Digital','Cetak Foto','Kertas foto glossy / doff, berbagai ukuran',5000,'lembar','assets/images/foto.jpeg'),(20,'Bengkel Las','Nisan','Desain nisan sesuai permintaan',1500000,'unit','assets/images/nisan.jpeg'),(22,'Cetak Digital','Sticker Sunblast','Stiker efek buram untuk kaca',90000,'meter','assets/images/sticker_sunblast.jpeg'),(23,'Cetak Digital','Sticker Furniture / Dinding','Stiker pelapis furniture dan hiasan dinding',80000,'meter','assets/images/sticker_furniture.jpeg'),(24,'Cetak Digital','Stempel','Stempel custom untuk usaha dan instansi',50000,'pcs','assets/images/stempel.jpeg'),(25,'Cetak Digital','Sticker Cutting','Potong stiker sesuai bentuk huruf atau logo',75000,'meter','assets/images/logo_BU.jpeg'),(26,'Cetak Digital','Ucapan','Papan ucapan selamat dan duka cita',200000,'unit','assets/images/ucapan.jpeg'),(27,'Cetak Digital','Foamboard','Cetak gambar ditempel pada foamboard',100000,'meter','assets/images/foam_board.jpeg'),(28,'Bengkel Las','Sewa Scaffolding / Steger','Sewa perancah untuk pekerjaan bangunan',25000,'hari','assets/images/steger.jpeg'),(29,'Souvenir & Merch','Nametag','Tanda nama custom untuk karyawan dan acara',15000,'pcs','assets/images/name_tage.jpeg'),(30,'Cetak Digital','Backdrop','Latar panggung dan acara sesuai desain',35000,'meter','assets/images/backdrop.jpeg'),(31,'Souvenir & Merch','Pin Peniti','Pin custom dengan logo atau foto',5000,'pcs','assets/images/pin_penalti.jpeg'),(32,'Bengkel Las','Box / Lemari UMKM','Box dan etalase usaha sesuai pesanan',1500000,'unit','assets/images/box_lemari.jpeg'),(33,'Cetak Digital','Bendera','Bendera custom untuk instansi dan organisasi',50000,'pcs','assets/images/bendera.jpeg'),(34,'Cetak Digital','undanganpernikahan','UNDANGAN DI JAMIN MANTAP',20000,'pcs','uploads/3aca49c075f3d57c96445bd3612f8f7f.jpg');
/*!40000 ALTER TABLE `produk` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `produk_foto`
--

DROP TABLE IF EXISTS `produk_foto`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `produk_foto` (
  `id` int NOT NULL AUTO_INCREMENT,
  `produk_id` int NOT NULL,
  `gambar` varchar(255) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=3 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `produk_foto`
--

LOCK TABLES `produk_foto` WRITE;
/*!40000 ALTER TABLE `produk_foto` DISABLE KEYS */;
/*!40000 ALTER TABLE `produk_foto` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `promo`
--

DROP TABLE IF EXISTS `promo`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `promo` (
  `id` int NOT NULL,
  `aktif` tinyint NOT NULL DEFAULT '0',
  `label` varchar(60) DEFAULT NULL,
  `judul` varchar(120) DEFAULT NULL,
  `teks` varchar(500) DEFAULT NULL,
  `gambar` varchar(255) DEFAULT NULL,
  `label_tombol` varchar(40) DEFAULT NULL,
  `tujuan` varchar(20) NOT NULL DEFAULT 'katalog',
  `berlaku` varchar(80) DEFAULT NULL,
  `diskon` varchar(30) DEFAULT NULL,
  `berakhir` bigint DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `promo`
--

LOCK TABLES `promo` WRITE;
/*!40000 ALTER TABLE `promo` DISABLE KEYS */;
INSERT INTO `promo` VALUES (1,1,'PROMO SPESIAL','Diskon Cetak Spanduk','Pesan sekarang dan dapatkan harga spesial untuk spanduk dan banner.','uploads/d90507c2d527f009e6ecac9716fe0a3a.jpg','Pesan sekarang','katalog','','20%',1797354000000);
/*!40000 ALTER TABLE `promo` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sesi`
--

DROP TABLE IF EXISTS `sesi`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sesi` (
  `token` varchar(100) NOT NULL,
  `user_id` int NOT NULL,
  `dibuat` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`token`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sesi`
--

LOCK TABLES `sesi` WRITE;
/*!40000 ALTER TABLE `sesi` DISABLE KEYS */;
INSERT INTO `sesi` VALUES ('02wffEKRYYjWghRq7bMHrc4fV-JFOKFC5JsaoZ6j8uo=',1,'2026-12-14 06:19:08'),('09WWv15e6BMO6p6Wvs8wh2SH59Zvm9pRUi-ruIYWt-o=',1,'2026-12-14 06:11:45'),('58pvYsk2YKOGsp7YqYM96AehI9ka_YkaE2bq7BAF60w=',1,'2026-12-13 12:06:11'),('8L1qyZAXIWi0HGipRHyaRU_w9VGmFok08kbVkfHiDLM=',4,'2026-12-13 08:38:43'),('AaK_Kd0cn8IBF3QWOD5wCkkR4MQgjsiMTVXysR6r0e8=',1,'2026-12-13 17:51:41'),('BXCEknw2q20G33yuIVB-VZvX5wq-spLjd5n2Za534f4=',1,'2026-12-14 06:05:25'),('cO7awfw2Jix85503qgDdzBdhjxFfbr8KPpEMD-x9f64=',1,'2026-12-13 08:26:25'),('D7AsI6S8ezP6wOFgBoMz8otEITuju9fRxiavcBOHGxY=',4,'2026-12-13 12:23:03'),('DjQxgUaYDK0lEcOCwrF5y1pQT1q5Nrs1IQ7eFgZTzVs=',1,'2026-12-13 12:11:06'),('EXzodleeOG63sPfV0-zp0sa7WubCcRwrycqwpDTsveA=',1,'2026-12-15 06:54:58'),('GtMp-0VBvFDlwLCueFBLBjXtydC36rcATiEWnJ05QVQ=',4,'2026-12-13 09:20:34'),('I4WSbxL8QNKA6uhyS9IDtFL-W_1-uk6xtGKxHLSRzGE=',4,'2026-12-13 12:17:47'),('Ihy46OL5KP8QBUYfNSGvADeDckq5XCtzqmjKNKnpV1Y=',2,'2026-12-13 08:11:53'),('kbV1O1RDOYOjeu0_lA9N7bkAPZ4X7BkX8b3POiH8NvU=',4,'2026-12-13 09:25:27'),('KIDrpdJH69E_RslxKD3Eg9W8CKVkIBlCiWY4MtqRZUM=',5,'2026-12-14 05:17:37'),('o8FlGNRw5USJ7JGGxs2Yoq4OU4XgoJRUwam-UBWVOyE=',1,'2026-12-13 17:38:17'),('OBxUEhMyLxDwXct9afHhwSTrPUcXYnZI8E7bCw9UQYQ=',5,'2026-12-13 09:10:27'),('S67p0f1IJRkGAkWFfPChlqj_6PXSicyPFXFgZ4_a4TM=',1,'2026-12-15 04:44:14'),('sDWFU3AJWdhUe8N3GztH78ar2RR8TAdw8Hvwq_BOKGI=',1,'2026-12-13 08:30:34'),('Sjs63nwCumgXTM6z-7upXbeEUfOOEfbQqCp0ZahAtPs=',4,'2026-12-13 12:47:51'),('SO-erqF772JIe0lcPhLYiGEEV2RQWOo5k6iBks-Xn2I=',1,'2026-12-14 04:04:27'),('sUIzaM0A1cp81K6KE5wJeTn5ot4V7m9PKCBTTBQuxhA=',6,'2026-12-15 05:24:00'),('ugwHgGb3eT0CX2UDo6f5rrj5tRCukce0qifwGNEJ0X8=',6,'2026-12-15 05:15:56'),('ZxhjBYZxit-i51tSbIcTaAzjiUX07mvlQt60pMw3M3I=',5,'2026-12-14 05:25:40');
/*!40000 ALTER TABLE `sesi` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `users`
--

DROP TABLE IF EXISTS `users`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `users` (
  `id` int NOT NULL AUTO_INCREMENT,
  `nama` varchar(200) NOT NULL,
  `username` varchar(50) DEFAULT NULL,
  `email` varchar(190) DEFAULT NULL,
  `whatsapp` varchar(30) DEFAULT NULL,
  `password` varchar(255) NOT NULL,
  `role` varchar(20) NOT NULL DEFAULT 'pelanggan',
  `dibuat` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `username` (`username`),
  UNIQUE KEY `email` (`email`)
) ENGINE=InnoDB AUTO_INCREMENT=7 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `users`
--

LOCK TABLES `users` WRITE;
/*!40000 ALTER TABLE `users` DISABLE KEYS */;
INSERT INTO `users` VALUES (1,'Administrator','admin',NULL,'','A3Y9kSx3_mpJ8plfBAqqVA==:3SZbzKzpCC5hQvpvPOpnlhFUGtDQ3Ymybq-L_3kF5d8=','admin','2026-12-13 07:59:27'),(2,'toko berkah','salman12',NULL,'0852672823938','uHA_tnqycMMrDjLMBkhEig==:4OinoDuUYseo5G8nRBxBpfcO72dgRIsUwZ5tXew0Dlg=','pelanggan','2026-12-13 08:03:46'),(3,'salman12',NULL,'salman12@gmail.com','','RkKykVMMZuv9JEA7X1nl9A==:wpAKSROfEMcLdeMaYjqP5x3fkXSNBoxMQAYpsoXTlJM=','pelanggan','2026-12-13 08:23:05'),(4,'salman11',NULL,'salman11@gmail.com','','033t4wYff7sAJTWsCVdz4A==:dwUXV5syLAKlCX26R38TizTWrI5U9H4ng8lyT76USiY=','pelanggan','2026-12-13 08:38:38'),(5,'salman122',NULL,'salman122@gmail.com','','9U0HIoifEZlHQXOAVvvu9g==:WjLitBdIFYA0yApxrwHQVQRm0K0hDBIpzwelBFBwsRA=','pelanggan','2026-12-13 09:10:21'),(6,'sl1',NULL,'sl1@gmail.com','','Yo4_-wrtXwQ33CatG3bvpg==:b06gfhkYZ7hHsUUGSwLNTgN4nbyXrQJgvAnTNkAoTBc=','pelanggan','2026-12-15 05:15:50');
/*!40000 ALTER TABLE `users` ENABLE KEYS */;
UNLOCK TABLES;
/*!40103 SET TIME_ZONE=@OLD_TIME_ZONE */;

/*!40101 SET SQL_MODE=@OLD_SQL_MODE */;
/*!40014 SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS */;
/*!40014 SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS */;
/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
/*!40111 SET SQL_NOTES=@OLD_SQL_NOTES */;

-- Dump completed on 2026-12-15 13:55:32
