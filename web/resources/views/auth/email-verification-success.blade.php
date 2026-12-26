@extends('auth.layout')
@section('title', 'Email terverifikasi')

@section('content')
    <h1>Email terverifikasi</h1>
    <p>Alamat email Anda sudah terverifikasi.</p>
    <div class="card">
        <h2>Owner atau HR</h2>
        <p><a href="{{ route('login') }}">Masuk ke portal</a></p>
        <h2>Karyawan yang diundang</h2>
        <p>Buka kembali email undangan dan selesaikan langkah 2, "Aktifkan akun".</p>
    </div>
@endsection
