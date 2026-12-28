# Diagram Use Case HRIS

Dokumen ini merangkum kapabilitas backend HRIS dan ketersediaan UI yang
terverifikasi di repository. Diagram menggambarkan use case yang didukung oleh
API/backend; diagram **tidak** berarti setiap use case sudah memiliki layar
web atau mobile.

```mermaid
flowchart LR
    Visitor[/"Pengunjung"/]
    Owner[/"Owner"/]
    HR[/"HR"/]
    Employee[/"Karyawan dengan akun tertaut"/]
    Mail[[Penyedia email]]
    Worker[[Worker outbox]]
    Device[[Kamera dan GPS perangkat]]
    Maps[[Penyedia peta dan geocoding]]

    subgraph HRIS["Sistem HRIS — Web, API, dan Flutter"]
        direction TB

        subgraph Access["Akun dan tenant"]
            direction LR
            Register(("Daftar akun, tenant, dan owner"))
            Verify(("Verifikasi email dan minta kirim ulang"))
            Login(("Login dan logout"))
            Membership(("Lihat tenant dan pilih konteks request"))
            Invitation(("Kelola undangan dan tautan akun karyawan"))
            AcceptInvitation(("Daftar melalui dan terima undangan karyawan"))
        end

        subgraph People["Data karyawan dan organisasi"]
            direction LR
            BrowsePeople(("Cari dan lihat data karyawan"))
            CreatePeople(("Buat karyawan"))
            MaintainPeople(("Ubah profil, status, dan arsipkan karyawan"))
            Assignment(("Catat histori penugasan karyawan"))
            ContractRead(("Lihat riwayat kontrak"))
            ContractManage(("Kelola kontrak kerja"))
            FilesRead(("Lihat foto dan metadata dokumen yang diizinkan"))
            FilesManage(("Kelola foto dan dokumen privat"))
            Import(("Unduh template dan impor CSV"))
            Organization(("Kelola profil perusahaan, departemen, jabatan, lokasi"))
        end

        subgraph Attendance["Absensi"]
            direction LR
            Clock(("Lihat status dan clock-in / clock-out"))
            AttendanceHistory(("Lihat histori dan foto absensi"))
            EmployeeProfile(("Lihat profil dan status tautan akun"))
            AttendanceAdmin(("Lihat rekap dan catatan absensi"))
            AttendanceSetup(("Kelola kebijakan, lokasi, shift, dan jadwal"))
            AttendanceAssignments(("Kelola default dan penugasan absensi"))
        end

        subgraph Leave["Cuti"]
            direction LR
            LeaveSelf(("Lihat saldo dan ajukan / batalkan cuti"))
            LeaveView(("Lihat permohonan cuti"))
            LeaveDecision(("Putuskan permohonan cuti"))
            LeaveConfig(("Kelola jenis cuti dan alur persetujuan"))
            LeaveBalance(("Atur saldo cuti dan alokasinya"))
            LeaveReassign(("Tugaskan ulang approver cuti"))
        end

        subgraph Overtime["Lembur"]
            direction LR
            OvertimeSelf(("Ajukan, lihat, dan batalkan lembur"))
            OvertimeForEmployee(("Ajukan lembur untuk karyawan"))
            OvertimeView(("Lihat permohonan lembur"))
            OvertimeDecision(("Putuskan permohonan lembur"))
            OvertimeConfig(("Kelola alur persetujuan lembur"))
        end

        subgraph Payroll["Penggajian dan laporan"]
            direction LR
            PayslipSelf(("Lihat dan unduh slip gaji sendiri"))
            PayrollAdmin(("Buat, ubah, terbitkan, dan unduh slip gaji"))
            Salary(("Kelola histori gaji dan versi hari kerja payroll"))
            Reports(("Lihat ringkasan dashboard dan laporan"))
        end

        subgraph Notifications["Notifikasi"]
            direction LR
            NotificationSelf(("Lihat dan tandai notifikasi dibaca"))
            AnnouncementManage(("Kirim dan batalkan pengumuman atau pengingat"))
            AnnouncementSelf(("Baca pengumuman untuk diri sendiri"))
            DeliveryIssue(("Periksa masalah pengiriman notifikasi"))
            DeliverEmail(("Kirim email verifikasi, undangan, dan notifikasi"))
        end
    end

    Visitor --> Register
    Visitor --> Verify
    Visitor --> Login
    Visitor --> AcceptInvitation
    Employee --> Verify
    Employee --> Login
    Employee --> Membership
    Owner --> Membership
    HR --> Membership
    Owner --> Invitation

    HR --> BrowsePeople
    Owner --> BrowsePeople
    HR --> CreatePeople
    Owner --> CreatePeople
    Owner --> MaintainPeople
    Owner --> Assignment
    Owner --> ContractRead
    HR --> ContractRead
    Owner --> ContractManage
    Owner --> FilesRead
    HR --> FilesRead
    Owner --> FilesManage
    Owner --> Import
    Owner --> Organization

    Employee --> Clock
    Employee --> AttendanceHistory
    Employee --> EmployeeProfile
    HR --> AttendanceAdmin
    Owner --> AttendanceAdmin
    HR --> AttendanceSetup
    Owner --> AttendanceSetup
    HR --> AttendanceAssignments
    Owner --> AttendanceAssignments
    Employee --> LeaveSelf
    HR --> LeaveView
    Owner --> LeaveView
    Owner --> LeaveDecision
    Owner --> LeaveConfig
    Owner --> LeaveBalance
    Owner --> LeaveReassign
    Employee --> OvertimeSelf
    Owner --> OvertimeForEmployee
    HR --> OvertimeView
    Owner --> OvertimeView
    Owner --> OvertimeDecision
    Owner --> OvertimeConfig
    Employee --> PayslipSelf
    Owner --> PayrollAdmin
    Owner --> Salary
    HR --> Reports
    Owner --> Reports
    Employee --> NotificationSelf
    Employee --> AnnouncementSelf
    HR --> AnnouncementManage
    Owner --> AnnouncementManage
    Owner --> DeliveryIssue

    Register -.->|antrekan| DeliverEmail
    Verify -.->|antrekan| DeliverEmail
    Invitation -.->|antrekan| DeliverEmail
    Worker --> DeliverEmail
    Mail --> DeliverEmail
    Clock --> Device
    AttendanceSetup --> Maps
```

## Batas akses penting

- Pendaftaran membuat akun owner dan tenant pertama. Karyawan baru tidak
  otomatis memiliki akun; undangan dan tautan akun adalah alur terpisah.
- HR memiliki akses terbatas dibanding owner. Contohnya, HR dapat melihat dan
  membuat karyawan tetapi tidak mengubah status atau mengarsipkannya. Akses ke
  data kontrak dan dokumen juga berbeda menurut operasi. Otorisasi aktual pada
  route/policy tetap menjadi sumber kebenaran.
- Akses karyawan memerlukan akun yang tertaut ke karyawan dan membership tenant
  yang berlaku. Data self-service hanya untuk karyawan yang sedang login.
- Pemilihan `X-Tenant-ID` hanya memilih konteks request; server tetap wajib
  memverifikasi membership dan otorisasi resource pada setiap request.
- Diagram tidak memasukkan fitur mobile-workforce yang masih berupa desain,
  maupun aksi portal yang hanya berupa contoh atau preview.

## Cakupan backend dan antarmuka

| Area | Backend/API | Portal web | Flutter |
|---|---|---|---|
| Akun dan tenant | Registrasi, verifikasi email, login/token, membership tenant, konteks tenant, undangan dan tautan akun, lupa dan ganti kata sandi, pengguna HR, serta penonaktifan akses karyawan tersedia. | Login berbasis session, lupa kata sandi, pengelolaan pengguna HR dan akses karyawan oleh owner, verifikasi email, aktivasi akun dari undangan, serta kirim, kirim ulang, dan batalkan undangan oleh owner tersedia. | Login, pemilihan multi-tenant, lupa dan ganti kata sandi, serta pengelolaan pengguna HR oleh owner tersedia. |
| Data karyawan | CRUD sesuai role, status/arsip, assignment, kontrak, dokumen/foto privat, berbagi dokumen ke karyawan, dan impor CSV tersedia di API. | Daftar, profil bertab, dan pembuatan memakai data tenant nyata; perubahan/status/arsip, foto, dan impor CSV hanya owner (HR melihat foto). | Daftar, detail, dan pembuatan tersedia; edit profil owner, riwayat tertentu read-only; karyawan melihat profil dan kontraknya serta membuka dokumen yang dibagikan; owner membuka dokumen karyawan; impor CSV dilakukan di portal. |
| Organisasi | API profil perusahaan, departemen, jabatan, dan lokasi kerja tersedia dengan batas role. | Owner mengelola profil perusahaan, departemen, jabatan, dan lokasi kerja; HR hanya melihat. | Daftar departemen/jabatan read-only; perubahan organisasi belum tersedia. |
| Absensi | Konfigurasi, shift/jadwal, penugasan, status, clock commands, histori/foto, laporan, penutupan otomatis absensi tanpa absen pulang, koreksi jam pulang oleh owner, pengajuan koreksi oleh karyawan, jadwal pribadi, serta rekap ketidakhadiran tersedia di backend/API. | Catatan absensi dan keputusan pengajuan koreksi memakai data nyata; pengaturan default absensi dan lokasi tertentu memakai backend nyata. | Status, clock-in/out dengan selfie/GPS, histori, jadwal shift, rekap bulanan, dan pengajuan koreksi jam pulang tersedia. Owner dan HR dapat mengatur lokasi tambahan per karyawan, yang berlaku saat absen masuk dan pulang untuk shift dengan jam tetap, dan dapat memberi jadwal khusus per karyawan. Konfigurasi kerja tersedia terbatas. |
| Cuti | Pengajuan, pembatalan, alur approval, keputusan, reassignment, jenis cuti, saldo manual atau otomatis per tahun, sisa terbawa, dan hari libur perusahaan tersedia. | Daftar permohonan dan keputusan owner memakai data nyata; HR hanya melihat. Owner mengatur jenis cuti, saldo, alur approval, dan hari libur; reassignment belum tersedia di UI. | Karyawan dapat mengajukan, memantau, dan membatalkan cuti. Owner memutuskan permohonan dan mengatur hari libur; HR hanya melihat. |
| Lembur | Pengajuan, pembatalan, workflow, dan keputusan tersedia di backend/API. | Daftar permohonan dan keputusan owner memakai data nyata; HR hanya melihat. Owner mengatur alur approval; penugasan lembur belum tersedia di UI. | Karyawan dapat mengajukan, memantau, dan membatalkan lembur. Owner memutuskan permohonan; HR hanya melihat. |
| Payroll | Histori gaji, versi hari kerja, pembuatan/perubahan/publikasi slip, upah lembur, BPJS, PPh 21, PDF, dan ringkasan tersedia di backend/API. | Owner mengatur penggajian serta menghitung, menerbitkan, dan mengunduh slip; HR melihat daftar slip. | Karyawan melihat rincian slipnya dan membuka PDF; admin hanya melihat daftar slip. |
| Laporan dan notifikasi | Endpoint ringkasan laporan serta daftar/baca notifikasi tersedia. | Dashboard dan laporan bulanan memakai data nyata, termasuk rekap kehadiran per karyawan. | Ringkasan laporan terbatas; dashboard admin menampilkan kehadiran hari ini, pengajuan terbaru, dan agenda; notifikasi terbaru dapat dibaca dan dibuka. Push notification Android untuk karyawan memakai Firebase dan belum diuji di ponsel. |

### Sumber pemeriksaan

- Route backend: `web/routes/api.php` dan `web/routes/web.php`.
- Kontrak endpoint: `web/docs/api/openapi.yaml` dan dokumen di
  `web/docs/api/`.
- Batas fitur UI: `web/README.md` dan `mobile/README.md`.
- Aturan perilaku domain dan keamanan: `web/docs/architecture/`,
  `web/docs/security/`, dan `web/docs/product/`.

Perbarui diagram dan matriks ini saat kapabilitas atau status UI berubah.
Sebutkan secara eksplisit apakah perubahan tersedia di backend, portal, Flutter,
atau lebih dari satu lapisan.
