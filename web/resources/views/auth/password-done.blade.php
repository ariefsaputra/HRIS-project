@extends('auth.layout')
@section('title', 'Kata sandi tersimpan')

@section('content')
    <h1>Kata sandi baru tersimpan</h1>
    <p>Karyawan: buka aplikasi Orvanta di ponsel, lalu masuk dengan kata sandi baru.</p>
    <p>Owner dan HR: <a href="{{ route('login', absolute: false) }}">masuk ke portal</a>.</p>
@endsection
