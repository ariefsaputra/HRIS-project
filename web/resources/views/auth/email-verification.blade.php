@extends('auth.layout')
@section('title', 'Verifikasi email')

@section('content')
    <h1>Verifikasi email Anda</h1>
    <p>Lanjutkan hanya jika Anda membuat akun Orvanta dengan alamat email ini.</p>
    <form method="POST" action="{{ url()->full() }}">
        @csrf
        <button type="submit">Verifikasi email</button>
    </form>
@endsection
