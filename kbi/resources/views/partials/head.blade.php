<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="csrf-token" content="{{ csrf_token() }}">
<title>{{ isset($title) && $title ? $title.' · KBI' : 'KBI — Khmer Business Intelligence' }}</title>
<meta name="description" content="{{ $description ?? __('KBI is the all-in-one business platform for Cambodian shops: sales, inventory, digital menu ordering, finance and an AI assistant — in Khmer and English.') }}">
<meta name="theme-color" content="#ffffff">
<link rel="icon" type="image/png" href="{{ asset('favicon.png') }}">
<link rel="apple-touch-icon" href="{{ asset('images/kbi-logo-192.png') }}">
@isset($canonical)<link rel="canonical" href="{{ $canonical }}">@endisset
@isset($og)
    <meta property="og:type" content="website">
    <meta property="og:title" content="{{ $title ?? 'KBI' }}">
    <meta property="og:description" content="{{ $description ?? '' }}">
    <meta property="og:image" content="{{ $og }}">
@endisset
@vite(['resources/css/app.css', 'resources/js/app.js'])
