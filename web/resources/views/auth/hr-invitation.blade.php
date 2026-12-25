@extends('auth.layout')
@section('title', 'Undangan pengguna HR')

@section('content')
    @if (session('accepted'))
        <h1>Akses HR sudah aktif</h1>
        <p><a href="{{ route('login', absolute: false) }}">Masuk ke portal</a> dengan email dan kata sandi Anda.</p>
    @elseif ($invitation === null)
        <h1>Undangan tidak berlaku</h1>
        <p>Tautan ini sudah dipakai, kedaluwarsa, diganti, atau dibatalkan. Minta pemilik perusahaan mengirim undangan baru.</p>
    @else
        <h1>Menjadi pengguna HR</h1>
        <p>Anda diundang mengelola data HR <strong>{{ $invitation->tenant->name }}</strong> dengan email <strong>{{ $invitation->email }}</strong>.</p>
        <form class="card" method="POST" action="{{ $acceptUrl }}">
            @csrf
            <input type="hidden" name="username" value="{{ $invitation->email }}" autocomplete="username">
            @if ($hasAccount)
                <p>Email ini sudah punya akun Orvanta. Isi kata sandinya untuk menerima undangan.</p>
                <label for="password">Kata sandi</label>
                <input id="password" name="password" type="password" autocomplete="current-password" maxlength="255" required @error('password') aria-invalid="true" aria-describedby="password-error" @enderror>
                @error('password') <p class="error" id="password-error" role="alert">{{ $message }}</p> @enderror
                <p><a href="{{ route('password.request', absolute: false) }}">Lupa kata sandi?</a></p>
            @else
                <label for="name">Nama lengkap</label>
                <input id="name" name="name" value="{{ old('name') }}" autocomplete="name" maxlength="255" required @error('name') aria-invalid="true" aria-describedby="name-error" @enderror>
                @error('name') <p class="error" id="name-error" role="alert">{{ $message }}</p> @enderror
                <label for="password">Kata sandi baru</label>
                <input id="password" name="password" type="password" autocomplete="new-password" minlength="12" maxlength="255" required aria-describedby="password-hint @error('password') password-error @enderror">
                <p class="muted" id="password-hint">Minimal 12 karakter.</p>
                @error('password') <p class="error" id="password-error" role="alert">{{ $message }}</p> @enderror
                <label for="password-confirmation">Ulangi kata sandi baru</label>
                <input id="password-confirmation" name="password_confirmation" type="password" autocomplete="new-password" minlength="12" maxlength="255" required>
            @endif
            <button type="submit">Terima undangan</button>
        </form>
    @endif
@endsection
