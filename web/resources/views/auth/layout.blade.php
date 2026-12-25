<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="robots" content="noindex">
    <title>@yield('title') - Orvanta</title>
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
        .notice { margin-bottom: 20px; border-color: #b9d3b4; background: #edf4eb; }
        label { display: block; margin: 14px 0 6px; font-size: .92rem; font-weight: 600; }
        input { width: 100%; height: 48px; padding: 0 14px; border: 1px solid #b9c6bb; border-radius: 12px; background: #fff; color: inherit; font: inherit; }
        input:focus-visible, button:focus-visible { outline: 3px solid #8fb99b; outline-offset: 1px; }
        button { width: 100%; min-height: 48px; margin-top: 20px; border: 0; border-radius: 12px; background: #174e40; color: #fff; font: inherit; font-weight: 600; cursor: pointer; }
        a { color: #174e40; font-weight: 600; }
        .error { margin: 6px 0 0; color: #b42318; font-size: .92rem; }
    </style>
</head>
<body>
    <main>
        <div class="brand">orvanta.</div>
        @yield('content')
    </main>
</body>
</html>
