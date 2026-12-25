@extends('auth.layout')
@section('title', 'Atur ulang kata sandi')

@section('content')
    <h1>Buat kata sandi baru</h1>
    <p>Setelah disimpan, semua perangkat akan dikeluarkan dari akun Anda.</p>
    @error('token') <p class="error" role="alert">{{ $message }} <a href="{{ route('password.request', absolute: false) }}">Minta tautan baru</a></p> @enderror
    <form class="card" method="POST" action="{{ route('password.update', absolute: false) }}">
        @csrf
        <input type="hidden" name="token" value="{{ $token }}">
        <label for="email">Email</label>
        <input id="email" name="email" type="email" value="{{ old('email', $email) }}" autocomplete="username" maxlength="255" required @error('email') aria-invalid="true" aria-describedby="email-error" @enderror>
        @error('email') <p class="error" id="email-error" role="alert">{{ $message }}</p> @enderror
        <label for="password">Kata sandi baru</label>
        <input id="password" name="password" type="password" autocomplete="new-password" minlength="12" maxlength="255" required aria-describedby="password-hint @error('password') password-error @enderror">
        <p class="muted" id="password-hint">Minimal 12 karakter.</p>
        @error('password') <p class="error" id="password-error" role="alert">{{ $message }}</p> @enderror
        <label for="password-confirmation">Ulangi kata sandi baru</label>
        <input id="password-confirmation" name="password_confirmation" type="password" autocomplete="new-password" minlength="12" maxlength="255" required>
        <button type="submit">Simpan kata sandi</button>
    </form>
@endsection
