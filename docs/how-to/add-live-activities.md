---
title: Add Live Activities
description: Recipe for a Live Activity on iOS and a Live Update on Android, started, updated and ended from PHP, with a countdown that keeps going and a button that runs PHP while the app is closed.
type: how-to
audience: consumer
sources:
  - src/NativeComponent.php
  - src/Facades/Feedback.php
  - vendor/nativephp/mobile/src/Commands/PackageCommand.php
  - vendor/nativephp/mobile/src/Events/Screen/ScreenMounted.php
  - vendor/nativephp/mobile/src/Events/App/AppForegrounded.php
---

# Add Live Activities

This recipe puts a clinic waiting room on the lock screen. A patient checks in
and sees "3 ahead of you", the doctor and room, and a countdown to their turn.
A locked phone hides the doctor's name. A Running late button tells the clinic
without opening the app.

This recipe runs in the
[showcase app](https://github.com/firstlightui/showcase), on the
[`WaitingRoomScreen`](https://github.com/firstlightui/showcase/blob/main/app/NativeComponents/WaitingRoomScreen.php)
at the `recipes.waiting-room` route.

## Before you start

The recipe uses
[`firstlightui/live-activities`](https://github.com/firstlightui/live-activities),
free and MIT licensed. It has been checked on the iOS 27 simulator, the
Android 17 emulator, and a physical iPhone and Android phone in signed
TestFlight and Google Play builds of Firstlight Showcase 1.3.1.

```bash
composer require firstlightui/live-activities
php artisan native:plugin:register firstlightui/live-activities
php artisan vendor:publish --tag=live-activities-config
```

It needs PHP 8.4 or later, `nativephp/mobile` ^4.9, iOS 18 or later and
Android 8 (API 26) or later. On Android 13 and later, the app needs the
notification permission before an activity can show.

There is nothing to add to `Info.plist`, `AndroidManifest.xml` or Xcode. The
plugin's build hook adds the WidgetKit extension that draws the activity on
iOS on every `native:run` and `native:build`. Its manifest adds the
notification permissions and receiver on Android.

Every activity uses the plugin's layout. There is no hook for your own SwiftUI
or Android view yet. For home-screen widgets and Control Center controls, see
[Add widgets](add-widgets.md) and [Add quick controls](add-quick-controls.md).

## What works with the app closed or the phone locked

| What | iOS | Android |
| --- | --- | --- |
| The countdown | The system counts down to the end time | The system counts down to the end time |
| A button press | Starts the app's PHP in the background and runs the action. Queued for the next launch when PHP can't start | The same |
| A server update | iOS redraws the activity from the APNs push. No PHP runs on the phone | An FCM push plugin starts the app's PHP in the background, which updates the Live Update |
| Private details on a locked phone | The locked text replaces the title and subtitle when the person has not allowed sensitive Live Activity content. Not yet checked on a passcode-protected iPhone | The notification always shows the locked text, locked or not |
| After the app's process ends | The activity stays | The activity stays. Force-stopping the app from Settings removes it |

## 1. Describe the content

Build the content in one place so every screen and action shows the same
thing. Showcase keeps it in a small class:

```php
<?php

namespace App\Support;

use Carbon\CarbonImmutable;
use FirstlightUI\LiveActivities\Content;

final class WaitingRoom
{
    public const string KEY = 'visit-812';

    public static function content(int $ahead, int $minutes, bool $late = false): Content
    {
        return Content::make($ahead === 0 ? "You're next" : "{$ahead} ahead of you")
            ->subtitle($late ? 'Dr Lee · told the clinic you’re running late' : 'Dr Lee · Room 4')
            ->private('Appointment today', 'Open to see details')
            ->countdown(CarbonImmutable::now()->addMinutes($minutes))
            ->progress((3 - $ahead) / 3)
            ->icon('clock.fill')
            ->color('#0A84FF')
            ->link('/visit')
            ->button('visits.late', $late ? 'Late noted' : 'Running late');
    }
}
```

| Method | Meaning |
| --- | --- |
| `title`, `subtitle` | 1 to 120 characters each. `make()` takes the title. |
| `private($lockedTitle, $lockedSubtitle)` | What a locked phone shows instead. On Android, what the notification always shows. |
| `progress($value)` | From 0 to 1. |
| `countdown($endsAt)` | The system counts down to this moment, even with the app closed. |
| `icon($symbol)` | An SF Symbol on iOS. Android shows the app's notification icon. |
| `color($hex)` | A six-digit hex colour. |
| `link($path)` | The app route a tap opens. Use a route without parameters: a link such as `/visits/{visit}` has not opened its screen in testing. |
| `button($action, $label, unlock: false)` | Up to two. With `unlock`, iOS asks the person to unlock first. |

The content must encode to under 3,500 bytes, because ActivityKit refuses
anything over 4 KB.

## 2. Start, update and end the activity

Each activity has a key you choose. Starting an activity for a key that is
already showing replaces what it shows.

```php
use App\Support\WaitingRoom;
use FirstlightUI\Facades\Feedback;
use FirstlightUI\LiveActivities\Facades\LiveActivities;

public function checkIn(): void
{
    LiveActivities::start(WaitingRoom::KEY, WaitingRoom::content(ahead: 3, minutes: 15)) !== null
        ? Feedback::success('Checked in. Lock the phone to see it')->send()
        : Feedback::warning('Live Activities need a native build, and Live Activities or notifications turned on')->send();
}

public function advance(): void
{
    LiveActivities::update(WaitingRoom::KEY, WaitingRoom::content(ahead: 1, minutes: 4));
}

public function finish(): void
{
    LiveActivities::end(WaitingRoom::KEY);
}
```

`start()` and `update()` return an `Activity`, or null without a native build
or when the person has turned Live Activities or notifications off. `update()`
also returns null when no activity has the key. `end()` returns a bool.
`LiveActivities::all()` and `find($key)` list what is showing, so a screen can
read the current title in `render()`:

```php
$activity = LiveActivities::find(WaitingRoom::KEY);
$showing = $activity === null ? 'Not showing' : $activity->content['title'];
```

## 3. Run PHP from a button

A button names an action id. Map each id to an invokable class:

```php
// config/live-activities.php
'actions' => [
    'visits.late' => App\Actions\RunningLate::class,
],
```

```php
<?php

namespace App\Actions;

use App\Support\WaitingRoom;
use FirstlightUI\LiveActivities\ActionInvocation;
use FirstlightUI\LiveActivities\Content;

final class RunningLate
{
    public function __invoke(ActionInvocation $invocation): Content
    {
        // Tell the clinic's server here.
        cache()->forever('waiting-room.late-at', $invocation->pressedAt->toIso8601String());

        return WaitingRoom::content(ahead: 2, minutes: 19, late: true);
    }
}
```

The class runs in the app's PHP. When the app is closed, the system starts
PHP in the background to run it, so keep it short. The content it returns is
what the activity shows next. Return nothing to leave the activity as it is.

`ActionInvocation` carries the activity `key`, the `action` id,
`pressedAt`, `content` (what the activity showed when pressed) and `queued`.
When PHP can't start at the time of the press, the press is queued. Queued
presses run, oldest first, when the first screen of the next launch mounts and
whenever the app comes forward. `LiveActivities::runQueuedActions()` runs them
and returns how many ran. So `queued` is true and `pressedAt` can be much
earlier than now. Record `pressedAt`, as `RunningLate` does.

## 4. Update the activity from your server

iOS and Android take server updates differently, so your server sends each
phone the message its platform needs. Server pushes have not yet been tested
end to end.

**iOS, through APNs.** Turn on `push` in `config/live-activities.php`
(`LIVE_ACTIVITIES_PUSH=true`). This adds the `aps-environment` entitlement, so
the app's provisioning profile needs Push Notifications. The app then hands
PHP each activity's push token through `LiveActivities::find()`, and the
push-to-start token through `LiveActivities::pushToStartToken()`. Send them to
your server, which uses `Apns`:

```php
use FirstlightUI\LiveActivities\Apns;
use FirstlightUI\LiveActivities\Content;

$apns = Apns::fromConfig(); // config('live-activities.apns'): .p8 key, key id, team id, bundle id

$result = $apns->update($activityToken, Content::make('1 ahead of you')->subtitle('Dr Lee')->private('Appointment today'));
$apns->end($activityToken, Content::make('Visit finished'));

if ($result->tokenIsGone()) {
    // The activity ended or the app was deleted: forget the token.
}
```

iOS redraws the activity from the push itself, so no PHP runs on the phone.

**Android, through FCM.** The phone needs an FCM push plugin that dispatches
data messages in the app's PHP, such as
[nativephp/mobile-firebase](https://nativephp.com/plugins/nativephp/mobile-firebase).
It starts the app's PHP in the background, and this plugin updates the Live
Update. `null` content ends it.

```php
use FirstlightUI\LiveActivities\LiveActivityPush;

$message = LiveActivityPush::message('visit-812', Content::make('1 ahead of you')->private('Appointment today'));

// Send ['message' => $message + ['token' => $fcmToken]] to the FCM v1 API.
```

Both pass through Apple's or Google's push service, encrypted in transit but
not end to end, so push only what the activity shows.

## 5. Sign the iOS extension for release

The extension is an app of its own inside yours, with the bundle ID
`<app id>.liveactivities`. Simulators and development builds sign it
automatically. For a release build, create an App Store provisioning profile
for `<app id>.liveactivities` with the same distribution certificate as the
app, and name it in the build environment:

```dotenv
LIVE_ACTIVITIES_IOS_PROVISIONING_PROFILE="<extension profile name>"
```

NativePHP Mobile 4.9 can't yet export an App Store build that keeps an
extension's entitlements. Support is in review in
[NativePHP/mobile-air#696](https://github.com/NativePHP/mobile-air/pull/696)
and [#794](https://github.com/NativePHP/mobile-air/pull/794). Until then, bind
a `native:package` command that exports through Xcode, as Showcase's
[`PackageWithExtensions`](https://github.com/firstlightui/showcase/blob/main/app/Console/Commands/PackageWithExtensions.php)
does:

```php
// app/Providers/AppServiceProvider.php
use App\Console\Commands\PackageWithExtensions;
use Native\Mobile\Commands\PackageCommand;

public function register(): void
{
    // Keeps the lock screen extensions' App Group entitlement in App Store exports.
    $this->app->bind(PackageCommand::class, PackageWithExtensions::class);
}
```

The command reads the provisioning profile of Live Activities, Quick Controls
and Widgets, so one command covers every Firstlight extension plugin the app
uses. On Bifrost, install the extension profiles into
`~/Library/Developer/Xcode/UserData/Provisioning Profiles` with a custom build
command, as
[Share Receiver's README](https://github.com/firstlightui/share-receiver#bifrost)
shows.

## Rules to keep

- Anyone near the phone can read the lock screen. Keep names, diagnoses and
  other personal details out of the title and subtitle unless you also call
  `private()`.
- Don't promise that iOS hides private text on a passcode-protected iPhone
  until you have checked it there.
- Record `pressedAt` rather than the time the class runs, because a queued
  press can run much later.
- Keep button actions short. They run in the background with the app closed.
- Link to routes without parameters.
- Push only what the activity shows.

See also [Add Siri and app icon shortcuts](add-app-shortcuts.md).
