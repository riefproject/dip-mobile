# PCD Mobile

Proyek ini dibuat untuk memenuhi penilaian evaluasi tengah semester genap D3 Teknik Informatika Politeknik Negeri Bandung tahun 2026.

**Identitas Mahasiswa:**
- Nama: Arief F-sa Wijaya
- NIM: 241511002
- Kelas/Prodi: 2A / D3 Teknik Informatika

---

## Deskripsi Proyek
**PCD Mobile** adalah aplikasi perangkat bergerak berbasis teknologi Flutter yang dikembangkan untuk memfasilitasi eksplorasi serta implementasi konsep **Pengolahan Citra Digital (PCD)** dan **AI Vision**. Aplikasi ini mengimplementasikan siklus proses komputasi visual, mulai dari tahapan akuisisi citra (melalui sensor kamera maupun galeri penyimpanan lokal), pemrosesan operasi citra digital dasar, hingga simulasi deteksi objek secara real-time.

## Tujuan Proyek
Proyek ini dikembangkan untuk:
- menerapkan konsep dasar algoritma Pengolahan Citra Digital (PCD) pada lingkungan perangkat mobile.
- mempraktikkan integrasi antarmuka perangkat keras (kamera), implementasi sistem masukan berkas lokal (gallery picker), dan peletakan antarmuka grafis di atas sensor optik (visual overlay).
- menerapkan prinsip *Single Responsibility Principle* (SRP) serta *Separation of Concerns* di dalam arsitektur perangkat lunak dengan menstrukturisasi fungsionalitas ke dalam lapisan *UI*, *Controller*, *Service*, dan *Painter*.
- menyusun fondasi arsitektur operasional yang dapat digunakan sebagai sistem pendukung demonstrasi fitur AI Vision, seperti deteksi manusia maupun inspeksi infrastruktur (jalan berlubang).

## Fitur Utama

### 1. Modul Pengenalan (Onboarding)
Antarmuka awal yang terinisialisasi ketika pengguna menjalankan program, digunakan untuk mempresentasikan gambaran fungsional dan teknis aplikasi sebelum otorisasi.

### 2. Modul Autentikasi (Mock Login)
Halaman otorisasi kredensial lokal (menggunakan data statis terprogram). Modul ini digunakan sebagai implementasi proteksi antarmuka visual dan pemblokiran masukan (lock) ketika jumlah kegagalan login mencapai ambang batas tertentu.

### 3. Modul Pengolahan Citra Digital (PCD)
Lingkungan utama yang memfasilitasi eksekusi pengolahan citra. Fitur yang tersedia dalam modul ini meliputi:
- Akuisisi citra melalui akses sensor optik perangkat utama.
- Akuisisi statis melalui penyimpanan internal.
- Operasi manipulasi model representasi warna secara matematis (Grayscale, RGB).
- Kalkulasi dan visualisasi distribusi fungsi matriks warna citra (Histogram dan Histogram Equalization).
- Operasi ketetanggaan piksel dan transformasi domain seperti filter konvolusi spasial, peredaman spektrum (*Low/High/Band Pass*), transformasi frekuensi, dan penajaman (*sharpening*).
- Rekomposisi noise dan deteksi anomali pola topologi dengan dukungan librari OpenCV.

### 4. Modul AI Vision
Eksekusi komputasi visual secara real-time yang membagi pemrosesan ke dalam mode analisis terapan spesifik:
- Deteksi Entitas Manusia.
- Inspeksi Anomali Objek Infrastruktur Permukaan Jalan (Jalan Berlubang / Pothole).
Sistem mengeksekusi simulasi pelacakan titik koordinat sub-area citra (*bounding box*) secara kontinu dari setiap frame sensor kamera melalui widget *CustomPainter*.

### 5. Kompresi dan Operasi Gabungan Matriks Visasi (Overlay Burn-in)
Fungsionalitas manipulasi piksel pada tataran file output yang memungkinkan perangkaian citra matriks optik asli digabung dengan lapisan kanvas grafis UI pendeteksian AI, lalu menyimpannya langsung ke dalam representasi format digital persisten.

## Alur Penggunaan Aplikasi
1. Inisialisasi program dijalankan melalui main.dart.
2. Antarmuka aplikasi memicu proses perkenalan via *Onboarding*.
3. Penyesuaian navigasi secara paksa merujuk pengguna pada laman form masukan *Login*.
4. Sistem memvalidasi kumpulan string masukan dan menetapkan izin akses menuju modul utama ke halaman HomeView.
5. HomeView merilis delegasi kendali alur menuju modul operasional PCD maupun subsistem pelacakan *AI Vision*.
6. Lingkungan PCD menyediakan pemilihan mode penerimaan sumber gambar utama.
7. Aplikasi mengeksekusi proses rendering operasi numerik matriks citra di laman antarmuka VisionView.
8. Mode analisis cerdas (*AI Vision*) mendelegasikan instansiasi kamera sebagai alat pengawasan interaktif langsung.

## Pendekatan Arsitektur Perangkat Lunak
Struktur kode dalam direktori lib/ disusun berdasarkan skema modular berorientasi domain (*Feature-Based Folder Structure*) menggunakan pengorganisasian peran objek murni (*Separation of Concerns*):
- **View**: Deklarasi pembentukan struktur antarmuka UI dan pendengar interaksi aksi perangkat keras (*event listeners*).
- **Controller**: Simpul utama pengatur status transisi state manajemen layar serta orkestrasi pemanggilan layer operasi sinkron murni.
- **Service**: Kontrak fungsional untuk mengabstraksi fungsi interaksi subsistem *low-level* IO sistem operasi, pengaturan integrasi hardware, maupun komputasi berat.
- **Painter**: Layanan rasterisasi objek grafis untuk menggambar sub-layer instruksi vektor di atas kanvas Flutter Engine.
- **Model**: Tipologi struktur data komutatif (Data Transfer Object) sebagai sarana perpindahan relasi informasi antar komponen fungsional yang ada.

## Struktur Direktori lib
```	ext
lib/
├── main.dart
└── features/
    ├── ai_vision/
    │   ├── ai_vision_controller.dart
    │   ├── ai_vision_view.dart
    │   ├── detection_painter.dart
    │   └── models.dart
    ├── auth/
    │   ├── login_controller.dart
    │   └── login_view.dart
    ├── camera/
    │   ├── camera_overlay_processor.dart
    │   └── unified_camera_view.dart
    ├── home/
    │   └── home_view.dart
    ├── onboarding/
    │   └── onboarding_view.dart
    └── vision/
        ├── opencv_models.dart
        ├── opencv_service.dart
        ├── vision_controller.dart
        ├── vision_view.dart
        └── services/
            ├── vision_camera_service.dart
            ├── vision_history_manager.dart
            └── vision_image_io_service.dart
```

## Deskripsi Tanggung Jawab Operasional Berkas

### lib/main.dart
Bertindak sebagai *entry point* primer. Berkas ini menginstruksikan modul inisialisasi lingkungan dasar (bindings), konfigurasi hierarki pewarisan UI tema global, penetapan penanganan state lintas hierarki via state global AppShell, serta instruksi booting ke subsistem otorisasi aplikasi.

### lib/features/onboarding/onboarding_view.dart
Bertanggung jawab menghadirkan konstruksi visual dari informasi prosedur pendahuluan program, serta menangani perombakan route perpindahan navigasi berdasar pemicunan kontrol tombol secara langsung kepada layer akses otorisasi.

### lib/features/auth/login_controller.dart
Melakukan mekanisme enkapsulasi verifikasi identifikasi nama akun dan kata sandi statis, menampung proses penghitungan jumlah repetisi pelanggaran batas izin autentikasi gagal (*rate limiting logic*), dan memperbarui *state* sinyal penguncian.

### lib/features/auth/login_view.dart
Penyajian kolom validasi otorisasi. Bagian ini menerima manipulasi bentuk input string tekstual dari formulir serta mendiklerasikan antarmuka interupsi kesalahan validasi dan notifikasi waktu tunda kepada pengguna. 

### lib/features/home/home_view.dart
Menavigasikan hirarki topikal fitur pokok dari aplikasi secara umum. File *View* ini menjadi distributor transisi pengguna ke layar mode eksperimen PCD standar atau layar eksperimen pemantauan AI, beserta instruksi awal penyuntingannya.

### lib/features/ai_vision/models.dart
Menyediakan landasan kontraktual pembentukan tipe entri parameter *Bounding Box* pendeteksian target dan kode warna kustomisasi klasifikasinya dari *engine* *backend* ke tampilan atas sistem kordinat observasi di *UI*.

### lib/features/ai_vision/detection_painter.dart
Mendefinisikan *CustomPainter* guna menangani komputasi visual *Logical Pixels*. Ia akan merender ulang skala normalisasi luaran titik koordinat detektor *bounding-box*, menjadi vektor grafis dimensi antarmuka resolusi spesifik OS.

### lib/features/ai_vision/ai_vision_controller.dart
Sub-struktur kontrol *state* mode observasi AI; melakukan instansiasi akses *hardware* kamera, menghasilkan umpan data koordinat perulangan *(mock routine)* secara tertunda sesuai pergerakan sinyal perangkat, serta mendistribusikannya kembali.

### lib/features/ai_vision/ai_vision_view.dart
Antarmuka representasi lapisan atas dari komputasi pemantauan hasil luaran AI real-time, meniadakan beban status internal melainkan mewadahi penyajian UnifiedCameraView untuk sinkronisasi dengan status tangkapan sensor optik sistem operasi *mobile*.

### lib/features/camera/unified_camera_view.dart
Enkapsulasi kanvas sensor kamera tingkat menengah (*Generic Video Stream Widget*). Widget ini mengatur abstraksi respons *zoom scaling* perangkat keras, lampu *flash*, pemosisian tata letak lensa dinamis, perlakuan *live-filters*, hingga lapisan *overlay* komponen matriks komputasi detektor dalam skema integrasi umum.

### lib/features/camera/camera_overlay_processor.dart
Pengelola unit layanan perakitan buffer format byte. Modul ini menerjemahkan konstruksi matriks vektor UI pelacak deteksi ke representasi struktur bitmap standar piksel gambar sebelum disimpan langsung sebagai instrumen observasi solid berbasis file memori statis ke ROM perangkat seluler.

### lib/features/vision/opencv_models.dart
Spesifikasi kontrak entitas parameter Data Transfer Object (DTO) pada lingkungan eksplorasi citra, menentukan standar komutatif abstraksi hasil filter laporan dan sejarah interaksi lintas eksekusi, serta sumber material *pointer* masukan pada layanan komputasi tingkat mesin (*OpenCV Service*).

### lib/features/vision/opencv_service.dart
Penanganan fungsi integrasi native pemrosesan beban manipulasi numerik operasi matriks gambar melalui implementasi *OpenCV bindings*. Fitur kalkulasi mencakup transisi resolusi *grayscale*, perhitungan dan pendistribusian grafik *histogram*, operator logika ketetanggaan, spektrum *fourier* numerik frekuensi dasar (transformasi), serta kalkulasi komputasi statistik citra.

### lib/features/vision/vision_controller.dart
Struktur sentral pendelegasi operasi orkestrasi fungsional di lingkungan modul pengolahan gambar digital. Bertugas melepas dan memasang dependensi sumber aliran kamera, menangani pemanggilan I/O galeri penyimpanan piranti lokal (*file system*), serta menyalurkan objek *buffer bytes* untuk dilakukan uji parameter matriks teknis secara independen terhadap layer *service* relevan.

### lib/features/vision/vision_view.dart
Arsitektur penampang antarmuka lingkungan eksplorasi instrumen perbandingan visual manipulasi *OpenCV*. Komponen representasi ini menampung tombol pilihan filter, pengoperasian batas input ukuran citra spasial yang dikehendaki para pengguna empiris untuk memproses komputasi gambar numerik yang dihasilkan oleh VisionController.

### lib/features/vision/services/vision_camera_service.dart
Unit fungsional khusus yang mengabstraksi detail kompleks penyesuaian instrumen *hardware Camera API*; mengatur konfirmasi hak perizinan platform native, pengaturan profil lensa dasar (fokus koma eksposur absolut sensor medium), proses alokasi buffer tangkapan sensor piranti keras di peranti pemrosesan awal perangkat sebelum dialirkan ke antarmuka aplikasi.
