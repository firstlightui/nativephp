---
title: Skeleton
description: Reserve space for loading text with one to six native placeholder lines that pulse by default and respect reduced motion.
type: reference
audience: consumer
sources:
  - nativephp.json
  - src/Components/Skeleton.php
  - src/Elements/Skeleton.php
  - resources/ios/SkeletonControl.swift
  - resources/ios/SkeletonRenderer.swift
  - resources/android/SkeletonControl.kt
  - resources/android/SkeletonRenderer.kt
  - tests/Feature/SkeletonElementTest.php
  - tests/ios/SkeletonSnapshotTests.swift
  - tests/android/src/test/kotlin/dev/firstlightui/plugins/firstlight_ui/ui/SkeletonTest.kt
---

# Skeleton

Use `<firstlight:skeleton>` when you know roughly how much text will appear. It shows three rounded lines by default. The lines fade in and out together without moving. A single line fills the available width. With multiple lines, the last line is shorter.

## Complete example

Replace the skeleton with content or an error as soon as the request finishes:

```blade
<native:column class="w-full gap-3">
    <native:text class="font-semibold">Project summary</native:text>
    @if ($loading)
        <firstlight:skeleton class="w-full" a11y-label="Loading project summary" />
    @elseif ($failed)
        <native:text>Could not load the project summary.</native:text>
    @else
        <native:text>{{ $summary }}</native:text>
    @endif
</native:column>
```

For a single static line, bind `false` as a boolean:

```blade
<firstlight:skeleton lines="1" :animated="false" a11y-label="Loading project title" />
```

## Props

| Prop | Accepted values | Default |
| --- | --- | --- |
| `a11y-label` | Non-empty string describing what is loading. Blade also accepts `a11yLabel`. | Required |
| `lines` | Integer from 1 to 6. Blade also accepts a string of digits in that range. | `3` |
| `animated` | Boolean. Set `:animated="false"` to keep every line still. | `true` |
| `class` | EDGE layout utilities. Allow the height to grow with text size. | No extra classes |

In PHP, pass an integer to `lines()` and a boolean to `animated()`:

```php
use FirstlightUI\Elements\Skeleton;

$placeholder = Skeleton::make()
    ->a11yLabel('Loading project summary')
    ->lines(2)
    ->animated(false);
```

## Events, state and validation

Skeleton is self-closing and display-only. It takes no children, model, value or events. Your screen starts the work and decides when to remove the placeholder. There is no disabled state. Native animation stops when the element leaves the screen tree and sends no frames to PHP.

Missing or blank labels, out-of-range line counts and non-boolean animation values throw `InvalidArgumentException`. In Blade, `animated="false"` passes a string and fails validation. Use the colon shown above. Passing `loading`, `disabled` or `@press` also fails.

## Accessibility and platform behaviour

VoiceOver and TalkBack receive one label for the entire block. The label is not visible, and the pulse never triggers repeated announcements. Both platforms use the theme's `onSurface` colour and scale the lines with the user's text size.

SwiftUI keeps the lines still when Reduce Motion is on and strengthens their contrast with Increase Contrast. Jetpack Compose keeps them still when the system animation duration scale is zero. Setting `animated` to `true` does not override these motion preferences.

## Compatibility

Use the [supported host versions](../reference/compatibility.md) and rebuild your app with both Skeleton renderers. Skeleton only appears where you place it. It does not change input hints or the automatic placeholders in `native:virtual-list`. For a compact spinner, use [Activity Indicator](activity-indicator.md).

## Screenshots

The first two examples pulse when motion is enabled. The six-line example stays still.

| Platform | Light | Dark |
| --- | --- | --- |
| iOS | ![Skeleton on iOS in light mode](../screenshots/skeleton/ios-light.png) | ![Skeleton on iOS in dark mode](../screenshots/skeleton/ios-dark.png) |
| Android | ![Skeleton on Android in light mode](../screenshots/skeleton/android-light.png) | ![Skeleton on Android in dark mode](../screenshots/skeleton/android-dark.png) |
