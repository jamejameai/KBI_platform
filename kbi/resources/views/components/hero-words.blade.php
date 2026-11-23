{{--
    Headline words for the hero intro: each word rises out of a soft blur, one after another.
    Decorative copy — the h1 also carries the plain text for screen readers and search engines.
    --d is each word's delay in ms: the first word starts at start + step.
--}}
@props(['text', 'start' => 120, 'step' => 70])
<span class="hero-words" aria-hidden="true">@foreach (preg_split('/\s+/u', trim($text)) as $i => $word)<span class="hero-word" style="--d: {{ $start + ($i + 1) * $step }}">{{ $word }}</span>{{ $loop->last ? '' : ' ' }}@endforeach</span>
