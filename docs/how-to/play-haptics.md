---
title: Play haptics
description: Use the haptics Firstlight controls and Feedback already play, give keypads and buttons a touch haptic, play outcomes from PHP, and turn haptics off.
type: how-to
audience: consumer
sources:
  - src/Elements/Concerns/AcceptsConfirmationHaptic.php
  - src/Haptics/ConfirmationCallbacks.php
  - src/Concerns/SubmitsForms.php
  - src/Concerns/DestroysListItems.php
  - resources/ios/FirstlightHapticsFunctions.swift
  - resources/android/FirstlightHapticsFunctions.kt
  - src/Haptics/Haptic.php
  - src/Haptics/HapticsManager.php
  - src/Haptics/HapticsFake.php
  - src/Facades/Haptics.php
  - src/Elements/Concerns/AcceptsHaptic.php
  - src/Feedback/PendingFeedback.php
  - src/Concerns/ValidatesFields.php
  - resources/android/FirstlightHaptics.kt
  - resources/ios/FirstlightHaptics.swift
  - tests/Feature/HapticsTest.php
---

# Play Haptics

Firstlight plays each platform's own haptic patterns. On iOS that means
UIKit's feedback generators and SwiftUI's sensory feedback. On Android it
means `HapticFeedbackConstants`. Both follow the user's system setting:
System Haptics on iOS and Touch feedback on Android. Firstlight never runs
the vibration motor the way `Device::vibrate()` does.

Most screens need no code. Firstlight already plays:

| What happens | Haptic |
| --- | --- |
| A Feedback with tone `success`, `warning` or `danger`, sent while PHP handles a tap, change or submit | Success, Warning or Error |
| A press or submit that leaves validation errors | Error |
| Switch proposals on iOS and Android | Toggle on or off (selection on iOS) |
| Checkbox and Pill Group changes on Android | Toggle on or off |
| Segmented, Tabs and Stepper changes on Android | Selection |
| Each step of a stepped Slider on Android | Tick |

On iOS, Slider, pickers and menus play the system's own haptics, so
Firstlight adds nothing to them.

Ordinary buttons stay silent, as they do on both platforms. Feedback that no
tap caused, such as a sync result or a reconnect notice, stays silent too. When
one interaction ends in several outcomes, such as a success Feedback and then a
failed `validate()`, only the strongest plays: error over warning over success.

## Confirm a successful action

Use `confirmation-haptic` when the result matters. Even `haptic="success"`
plays **before** PHP runs. Set both only if you want two separate cues.

```blade
<firstlight:button confirmation-haptic="on" @press="save">Save</firstlight:button>
<firstlight:button confirmation-haptic="off" @press="save">Save quietly</firstlight:button>
```

```php
public function save(): void
{
    $this->submit(action: fn () => $this->post->save());
}
```

Both buttons run the same action. Only the first requests a success haptic
when the save completes. Keep a visible result for people who can't feel it.
Firstlight doesn't infer success from a normal event handler returning or a
job entering a queue. For a custom handler, send success Feedback or call
`Haptics::success()` when you know the operation succeeded.

Set the app default in `config/firstlight.php`:

```php
return ['haptics' => ['confirmation' => true]];
```

| Control | App default | Success Feedback or `Haptics::success()` during the interaction | Successful submit or confirmed deletion without Feedback |
| --- | --- | --- | --- |
| `inherit` or omitted | unset or `null` | Plays | Silent |
| `on` | any | Plays | Plays |
| `off` | any | Silent | Silent |
| `inherit` or omitted | `true` | Plays | Plays |
| `inherit` or omitted | `false` | Silent | Silent |

Interactive Firstlight controls also accept `:confirmation-haptic="$enabled"`
or `->confirmationHaptic($enabled)` in PHP (`true`, `false` or `null` to
inherit). This choice affects success only. Warnings, validation errors and
touch haptics keep their own rules. `withoutHaptic()` silences that Feedback
and prevents a helper from adding an automatic confirmation in its place.

For a List Item swipe or context menu, or a Toolbar Item menu, set
`confirmationHaptic` on the individual action:

```blade
<firstlight:list>
    <firstlight:list-item
        headline="Sample note"
        confirmation-haptic="off"
        @press="requestDestroy(42)"
        :trailing-actions="[['method' => 'requestDestroy(42)', 'label' => 'Delete', 'role' => 'destructive', 'confirmationHaptic' => true]]"
    />
</firstlight:list>
```

With the [destructive list helpers](destroy-list-items.md), tapping the row
requests a quiet deletion. Swiping and choosing Delete requests a haptic
only after `confirmDestructiveListAction()` succeeds. Opening or cancelling
the dialog never confirms a deletion. An explicit dialog choice wins over
the action, then the control, then the app default. `null` inherits.

For both helpers, returning `false` from the callback skips only the automatic
no-message haptic. It doesn't stop a success message or row removal. Throw
on failure. An exception escaping the interaction drops any pending success.

## Give a keypad or button a touch haptic

Set `haptic` on a Button or Icon Button. The device plays it as the tap lands,
without waiting for PHP:

```blade
<firstlight:button variant="secondary" size="lg" haptic="keypress" a11y-label="Digit 1" @press="pressDigit('1')">
    1
</firstlight:button>

<firstlight:icon-button icon="backspace" haptic="keypress" a11y-label="Delete last digit" @press="backspace" />
```

Use `keypress` for digit keys and `press` for the few buttons that should feel
like a physical key. On Android the haptic plays on touch down. On iOS it plays
as the tap fires.

## Play an outcome from PHP

When an action finishes without a Feedback, such as a submit that navigates
away, play the outcome yourself:

```php
use FirstlightUI\Facades\Haptics;

public function finish(): void
{
    $this->submission->complete();

    Haptics::success();
    $this->navigate('/patients');
}
```

`Haptics::warning()`, `error()` and `selection()` work the same way.
`Haptics::play()` takes any meaning from the `FirstlightUI\Haptics\Haptic` enum
or its name, such as `Haptics::play('increase')`. `Haptics::impact('medium', 0.7)`
plays a physical impact: `light`, `medium`, `heavy`, `soft` or `rigid`, at an
intensity from 0 to 1.

A call from PHP plays when PHP gets there, a moment after the tap. Use `haptic`
on the control for anything that should feel instant.

## Keep something silent

- Send a Feedback without its haptic: `Feedback::danger('Not saved')->withoutHaptic()->send()`.
- Silence a control's default: `<firstlight:switch haptic="none" ... />`. Controls
  with a touch default accept `none`. Toolbar Item also accepts named patterns.
  This does not silence feedback that iOS provides independently, such as Slider haptics.
- Turn every Firstlight haptic off for an in-app setting: `Haptics::setEnabled(false)`.
  The device remembers the choice, and controls obey it without a round trip.

## Give people an app switch

Bind a live Switch to `hapticsEnabled` and read the native preference on mount:

```php
use FirstlightUI\Facades\Haptics;

public bool $hapticsEnabled = true;

public function mount(): void
{
    $this->hapticsEnabled = Haptics::isEnabled();
}

public function updatedHapticsEnabled(bool $enabled): void
{
    Haptics::setEnabled($enabled);
}
```

```blade
<firstlight:switch label="App haptics" native:model.live="hapticsEnabled" />
```

Off overrides every Firstlight request, including `on`. It can't disable
effects the OS provides itself. `isEnabled()` reads only the install switch,
which defaults to `true`. Rebuild both native apps for the new getter. If
the bridge is unavailable it returns `true`, which doesn't guarantee playback.
System settings and device capabilities still decide what people feel.

## Test haptics

`Haptics::fake()` records what would have played, after the same rules:

```php
use FirstlightUI\Facades\Haptics;
use FirstlightUI\Haptics\Haptic;

it('buzzes once when saving fails', function () {
    $haptics = Haptics::fake();

    Native::test(EditPost::class)->tap('save');

    $haptics->assertPlayed(Haptic::Error, times: 1);
    $haptics->assertNotPlayed(Haptic::Success);
});
```

Native touch haptics, such as a keypad's `keypress`, play on the device and are
not recorded by the fake. Simulators and emulators play no haptics, so check
how they feel on a phone.
