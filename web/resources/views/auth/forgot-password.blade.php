@extends('auth.layout')
@section('title', 'Lupa kata sandi')

@section('content')
    <h1>Lupa kata sandi</h1>
    @if (session('requested'))
        <div class="card notice" role="status">
            <h2>Periksa email Anda</h2>
            <p>Jika email itu punya akun Orvanta yang aktif, kami mengirim tautan untuk mengatur ulang kata sandi. Tautannya berlaku {{ config('auth.passwords.users.expire') }} menit.</p>
        </div>
    @endif
    <p>Isi email akun Anda. Kami akan mengirim tautan untuk membuat kata sandi baru.</p>
    <form class="card" method="POST" action="{{ route('password.email', absolute: false) }}">
        @csrf
        <label for="email">Email</label>
        <input id="email" name="email" type="email" value="{{ old('email') }}" autocomplete="username" maxlength="255" required @error('email') aria-invalid="true" aria-describedby="email-error" @enderror>
        @error('email') <p class="error" id="email-error" role="alert">{{ $message }}</p> @enderror
        <button type="submit">Kirim tautan</button>
    </form>
@endsection
