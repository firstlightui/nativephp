---
title: Stepper
description: Move an exact integer or decimal value through a bounded native stepper.
type: reference
audience: consumer
sources:
  - spec/components/stepper.md
  - src/Components/Stepper.php
  - src/Elements/Stepper.php
  - src/Elements/Concerns/AcceptsHaptic.php
  - src/Support/FiniteNumber.php
  - resources/ios/StepperControl.swift
  - resources/ios/StepperRenderer.swift
  - resources/android/StepperControl.kt
  - resources/android/StepperRenderer.kt
  - tests/Feature/StepperElementTest.php
---

# Stepper

Stepper moves a numeric model by one bounded step at a time. PHP remains the
accepted source of truth: a tap proposes the adjacent value and the native
control continues showing the accepted value until PHP publishes again.

```blade
<firstlight:stepper
    native:model="quantity"
    :min="0"
    :max="10"
    :step="1"
    label="Quantity"
    helper="Adjust one item at a time"
/>
```

Use Blade's `:` binding for `value`, `min`, `max`, and `step`. Literal HTML attributes such as `min="0"`
are strings and are rejected deliberately.

## Props

| API | Accepted type | Purpose |
| --- | --- | --- |
| `value` / `native:model` | finite `int|float` | Required accepted value. |
| `min` | finite `int|float` | Required inclusive lower bound. |
| `max` | finite `int|float` | Required inclusive upper bound. |
| `step` | finite positive `int|float` | Grid spacing from `min`; defaults to integer `1`. |
| `decimals` | integer or digit string, 0 to 15 | Show exactly this many fractional digits using the device locale. Omit to keep the original PHP display. |
| `suffix` | `string` | Append a literal unit, including any spacing, such as `°` or ` kg`. Defaults to no suffix. |
| `label` | `string` | Visible field label and accessible-name fallback. |
| `helper` | `string` | Supporting guidance below the control. |
| `error` | `string` | Validation feedback that replaces helper text. |
| `disabled` | `bool` | Prevents decrement and increment proposals. |
| `a11y-label` | `string` | Explicit accessible name when no visible label is appropriate. |
| `a11y-hint` | `string` | Additional VoiceOver and TalkBack guidance. |
| `haptic` | `none` | Silences the haptic this control plays by default. Any other value throws. See [Play haptics](../how-to/play-haptics.md). |
| `class` | `string` | External EDGE layout for the complete field. |

`min` must be less than `max`. The accepted value must be within the inclusive
bounds, and both it and `max` must lie on the `step` grid originating at `min`.
Numeric strings, booleans, null, non-finite values, native Float overflow,
off-grid values, and grids larger than the signed 32-bit interval limit are
rejected. Values are never clamped or coerced.

## Display a temperature

```blade
<firstlight:stepper
    native:model="temperature"
    :min="16" :max="30" :step="0.5"
    decimals="1" suffix="°"
    label="Temperature"
/>
```

With `public float $temperature = 22.0;`, an English device shows `22.0°`,
then `22.5°` once PHP accepts the increment. A German device shows `22,5°`.
VoiceOver and TalkBack receive the same formatted value. Neither option changes
the model, step grid or callback arguments. Choose enough digits to distinguish
adjacent steps: `decimals="0"` rounds the display to whole numbers.

## Exact PHP number types

Stepper preserves intentional PHP number kinds. If `value`, `min`, `max`, and
`step` are all integers, proposals are integers. If any one is a float, all
grid values and proposals are floats, even an integral value such as
`5.0`. An omitted step defaults to integer `1` for an otherwise integer model.

```php
public int $quantity = 5;
public float $dose = 5.0;
```

Decimal grid comparisons tolerate only normal binary floating-point noise such
as `0.1 + 0.2`; the public value still has to be on the authored grid.

## Events and server authority

Use `@change`, plain `native:model`, or `native:model.live`. A decrement or
increment sends one adjacent precomputed value through the standard callback.
Blur and debounce modes are rejected because a step is already an immediate,
discrete action.

After a proposal, another tap is ignored until the server publishes the node
again. This prevents stale rapid taps from calculating against an old accepted
value. The control does not change optimistically and performs no arithmetic on
the device.

Host the control in `FirstlightUI\NativeComponent` for the
[nonstreaming response-revision contract](../reference/compatibility.md#runtime-response-contract).
It makes an unchanged full response observable to the renderers. Revisions are
not per-event acknowledgements, do not prevent coalescing, and do not serialize
simultaneous proposals. Wider release qualification remains pending.

## Accessibility and platform behavior

Contract exceptions still reject invalid numeric grids before publication.
User validation is separate: screens that `use ValidatesFields` auto-bind the
first MessageBag message for the field's `native:model` or `error-for` name.
An authored `error` wins. See [Validate fields](../how-to/validate-fields.md).

Provide a visible `label` or an explicit `a11y-label`. VoiceOver and TalkBack
receive the accepted value, hint, helper or error, disabled state, and named
decrease/increase actions. At a boundary, only the unavailable direction is
disabled.

iOS uses the genuine SwiftUI Stepper, whose segments are 32 points tall;
Firstlight extends each one to a 44-point target, so a tap just above or below
the stepper steps by the half it lands on. Android uses Material 3 outlined icon
buttons with the label on the same row and the minus/value/plus controls at its
trailing end. Stepper deliberately has no custom
icons, formatter, min/max captions, wraparound, orientation, long-press
acceleration, required state, size, variant, colour, or style escape props.

On Android, each step plays `selection`; iOS plays none. `haptic="none"`
silences it. See [Play haptics](../how-to/play-haptics.md).

## Screenshots

| Platform | Light | Dark |
| --- | --- | --- |
| iOS | ![Stepper on iOS in light mode](../screenshots/stepper/ios-light.png) | ![Stepper on iOS in dark mode](../screenshots/stepper/ios-dark.png) |
| Android | ![Stepper on Android in light mode](../screenshots/stepper/android-light.png) | ![Stepper on Android in dark mode](../screenshots/stepper/android-dark.png) |
