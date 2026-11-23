{{--
    Ask JJ · ជេជេ — the public AI demo as a talking advisor instead of a chat box. The server answers
    (sample data only) and dispatches jj-answer / jj-error; resources/js/jj/jj.js (Alpine "kbiJJ")
    animates JJ and reveals the answer word by word. Without JavaScript the latest answer shows as text.
--}}
<div x-data="kbiJJ" class="jj-studio"
     data-status="{{ json_encode($statusLabels, JSON_UNESCAPED_UNICODE) }}" data-asked-label="{{ __('You asked') }}">
    <div class="jj-stage" wire:ignore>
        <div class="jj-halo" aria-hidden="true"></div>
        <x-jj-avatar />
        <p class="jj-nameplate"><span class="jj-dot" x-ref="dot" aria-hidden="true"></span><span>JJ · <span lang="km">ជេជេ</span></span><small x-ref="status">· {{ __('online') }}</small></p>
    </div>

    <div class="jj-talk">
        <div wire:ignore>
            <p class="jj-history" x-ref="history">{{ $previous }}</p>
            <p class="jj-asked" x-ref="asked">@if ($asked){{ __('You asked') }} · <b>{{ $asked }}</b>@endif</p>
            <div class="jj-reply">
                <p class="jj-thinking" x-ref="thinking" hidden><i></i><i></i><i></i><span class="sr-only">{{ __('Thinking') }}</span></p>
                <div @class(['jj-answer', 'is-km' => $answerIsKhmer]) x-ref="answer" aria-live="polite">{!! $answerHtml !!}</div>
            </div>
        </div>
        <p class="jj-note">{{ __('Sample shop · Sample data — answers use only its records.') }}</p>

        <form wire:submit="ask" x-ref="form" class="jj-ask" novalidate>
            <div class="jj-field">
                <label for="jj-question" class="sr-only">{{ __('Your question') }}</label>
                <input id="jj-question" x-ref="input" wire:model="question" maxlength="300" autocomplete="off" enterkeyhint="send"
                       placeholder="{{ __('Ask in Khmer or English…') }}" @disabled(! $enabled)>
                <button type="button" class="jj-iconbtn jj-speaker" x-ref="speaker" aria-pressed="false" aria-label="{{ __('Read answers aloud') }}" hidden>{{ icon_svg('volume-2', 'h-[19px] w-[19px]') }}</button>
                <button class="jj-iconbtn jj-send" aria-label="{{ __('Ask JJ') }}" wire:loading.attr="disabled" wire:target="ask" @disabled(! $enabled)>{{ icon_svg('arrow-right', 'h-[19px] w-[19px]') }}</button>
            </div>
            @error('question')<p class="jj-error" role="alert">{{ $message }}</p>@enderror
            @if (! $enabled && ! $errors->has('question'))<p class="jj-error">{{ __('The demo is paused right now. Please try again later.') }}</p>@endif
            <div class="jj-chips">
                @foreach ($suggestions as $s)
                    <button type="button" data-ask="{{ $s }}" @if (preg_match('/\p{Khmer}/u', $s)) lang="km" @endif @disabled(! $enabled)>{{ $s }}</button>
                @endforeach
            </div>
        </form>
    </div>
</div>
