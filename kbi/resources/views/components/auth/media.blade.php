{{--
  Video panel of the auth card: short, silent clips of KBI at work, each with its caption. Everything stays in the DOM
  (wire:ignore, so Livewire never resets a playing video); resources/js/auth/media.js cross-fades to the slide named by
  `data-active` (set by Livewire per step, or straight from the page, e.g. when a business type is tapped) and plays it
  only while it is on screen. Posters load only when their slide is shown. Decorative, so hidden from screen readers.
  Slide: ['video' => 'story-order', 'pos' => object-position, 'title' => …, 'sub' => …]
  Files: public/videos/<video>.webm|.mp4, poster <video>-start.jpg (first frame), still <video>-end.jpg (reduced motion).
--}}
@props(['slides', 'active' => 0])
<div class="auth-media" aria-hidden="true" x-data="kbiAuthMedia" data-active="{{ $active }}">
    <div class="auth-media-frame" wire:ignore>
        @foreach ($slides as $i => $slide)
            <div class="auth-slide {{ $i === $active ? 'is-active' : '' }}">
                <video muted playsinline preload="none" disablepictureinpicture disableremoteplayback tabindex="-1"
                       data-poster="{{ asset('videos/'.$slide['video'].'-start.jpg') }}" data-still="{{ asset('videos/'.$slide['video'].'-end.jpg') }}"
                       style="object-position: {{ $slide['pos'] ?? '50% 50%' }}">
                    <source src="{{ asset('videos/'.$slide['video'].'.webm') }}" type="video/webm">
                    <source src="{{ asset('videos/'.$slide['video'].'.mp4') }}" type="video/mp4">
                </video>
            </div>
        @endforeach
    </div>
    <div class="auth-captions" wire:ignore>
        @foreach ($slides as $i => $slide)
            <div class="auth-caption {{ $i === $active ? 'is-active' : '' }}">
                <p class="auth-caption-title">{{ $slide['title'] }}</p>
                <p class="auth-caption-sub">{{ $slide['sub'] }}</p>
            </div>
        @endforeach
    </div>
</div>
