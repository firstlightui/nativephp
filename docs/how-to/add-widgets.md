---
title: Add home and lock screen widgets
description: Recipe for Home Screen and Lock Screen widgets on iOS and home-screen widgets on Android, filled from PHP, with buttons that run PHP while the app is closed.
type: how-to
audience: consumer
sources:
  - src/NativeComponent.php
  - src/Facades/Feedback.php
  - vendor/nativephp/mobile/src/Edge/NativeComponent.php
---

# Add Home and Lock Screen Widgets

This recipe puts a clinic's Today widget on the Home Screen. It shows the next
appointment, a countdown to it, and who is waiting. A Running late button
updates the widget without opening the app, and a tap opens the Today screen.

This recipe runs in the
[showcase app](https://github.com/firstlightui/showcase), in
[`TodayScreen`](https://github.com/firstlightui/showcase/blob/main/app/NativeComponents/TodayScreen.php).
It has no recipe test yet.

## Before you start

The recipe uses
[`firstlightui/widgets`](https://github.com/firstlightui/widgets), free and
MIT licensed. It has been checked on the iOS 27 simulator, the Android 17
emulator, and a physical iPhone and Android phone in signed TestFlight and
Google Play builds of Firstlight Showcase 1.3.1.

```bash
composer require firstlightui/widgets:^1.0
php artisan native:plugin:register firstlightui/widgets
php artisan vendor:publish --tag=widgets-config
```

It needs PHP 8.4 or later, `nativephp/mobile` 4.9 or later, iOS 18 or later
and Android 8 (API 26) or later. You add nothing to Xcode or
`AndroidManifest.xml`: on every `native:run` and `native:build`, the plugin
adds a WidgetKit extension on iOS and an app widget provider per widget on
Android.

Widgets draw one fixed template, the same on both platforms: a title, a large
value, a subtitle, up to three rows, a countdown, progress and up to two
buttons. A layout of your own needs your own SwiftUI and Android code. On
Android 12 and later, widgets take their background and text colours from the
wallpaper (Material You).

For a countdown on the Lock Screen while something is under way, see
[Add Live Activities](add-live-activities.md). For a button in Control Center
or Quick Settings, see [Add Control Center controls and Quick Settings tiles](add-quick-controls.md).

## 1. Declare the widget

Each widget has an id, a name for the widget gallery, and its sizes. Each
button action maps an id to an invokable class:

```php
// config/widgets.php
use App\Actions\TodayRunningLate;

return [
    'widgets' => [
        'clinic.today' => [
            'title' => 'Today',
            'description' => 'Your next appointment and the waiting room',
            'sizes' => ['small', 'medium', 'lock'],
        ],
    ],

    'actions' => [
        'clinic.running-late' => TodayRunningLate::class,
    ],
];
```

`small` and `medium` are Home Screen sizes on both platforms. `lock` is the
iOS Lock Screen. Small widgets show the title, value, countdown, subtitle and
progress. Medium widgets add the rows and buttons.

Widgets are compiled into the app, so a change takes effect on the next build.
An app can have up to five.

## 2. Fill the widget from PHP

`Widgets::set()` stores the content. The system draws it with the app closed,
and every copy of the widget shows the same content:

```php
use Carbon\CarbonImmutable;
use FirstlightUI\Widgets\Facades\Widgets;
use FirstlightUI\Widgets\WidgetContent;

Widgets::set('clinic.today', WidgetContent::make('Today')
    ->value('10:30 · Ana Ruiz')
    ->subtitle('2 waiting · Dr Lee')
    ->row('Ana Ruiz', '10:30')
    ->row('Ben Cho', '11:00')
    ->row('Cleo Park', '11:30')
    ->private('Appointment today', 'Unlock to see who')
    ->countdown(CarbonImmutable::now()->addMinutes(25))
    ->progress(1 / 3)
    ->icon('calendar')
    ->color('#0A84FF')
    ->link('/today')
    ->button('clinic.running-late', 'Running late'));
```

| Method | Meaning |
| --- | --- |
| `value()` | The large text, up to 40 characters. |
| `subtitle()`, `row()` | A line under the value, and up to three rows of a label and a detail. |
| `countdown()` | A moment the system counts down to on its own. |
| `progress()` | A value from 0 to 1. |
| `private()` | The locked text iOS shows in place of the value, subtitle and rows. |
| `icon()` | An SF Symbol on iOS. Android shows the app icon. |
| `color()` | A six-digit hex colour that tints the title, progress and buttons. |
| `link()` | The app path a tap on the widget opens. |
| `button()` | Up to two buttons, each naming an action id. |

`set()` returns `false` without a native build. `Widgets::content('clinic.today')`
returns what the widget shows now, or `null` before anything set it. Format
times in the person's timezone, because `app.timezone` is usually UTC.

iOS limits how often a widget redraws, so don't call `set()` to tick a clock.
A countdown keeps running without updates.

## 3. Run PHP from a button

A press starts the app's PHP in the background, even when the app is closed.
The action receives a `WidgetPress` and may return the content to show next:

```php
<?php

namespace App\Actions;

use FirstlightUI\Widgets\WidgetContent;
use FirstlightUI\Widgets\WidgetPress;

final class TodayRunningLate
{
    public function __invoke(WidgetPress $press): WidgetContent
    {
        cache()->forever('clinic-today.late-at', $press->pressedAt->toIso8601String());

        return WidgetContent::fromArray($press->content)
            ->subtitle('Running 15 min late');
    }
}
```

`$press->content` is what the widget showed at the press. An action that
returns nothing leaves the widget as it is. Keep the action short.

When PHP can't start, the press is queued and runs on the next launch. Then
`$press->queued` is `true` and `$press->pressedAt` can be much earlier than
now. Record `pressedAt`, as `TodayRunningLate` does.

`button('clinic.running-late', 'Running late', unlock: true)` asks for the
passcode first on a locked iPhone.

## 4. Update the widget from your server

`WidgetPush::message()` builds a Firebase Cloud Messaging data message that
sets a widget's content. The phone needs an FCM push plugin that dispatches
data messages in the app's PHP, such as
[nativephp/mobile-firebase](https://nativephp.com/plugins/nativephp/mobile-firebase).
This path has not been tested end to end with a real server.

```php
use FirstlightUI\Widgets\WidgetContent;
use FirstlightUI\Widgets\WidgetPush;

$message = WidgetPush::message('clinic.today', WidgetContent::make('Today')
    ->value('11:00 · Ben Cho')
    ->subtitle('1 waiting')
    ->private('Appointment today'));

// Send ['message' => $message + ['token' => $fcmToken]] to the FCM v1 API.
```

iOS delivers background pushes when it chooses, and not at all after the
person force-quits the app, so an update can arrive late.

## 5. Sign iOS release builds

The widget extension is its own app inside yours. Its bundle ID is
`<app id>.widgets`, and it shares the App Group `group.<app id>` with the app.
Simulators and development builds sign automatically. For a release, register
the App Group for both identifiers, make an App Store profile for the
extension, and name it in the build environment:

```dotenv
WIDGETS_IOS_PROVISIONING_PROFILE="<extension profile name>"
```

NativePHP Mobile 4.9 can't yet export an App Store build that keeps an
extension's entitlements. Support is in review in
[NativePHP/mobile-air#696](https://github.com/NativePHP/mobile-air/pull/696)
and [#794](https://github.com/NativePHP/mobile-air/pull/794). Until then, bind
a `native:package` command that exports through Xcode, as Showcase does with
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

## Rules to keep

- Use `private()` for anything identifying. The iOS Lock Screen privacy has
  not been checked on a passcode-protected iPhone yet.
- Android widgets are home-screen only and show private content in full.
  Keep patient-identifying or private details out of widgets there, or use
  `private()` knowing Android still shows the details.
- Record `pressedAt` rather than the time the action runs, because a queued
  press can run much later.
- Don't redraw a widget to tick a clock. Use `countdown()`.
