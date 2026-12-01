{{--
  Sign-up roadmap: one bar per step that fills as you move forward. Completed steps are buttons back to that step.
  Elements keep the same shape on every render so the bar fill can transition.
--}}
@props(['step', 'labels'])
<nav class="auth-steps" aria-label="{{ __('Sign-up steps') }}">
    <p class="sr-only" aria-live="polite">{{ __('Step :n of :total', ['n' => $step, 'total' => count($labels)]) }}: {{ $labels[$step - 1] }}</p>
    <ol class="auth-steps-list">
        @foreach ($labels as $i => $label)
            @php($n = $i + 1)
            <li class="auth-steps-item {{ $n < $step ? 'is-done' : ($n === $step ? 'is-current' : '') }}">
                <button type="button" class="auth-steps-hit" wire:click="goTo({{ $n }})" @disabled($n >= $step)
                        @if ($n === $step) aria-current="step" @endif>
                    <span class="auth-steps-bar" aria-hidden="true"><i></i></span>
                    <span class="auth-steps-label">{{ $label }}</span>
                </button>
            </li>
        @endforeach
    </ol>
</nav>
