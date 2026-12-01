{{--
  Log-in / sign-up card: video panel + form. Same card on the /login and /register pages and in the site pop-up.
  Usage: <x-auth.card> <x-slot:media> <x-auth.media … /> </x-slot:media> form… </x-auth.card>
--}}
<div {{ $attributes->merge(['class' => 'auth-card']) }}>
    <div class="auth-card-media">{{ $media }}</div>
    <div class="auth-card-body">{{ $slot }}</div>
</div>
