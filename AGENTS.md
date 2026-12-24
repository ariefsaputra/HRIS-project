# Panduan Proyek HRIS

## Stack

Repositori ini berisi dua aplikasi. Manifest proyek adalah sumber kebenaran
untuk versi dependency dan konfigurasi.

- **Web** (`web/`): PHP `^8.3`, Laravel `^13.17`, Inertia.js, React 19,
  TypeScript 7, Tailwind CSS 4, dan Vite 8. Versi persisnya tercantum di
  `web/composer.json` dan `web/package.json`.
- **Mobile** (`mobile/`): Flutter dengan Dart SDK `^3.12.1`, Riverpod 3, Dio,
  dan Material UI. Versi dependency tercantum di `mobile/pubspec.yaml`.
- **Database**: Laravel memakai koneksi yang dikonfigurasi lingkungan; tes
  PHPUnit menggunakan SQLite in-memory.

## Struktur Folder

### Web

- `web/app/Http/` — controller, middleware, Form Request, dan API Resource.
- `web/app/Models/` — model Eloquent.
- `web/app/Services/` — logika layanan domain.
- `web/routes/` — definisi route web, API, dan console.
- `web/database/` — migrations, factories, dan seeders.
- `web/resources/js/` — aplikasi React/Inertia, layout, dan halaman portal.
- `web/resources/css/` — stylesheet.
- `web/tests/` — tes PHPUnit unit dan feature.
- `web/docs/` — dokumentasi proyek dan API.

Ikuti juga `web/AGENTS.md` dan `web/CLAUDE.md` saat mengubah aplikasi web;
keduanya berisi aturan Laravel/PHP yang lebih terperinci.

### Mobile

- `mobile/lib/app/` — bootstrap aplikasi, router, dan navigasi.
- `mobile/lib/core/` — konfigurasi, jaringan, penyimpanan, tema, utilitas,
  dan widget bersama.
- `mobile/lib/features/` — fitur yang dikelompokkan berdasarkan domain.
- `mobile/lib/shared/` — kode lintas fitur.
- `mobile/test/` — tes Dart dan Flutter.
- `mobile/android/`, `mobile/ios/`, `mobile/windows/` — konfigurasi platform.

## Aturan Coding

- Pertahankan perubahan tetap terfokus dan ikuti pola serta struktur yang sudah
  ada di area yang diubah. Jangan menambah dependency tanpa persetujuan.
- **Web/PHP:** ikuti gaya Laravel; validasi input dengan Form Request, gunakan
  API Resource untuk representasi API, dan letakkan logika domain pada layanan
  yang sesuai. Gunakan tipe parameter dan return type yang eksplisit, serta
  kurung kurawal untuk semua control flow.
- **Web/TypeScript:** gunakan tipe yang jelas dan pertahankan pola komponen serta
  Inertia yang sudah ada; jangan menutupi masalah tipe dengan cast yang tidak
  perlu.
- **Mobile:** tempatkan kode pada fitur yang tepat dengan pemisahan data,
  repository/provider, dan presentation seperti yang digunakan fitur
  sejenis. Gunakan klien jaringan dan pola Riverpod yang sudah ada; pertahankan
  null-safety.
- Tambahkan atau perbarui tes untuk perubahan perilaku, dan jangan gunakan data
  HR sungguhan atau menyimpan rahasia di source control.
- Jangan mengedit hasil generate atau output build secara manual.

## Instruksi untuk Agen AI

- Sebelum mengubah kode, baca panduan ini dan instruksi yang berlaku di folder
  target. Untuk `web/`, baca `web/AGENTS.md` dan `web/CLAUDE.md`; untuk status
  aplikasi mobile, gunakan `mobile/README.md`.
- Verifikasi perilaku aktual di route, policy/middleware, service, tes, dan
  dokumentasi API sebelum menganggap suatu fitur tersedia. Route API yang ada
  tidak berarti fitur tersebut sudah tersedia di portal atau Flutter.
- Gunakan [use-case diagram dan matriks cakupan](web/docs/product/use-case-diagram.md)
  sebagai peta awal, bukan pengganti pemeriksaan kode. Dokumen tersebut
  membedakan cakupan backend dari UI yang sudah diterapkan.
- Pertahankan isolasi tenant: tenant aktif harus berasal dari membership
  terverifikasi di request context, bukan dipercaya dari body. Periksa
  otorisasi aktor dan kepemilikan resource pada setiap operasi; jangan
  melonggarkan policy, middleware, atau proteksi file privat.
- Jangan menebak perilaku yang belum dibuat atau mengaktifkan preview/sample
  sebagai data operasional. Untuk perubahan yang menyangkut aturan produk yang
  belum diputuskan, tanyakan sebelum mengubah kontrak atau perilaku.
- Jaga data pribadi HR, token, kredensial, dan koordinat presisi. Gunakan
  fixture sintetis; jangan kirim data sungguhan ke layanan eksternal atau
  menaruh rahasia di log, dokumentasi, maupun source control.
- Untuk perubahan perilaku, tambahkan tes terfokus yang mengikuti tes
  sejenis. Jalankan pemeriksaan terkecil yang relevan dan sebutkan hasil atau
  keterbatasan validasi secara jujur.
- Jangan jalankan migrasi atau tes destruktif terhadap database persisten.
  Tes konkurensi khusus database harus memakai database disposable sesuai
  instruksi pengujian modul terkait.

## Validasi

Jalankan perintah dari direktori aplikasi yang diubah:

- Web: `php artisan test` (atau `composer test`), `npm run build`; untuk
  perubahan PHP, jalankan `vendor/bin/pint --dirty --format agent`.
- Mobile: `flutter analyze` dan `flutter test`.

Laporkan jika validasi yang relevan tidak dapat dijalankan.
