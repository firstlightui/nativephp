---
title: Add Control Center controls and Quick Settings tiles
description: Recipe for Control Center controls on iOS and Quick Settings tiles on Android that run PHP when pressed, even when the app is closed.
type: how-to
audience: consumer
sources:
  - src/NativeComponent.php
  - src/Facades/Feedback.php
  - vendor/nativephp/mobile/src/Commands/PackageCommand.php
  - vendor/nativephp/mobile/src/Events/Screen/ScreenMounted.php
  - vendor/nativephp/mobile/src/Events/App/AppForegrounded.php
---

# Add Control Center Controls and Quick Settings Tiles

This recipe lets people control the app from outside it. A clinic can switch
itself open or closed from Control Center on iOS or Quick Settings on Android,
and start a visit with one press. Each press runs PHP, even when the app is
closed.

This recipe runs in the
[showcase app](https://github.com/firstlightui/showcase), in
[`QuickControlsScreen`](https://github.com/firstlightui/showcase/blob/main/app/NativeComponents/QuickControlsScreen.php)
and `config/quick-controls.php`.

## Before you start

The recipe uses
[`firstlightui/quick-controls`](https://github.com/firstlightui/quick-controls),
free and MIT licensed. It has been checked on the iOS 27 simulator, the
Android 17 emulator, and a physical iPhone and Android phone in signed
TestFlight and Google Play builds of Firstlight Showcase 1.3.1. That includes
presses that ran PHP in the background with the app closed.

```bash
composer require firstlightui/quick-controls
php artisan native:plugin:register firstlightui/quick-controls
php artisan vendor:publish --tag=quick-controls-config
```

It needs PHP 8.4 or later, `nativephp/mobile` 4.9 or later, iOS 18 or later
and Android 8 (API 26) or later.

There is nothing to add to Xcode or `AndroidManifest.xml`. On every
`native:run` and `native:build`, the plugin adds a WidgetKit extension with one
control per entry on iOS, and one Quick Settings tile per entry on Android.

## Where controls appear

| | iOS | Android |
| --- | --- | --- |
| Where people add them | Control Center | The Quick Settings panel |
| Pressed with the app closed | iOS starts the app in the background, PHP runs the action, and the control shows the state it returns | Android starts the app's PHP in the background, runs the action, and the tile shows the state it returns |
| Pressed on a locked phone | Runs straight away, or asks for the passcode first with `unlock` | Runs straight away, or asks for the passcode first with `unlock` |
| Added while the app runs | Not possible | Not possible |

iOS also lets people put the same controls on the Lock Screen and the Action
button. The plugin adds nothing for that, and it hasn't been checked.

## 1. Declare the controls

Each control has a stable id, a type, a title, and an action class:

```php
// config/quick-controls.php
'controls' => [
    'clinic.open' => [
        'type' => 'toggle',
        'title' => 'Clinic open',
        'action' => App\Actions\ToggleClinic::class,
        'icon' => 'door.left.hand.open',
        'android_icon' => 'power',
        'unlock' => true,
    ],
    'visits.start' => [
        'type' => 'button',
        'title' => 'Start visit',
        'action' => App\Actions\StartVisit::class,
        'icon' => 'stethoscope',
        'android_icon' => 'play',
    ],
],
```

| Key | Meaning |
| --- | --- |
| The array key | The id: lowercase letters and digits, joined by dots or hyphens. |
| `type` | `toggle`, which is on or off, or `button`, which runs an action. Defaults to `button`. |
| `title` | The name people see when they add the control. 1 to 40 characters. |
| `action` | The invokable class that runs on a press. |
| `icon` | An SF Symbol for iOS. |
| `android_icon` | One of `power`, `schedule`, `play` or `check`. Defaults to `power`. |
| `unlock` | Optional, default `false`. Asks for the passcode before a press on a locked phone runs. |

Controls are compiled into the app, so a change takes effect on the next
build. You can declare up to five. A control that breaks a rule, such as an
unknown `android_icon` or a sixth control, throws with a message.

## 2. Handle a press

The action receives a `ControlPress` and returns the `ControlState` the control
shows next. For a toggle, `$press->on` is the value the person switched it to.
For a button, it is null.

```php
<?php

namespace App\Actions;

use FirstlightUI\QuickControls\ControlPress;
use FirstlightUI\QuickControls\ControlState;

final class ToggleClinic
{
    public function __invoke(ControlPress $press): ControlState
    {
        cache()->forever('quick-controls.clinic-open', (bool) $press->on);

        return new ControlState((bool) $press->on, $press->on ? 'Taking patients' : 'Closed');
    }
}
```

The second argument is the status line under the title, up to 40 characters.
A toggle shows the switched value at once, and the returned state replaces it
when the action finishes. An action that returns nothing leaves a toggle at
the value the person chose.

The class is resolved from the container, so its constructor can ask for
dependencies. It runs in the app's PHP, in the background when the app is
closed, so keep it short. A real app would tell its server here.

## 3. Record when it was pressed

When PHP can't start at the time of the press, the press is queued. It runs
when the first screen of the next launch mounts, or when the app next comes
forward. Then `$press->queued` is true, and `$press->pressedAt` is when the
person pressed the control.

So record `pressedAt`, rather than the time the action runs:

```php
<?php

namespace App\Actions;

use FirstlightUI\QuickControls\ControlPress;
use FirstlightUI\QuickControls\ControlState;

final class StartVisit
{
    public function __invoke(ControlPress $press): ControlState
    {
        cache()->forever('quick-controls.visit-started-at', $press->pressedAt->toIso8601String());

        return new ControlState(status: 'Started '.$press->pressedAt->format('H:i'));
    }
}
```

Format times in the person's timezone. The app's `app.timezone` is usually
UTC. A class that throws is reported through Laravel's exception handler.

## 4. Change a control from the app

When something in the app changes what a control shows, set its state:

```php
use FirstlightUI\QuickControls\ControlState;
use FirstlightUI\QuickControls\Facades\QuickControls;

QuickControls::set('clinic.open', ControlState::on('Taking patients'));

QuickControls::state('clinic.open'); // what the control shows now
```

`set()` returns `false` without a native build, and `state()` returns null.
Showcase uses that to warn on the screen:

```php
QuickControls::set('clinic.open', new ControlState($open, $open ? 'Taking patients' : 'Closed'))
    ? Feedback::success($open ? 'Clinic open' : 'Clinic closed')->send()
    : Feedback::warning('Quick controls need a native build')->send();
```

## 5. Update a control from your server

`ControlPush::message()` builds a Firebase Cloud Messaging data message that
sets a control's state:

```php
use FirstlightUI\QuickControls\ControlPush;
use FirstlightUI\QuickControls\ControlState;

$message = ControlPush::message('clinic.open', ControlState::off('Closed by reception'));

// Send ['message' => $message + ['token' => $fcmToken]] to the FCM v1 API.
```

The phone needs an FCM push plugin that dispatches data messages in the app's
PHP, such as
[`nativephp/mobile-firebase`](https://nativephp.com/plugins/nativephp/mobile-firebase).
Nothing appears in the notification shade. iOS delivers background pushes when
it judges best, and not at all after the person force-quits the app, so an
update can arrive late. This path has not been tested end to end with a real
server.

## 6. Sign iOS release builds

The extension is an app of its own inside yours, with the bundle ID
`<app id>.quickcontrols`. Both share the App Group `group.<app id>`, where
control state lives. Simulator and development builds sign automatically.

A release build needs the App Group assigned to both identifiers, and an App
Store provisioning profile for the extension. Name it in the build
environment:

```dotenv
QUICK_CONTROLS_IOS_PROVISIONING_PROFILE="<extension profile name>"
```

NativePHP Mobile 4.9 can't yet export an App Store build that keeps an
extension's entitlements. Support is in review in
[NativePHP/mobile-air#696](https://github.com/NativePHP/mobile-air/pull/696)
and [#794](https://github.com/NativePHP/mobile-air/pull/794). Until then, bind a
`native:package` command that exports through Xcode, as Showcase does with
[`PackageWithExtensions`](https://github.com/firstlightui/showcase/blob/main/app/Console/Commands/PackageWithExtensions.php):

```php
// app/Providers/AppServiceProvider.php
$this->app->bind(PackageCommand::class, PackageWithExtensions::class);
```

On Bifrost, install the extension profiles into
`~/Library/Developer/Xcode/UserData/Provisioning Profiles` with a custom build
command, as
[Share Receiver's README](https://github.com/firstlightui/share-receiver#bifrost)
shows.

The same steps apply to [Live Activities](add-live-activities.md) and
[widgets](add-widgets.md), which use extensions too.

## Rules to keep

- Keep titles and status lines generic. They show on a locked phone, so never
  put a patient's name or other private details in one.
- Turn on `unlock` for any control that changes something that matters.
- Never rename a shipped control's id: the control people added stops
  working.
- Record `pressedAt` rather than the time the action runs, because a queued
  press can run much later.
- Keep actions short, because they run in the background with the app closed.
