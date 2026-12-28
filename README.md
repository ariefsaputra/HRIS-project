# ORVANTA HRIS

ORVANTA HRIS adalah sistem Human Resource Information System yang terdiri
dari backend dan portal web berbasis Laravel serta aplikasi Flutter untuk
perangkat mobile. Sistem mendukung banyak perusahaan (tenant); akses data
selalu mengikuti membership dan role pengguna pada tenant yang dipilih.

> **Status:** kemampuan backend lebih luas daripada antarmuka yang sudah
> tersedia. Beberapa halaman portal masih menggunakan data contoh, sementara
> beberapa fitur Flutter hanya mendukung baca atau belum tersedia. Periksa
> [matriks fitur dan use-case](web/docs/product/use-case-diagram.md) sebelum
> menganggap suatu fitur siap digunakan.

## Komponen dan teknologi

| Komponen | Stack |
|---|---|
| Backend dan API | PHP 8.5+, Laravel `^13.17`, Laravel Sanctum |
| Portal web | Inertia.js, React 19, TypeScript 7, Tailwind CSS 4, Vite 8 |
| Aplikasi mobile | Flutter, Dart SDK `^3.12.1`, Riverpod 3, Dio |
| Database | MySQL sesuai konfigurasi lingkungan; PHPUnit memakai SQLite in-memory |

Versi dependency dan konfigurasi lengkap tercantum di `web/composer.json`,
`web/package.json`, dan `mobile/pubspec.yaml`.

## Fitur utama

Kapabilitas backend/API mencakup:

- Registrasi, verifikasi email, autentikasi, pemilihan konteks tenant, dan
  undangan serta tautan akun karyawan.
- Data karyawan, struktur organisasi, kontrak, dokumen privat, foto, dan impor
  karyawan melalui CSV.
- Absensi dengan validasi lokasi, clock-in/out, foto, shift, jadwal, konfigurasi
  tenant, dan ringkasan laporan.
- Permohonan dan persetujuan cuti/lembur serta pengelolaan saldo cuti manual.
- Histori gaji dan pengelolaan slip gaji.

Ketersediaan fitur pada UI berbeda menurut platform. Portal karyawan dan
konfigurasi absensi tertentu sudah memakai data nyata; halaman portal lain
masih berupa contoh. Flutter mendukung beberapa alur karyawan dan admin,
termasuk absensi dengan selfie/GPS, tetapi sejumlah alur masih read-only atau
belum dibuat. Lihat [matriks cakupan lengkap](web/docs/product/use-case-diagram.md).

## Struktur repositori

```text
.
├── AGENTS.md                 # Panduan coding dan instruksi agen AI
├── web/                      # Laravel API dan portal Inertia
│   ├── app/                  # Controller, model, service, middleware
│   ├── database/             # Migration, factory, dan seeder
│   ├── docs/                 # Dokumentasi produk, API, dan operasi
│   ├── resources/            # Halaman React dan stylesheet
│   ├── routes/               # Route web dan API
│   └── tests/                # Tes PHPUnit
└── mobile/                   # Aplikasi Flutter
    ├── lib/app/              # Bootstrap dan navigasi
    ├── lib/core/             # Jaringan, konfigurasi, tema, dan utilitas
    ├── lib/features/         # Fitur berdasarkan domain
    └── test/                 # Tes Flutter
```

## Menjalankan aplikasi web secara lokal

### Prasyarat

- PHP 8.5 atau lebih baru dan Composer. `web/composer.json` saat ini
  mendeklarasikan constraint kompatibilitas `^8.3`.
- Node.js/npm.
- MySQL lokal atau database development **kosong dan khusus untuk proyek ini**.

### Instalasi

Jalankan dari PowerShell di root repositori:

```powershell
Set-Location web
composer install
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
```

Sebelum menjalankan migrasi, edit `web/.env` dan pastikan `DB_CONNECTION`,
`DB_HOST`, `DB_PORT`, `DB_DATABASE`, `DB_USERNAME`, dan `DB_PASSWORD` menunjuk
ke database development disposable yang benar. Jangan gunakan database
produksi atau database yang berisi data penting. Setelah konfigurasi database
diperiksa:

```powershell
php artisan key:generate
php artisan migrate
npm install --ignore-scripts
```

Jalankan backend dan Vite di dua terminal PowerShell yang berbeda. Perintah
pertama dijalankan dari `web/`:

```powershell
php artisan serve --host=0.0.0.0 --port=8080
```

Terminal kedua juga dari `web/`:

```powershell
npm run dev
```

Portal tersedia di `http://127.0.0.1:8080/portal`. Untuk registrasi dan
verifikasi email, konfigurasi mailer development yang sesuai; jangan
mengirim email percobaan ke alamat sungguhan tanpa persetujuan. Lihat
[panduan operasi outbox email](web/docs/development/email-outbox-operations.md)
untuk pemrosesan email latar belakang.

### Data demo (opsional)

Seeder simulasi hanya ditujukan untuk lingkungan `local` atau `testing`.
Ikuti petunjuk dan perlindungan database di bagian **Local simulation data**
pada [dokumentasi web](web/README.md). Jangan jalankan seeder terhadap data
produksi.

## Menjalankan aplikasi mobile

### Prasyarat

- Flutter dengan Dart SDK yang memenuhi constraint di `mobile/pubspec.yaml`.
- Untuk Android, JDK 21 diperlukan oleh konfigurasi MapLibre yang digunakan.
- Perangkat/emulator dan backend lokal yang sedang berjalan.

Jalankan dari PowerShell:

```powershell
Set-Location mobile
flutter pub get
flutter run
```

Alamat API bawaan adalah `http://127.0.0.1:8080/api/v1`. Gunakan alamat lain
tanpa mengubah kode lewat `--dart-define`:

```powershell
# Android Emulator
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080/api/v1
# Ponsel di Wi-Fi yang sama; ganti dengan IP LAN komputer
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8080/api/v1
```

Domain Laragon seperti `http://absensi.test` hanya dikenali komputer itu
sendiri, bukan ponsel. Cara membuat rilis Android ada di
[panduan mobile](mobile/README.md#rilis-android).

Peta lokasi memakai OpenFreeMap tanpa key. Pencarian tempat memerlukan
konfigurasi Overpass yang dijelaskan di [panduan mobile](mobile/README.md). Key yang ditanam di aplikasi
dapat diekstrak; gunakan key terbatas dan jangan pernah memasukkan secret
server-side.

## Tes dan build

Jalankan perintah dari direktori aplikasi yang terkait.

**Backend dan portal web** (`web/`):

```powershell
npm run build
php artisan test
```

Jalankan build lebih dulu karena tes portal membaca manifest Vite.

Untuk perubahan PHP, format file yang berubah dengan:

```powershell
vendor/bin/pint --dirty --format agent
```

**Flutter** (`mobile/`):

```powershell
flutter analyze
flutter test
```

Tes backend memakai database SQLite in-memory sesuai `web/phpunit.xml`.
Jangan mengarahkan tes atau migrasi ke database development yang berisi data
penting. Tes integrasi MySQL khusus harus mengikuti panduan modul dan memakai
database disposable.

## Dokumentasi

- [Instruksi coding dan agen AI](AGENTS.md)
- [Use-case diagram dan status fitur per platform](web/docs/product/use-case-diagram.md)
- [Dokumentasi backend/API web](web/README.md)
- [Dokumentasi aplikasi Flutter](mobile/README.md)
- [Spesifikasi OpenAPI](web/docs/api/openapi.yaml)
- [Dokumentasi API](web/docs/api/README.md)
