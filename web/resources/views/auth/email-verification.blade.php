<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Verifikasi email - Orvanta</title>
</head>
<body>
    <main>
        <h1>Verifikasi email Anda</h1>
        <p>Lanjutkan hanya jika Anda membuat akun Orvanta dengan alamat email ini.</p>
        <form method="POST" action="{{ url()->full() }}">
            @csrf
            <button type="submit">Verifikasi email</button>
        </form>
    </main>
</body>
</html>
