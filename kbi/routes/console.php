<?php

use App\Models\User;
use App\Services\AuditLogger;
use App\Services\SubscriptionService;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;
use Illuminate\Support\Facades\Validator;
use Illuminate\Support\Str;
use Illuminate\Validation\Rules\Password;

/*
| Secure first-administrator setup. There is no default admin account or
| password: run this once on the server; the password is prompted (hidden)
| or generated and shown a single time.
*/
Artisan::command('kbi:create-admin {email} {--name=KBI Admin} {--role=super_admin}', function (string $email) {
    $role = $this->option('role');
    if (! in_array($role, ['super_admin', 'support'], true)) {
        $this->error('Role must be super_admin or support.');

        return 1;
    }
    $typed = $this->input->isInteractive() ? (string) $this->secret('Password (leave empty to generate one)') : '';
    if ($typed !== '' && (string) $this->secret('Type the same password again') !== $typed) {
        // Hidden input makes typos invisible — refuse rather than save a password nobody knows.
        $this->error('The two passwords did not match. Nothing was changed; run the command again.');

        return 1;
    }
    $password = $typed !== '' ? $typed : Str::password(20);
    $v = Validator::make(['email' => $email, 'password' => $password], [
        'email' => ['required', 'email:rfc'], 'password' => ['required', Password::defaults()],
    ]);
    if ($v->fails()) {
        foreach ($v->errors()->all() as $e) {
            $this->error($e);
        }

        return 1;
    }
    $user = User::query()->firstOrNew(['email' => Str::lower($email)]);
    $user->name = $user->name ?: $this->option('name');
    $user->password = $password;
    $user->is_platform_admin = true;
    $user->platform_role = $role;
    $user->status = 'active';
    $user->email_verified_at ??= now();
    $user->save();
    app(AuditLogger::class)->platform('admin.created_via_cli', $user, ['role' => $role]);
    $this->info("Platform admin ready: {$user->email} ({$role})");
    if ($typed === '') {
        $this->line('Generated password: '.$password.'  ← shown once; store it in a password manager.');
    }

    return 0;
})->purpose('Create or promote a KBI platform administrator');

Artisan::command('kbi:expire-subscriptions', function (SubscriptionService $subs) {
    $this->info('Expired: '.$subs->expireLapsed());
})->purpose('Mark lapsed trials and paid periods as expired');

Schedule::command('kbi:expire-subscriptions')->hourly()->withoutOverlapping();
Schedule::command('queue:prune-failed --hours=168')->daily();
