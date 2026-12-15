---
title: Chip Bar
description: One horizontally scrolling row of picker chips that peeks once to show more chips are off screen, skipping the motion under Reduce Motion and stopping when touched.
type: reference
audience: consumer
sources:
  - spec/components/chip-bar.md
  - nativephp.json
  - src/Components/ChipBar.php
  - src/Elements/ChipBar.php
  - resources/ios/ChipBarRenderer.swift
  - resources/ios/ChipBarControl.swift
  - resources/android/ChipBarRenderer.kt
  - resources/android/ChipBarControl.kt
  - tests/Feature/ChipBarElementTest.php
  - tests/ios/ChipBarRendererTests.swift
  - tests/android/src/test/kotlin/dev/firstlightui/plugins/firstlight_ui/ui/ChipBarTest.kt
---

# Chip Bar

Chip Bar puts a set of picker chips, such as a bill's date of service,
provider, fee schedule and referral, in one row that scrolls sideways. When
the row is wider than the screen, it can peek: shortly after it appears it
slides a little toward the hidden chips and back, so people notice there is
more to scroll to.

## Complete example

```blade
<firstlight:chip-bar a11y-label="Bill details" :peek="$sheetOpenedAt">
    <firstlight:date-picker native:model="serviceDate" label="DOS" display-text="Today" />
    <firstlight:select :options="$providers" native:model="provider" label="Provider" />
    <firstlight:select :options="$feeSchedules" native:model="feeSchedule" label="Fee schedule" />
    <firstlight:select :options="$referrals" native:model="referral" label="Referral" />
</firstlight:chip-bar>
```

Give `peek` a new value each time the row should hint again, such as a
timestamp or counter set when a sheet opens. Republishing the screen with the
same value does nothing.

## Props

| Prop | Type | Purpose |
| --- | --- | --- |
| `a11y-label` | non-empty `string` | Required. Names the row for VoiceOver and TalkBack, such as Bill details. |
| `peek` | `string`, `int` or `null` | Optional. Each new value peeks once. `null` or `""` turns the peek off. |
| `class` | `string` | External EDGE layout for the row. |

## Children

| Rule | Detail |
| --- | --- |
| Child type | Only `<firstlight:select>` and `<firstlight:date-picker>`. |
| Presentation | Every child is shown as a chip; you can leave out `variant="chip"`. |
| Count | At least one. |

Each chip keeps its own binding, events, validation and accessibility, exactly
as it has outside the row.

## The peek

The peek starts about 0.6 seconds after the row appears, slides up to 48
points (dp on Android) toward the hidden chips over about a third of a second,
pauses briefly, and slides back to where the row started. It never moves a
row whose chips already fit, and it slides less when less is hidden.

- **Reduce Motion:** with Reduce Motion on (iOS) or Remove animations on
  (Android), the row does not move at all. It never jumps instead.
- **VoiceOver, Switch Control and TalkBack:** the row does not peek while
  these are on, so it never moves under a focused chip.
- **Touch:** if a finger lands on the row during the peek, the row stops
  where it is and does not slide back, so the peek never undoes a scroll.
- **Once per value:** each `peek` value peeks at most once while the app runs,
  even if the row is drawn again for the same value.

The peek is decorative and sends nothing to PHP.

## Events and state

Chip Bar has no events or model. The scroll position belongs to the row and
is not published.

## Accessibility

VoiceOver and TalkBack read the `a11y-label` for the row, then each chip with
its own label and value. Chips keep the 44-point iOS and 48-dp Android touch
targets they have elsewhere.

## Validation and excluded APIs

Firstlight rejects a Chip Bar without an `a11y-label`, with no children, with
a child other than Select or Date Picker, or with a child that sets
`variant="field"`. Chip Bar rejects labels, values, options, variants, helper
and error text, disabled and loading state, icons, sizes, `scrollable`,
`horizontal`, `a11y-hint`, and press or other gesture directives.

## Known issue on iOS

On the iOS 27 simulator, a Select chip draws past the bar's edge: the
Provider chip in the screenshots below runs over the screen's padding to its
edge, where a Date Picker chip would be cut off at the bar's edge. A Select
chip is a system menu button, which iOS draws outside the bar's clipping.
The row still scrolls and the peek still works. Android cuts every chip off
at the bar's edge.

## Compatibility

Chip Bar supports the versions listed in the current
[compatibility reference](../reference/compatibility.md) and requires both
Firstlight native renderers to be compiled into the host application, so an
app needs a new native build to use it.

## Screenshots

| Platform | Light | Dark |
| --- | --- | --- |
| iOS | ![Chip Bar on iOS in light mode](../screenshots/chip-bar/ios-light.png) | ![Chip Bar on iOS in dark mode](../screenshots/chip-bar/ios-dark.png) |
| Android | ![Chip Bar on Android in light mode](../screenshots/chip-bar/android-light.png) | ![Chip Bar on Android in dark mode](../screenshots/chip-bar/android-dark.png) |
