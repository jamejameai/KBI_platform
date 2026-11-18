@props(['title' => null, 'description' => null])
<!DOCTYPE html>
<html lang="{{ app()->getLocale() }}">
<head>
    @include('partials.head', ['title' => $title, 'description' => $description])
    <meta name="robots" content="noindex">
</head>
<body class="min-h-screen bg-mist">
{{ $slot }}
<x-toasts />
</body>
</html>
