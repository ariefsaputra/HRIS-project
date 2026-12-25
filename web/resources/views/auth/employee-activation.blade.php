<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="robots" content="noindex">
    <title>Aktivasi akun karyawan - Orvanta</title>
    <style>
        * { box-sizing: border-box; }
        body { margin: 0; background: #f7f8f5; color: #21372e; font: 16px/1.6 system-ui, sans-serif; }
        main { max-width: 480px; margin: 0 auto; padding: 32px 20px 48px; }
        .brand { color: #174e40; font-size: 1.4rem; font-weight: 700; }
        h1 { margin: 24px 0 8px; font-size: 1.7rem; line-height: 1.25; }
        h2 { margin: 0 0 4px; font-size: 1.15rem; }
        p { margin: 0 0 12px; }
        .muted { color: #5c6f64; font-size: .92rem; }
        .card { margin-top: 20px; padding: 20px; border: 1px solid #dbe3da; border-radius: 16px; background: #fff; }
        .notice { border-color: #b9d3b4; background: #edf4eb; }
        label { display: block; margin: 14px 0 6px; font-size: .92rem; font-weight: 600; }
        input { width: 100%; height: 48px; padding: 0 14px; border: 1px solid #b9c6bb; border-radius: 12px; background: #fff; color: inherit; font: inherit; }
        input:focus-visible, button:focus-visible { outline: 3px solid #8fb99b; outline-offset: 1px; }
        button { width: 100%; min-height: 48px; margin-top: 20px; border: 0; border-radius: 12px; background: #174e40; color: #fff; font: inherit; font-weight: 600; cursor: pointer; }
        .error { margin: 6px 0 0; color: #b42318; font-size: .92rem; }
    </style>
</head>
<body>
    <main>
        <div class="brand">orvanta.</div>

        @if ($state === 'accepted')
            <h1>Akun Anda sudah aktif</h1>
            <p>Buka aplikasi Orvanta di ponsel, lalu masuk dengan email dan kata sandi Anda.</p>
        @elseif ($state !== 'open')
            <h1>Undangan tidak berlaku</h1>
            <p>Tautan ini sudah kedaluwarsa, diganti dengan undangan baru, atau dibatalkan.</p>
            <p>Buka email undangan yang terbaru. Jika tidak ada, minta HR perusahaan Anda mengirim undangan baru.</p>
        @else
            <h1>Aktifkan akun karyawan</h1>

            @if (session('registered'))
                <div class="card notice" role="status">
                    <h2>Periksa email Anda</h2>
                    <p>Jika email ini belum punya akun, kami mengirim tautan verifikasi yang berlaku 60 menit. Buka tautan itu, lalu kembali ke halaman ini untuk langkah 2.</p>
                    <p class="muted">Halaman ini bisa dibuka lagi dari email undangan. Jika tidak ada email verifikasi, mungkin Anda sudah punya akun. Langsung lanjutkan ke langkah 2.</p>
                </div>
            @else
                <p>Ada dua langkah: buat akun, lalu aktifkan setelah email Anda diverifikasi.</p>
                <section class="card" aria-labelledby="register-title">
                    <h2 id="register-title">1. Buat akun</h2>
                    <p class="muted">Lewati langkah ini jika email Anda sudah punya akun Orvanta.</p>
                    <form method="POST" action="{{ $registerUrl }}">
                        @csrf
                        <label for="name">Nama lengkap</label>
                        <input id="name" name="name" value="{{ old('name') }}" autocomplete="name" maxlength="255" required @error('name', 'register') aria-invalid="true" aria-describedby="name-error" @enderror>
                        @error('name', 'register') <p class="error" id="name-error" role="alert">{{ $message }}</p> @enderror
                        <label for="new-password">Kata sandi baru</label>
                        <input id="new-password" name="password" type="password" autocomplete="new-password" minlength="12" maxlength="255" required aria-describedby="password-hint @error('password', 'register') new-password-error @enderror">
                        <p class="muted" id="password-hint">Minimal 12 karakter.</p>
                        @error('password', 'register') <p class="error" id="new-password-error" role="alert">{{ $message }}</p> @enderror
                        <label for="password-confirmation">Ulangi kata sandi baru</label>
                        <input id="password-confirmation" name="password_confirmation" type="password" autocomplete="new-password" minlength="12" maxlength="255" required>
                        <button type="submit">Buat akun</button>
                    </form>
                </section>
            @endif

            <section class="card" aria-labelledby="activate-title">
                <h2 id="activate-title">2. Aktifkan akun</h2>
                <p class="muted">Isi setelah email Anda diverifikasi.</p>
                <form method="POST" action="{{ $activateUrl }}">
                    @csrf
                    <label for="email">Email</label>
                    <input id="email" name="email" type="email" value="{{ old('email') }}" autocomplete="username" maxlength="255" required @error('email', 'activate') aria-invalid="true" aria-describedby="email-error" @enderror>
                    @error('email', 'activate') <p class="error" id="email-error" role="alert">{{ $message }}</p> @enderror
                    <label for="password">Kata sandi</label>
                    <input id="password" name="password" type="password" autocomplete="current-password" maxlength="255" required @error('password', 'activate') aria-invalid="true" aria-describedby="password-error" @enderror>
                    @error('password', 'activate') <p class="error" id="password-error" role="alert">{{ $message }}</p> @enderror
                    <button type="submit">Aktifkan akun</button>
                </form>
            </section>
        @endif
    </main>
</body>
</html>
