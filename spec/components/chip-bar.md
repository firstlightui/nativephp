---
title: Chip Bar component contract
description: Public API, wire props, native peek behaviour, and unverified behaviour for Firstlight Chip Bar.
status: current
audience: maintainer
sources:
  - Constitution.md
  - spec/reference/catalogue-boundary.md
  - spec/designs/2026-12-15-firstlight-chip-bar-design.md
  - src/Elements/ChipBar.php
  - resources/ios/ChipBarControl.swift
  - resources/android/ChipBarControl.kt
---

# Chip Bar Component Contract

## Purpose and state class

`<firstlight:chip-bar>` is one horizontally scrolling row of picker chips that
can peek once per token to show the row scrolls. It is a display container
for Select and Date Picker chips: no model, no events, and no published
scroll position. Arbitrary content stays in `<native:scroll-view>`.

## Public API

`a11y-label` (required, non-empty) and `peek` (string or integer token;
`null` or `""` means off). Children: one or more Select or Date Picker.
`ChipBar::resolveProps()` calls `presentAsChip()` on each child, which sets
`variant` to `chip` and rejects an explicit `field` variant. Parent props
resolve before children in `Element::walk()`, so Date Picker's chip-only
`display-text` check sees the chip.

Wire: `firstlight.chip-bar` publishes `a11y_label` and, when set, `peek`.

## Native expression

Both platforms draw an 8-point (dp) spaced row in a horizontal scroller and
expose it as an accessibility container named by `a11y_label`.

The peek, shared constants in `ChipBarPeek`:

1. Claim the token in a process-wide set; an empty or already claimed token
   does nothing.
2. Wait 600 ms, then compute `min(48, overflow - offset)`. Skip when it is
   under 8, when motion is reduced, when assistive technology is on, or when
   the row was touched.
3. Glide to `offset + distance` over 350 ms ease-in-out, hold 150 ms, and
   glide back to `offset` unless the row was touched.

iOS: `ScrollPosition.scrollTo(x:)` inside `withAnimation`; overflow and offset
from `onScrollGeometryChange`; touch from `onScrollPhaseChange` `.tracking`
or `.interacting`; skips on `accessibilityReduceMotion`,
`accessibilityVoiceOverEnabled` and `accessibilitySwitchControlEnabled`.

Android: `ScrollState.animateScrollTo` with `FastOutSlowInEasing`; skips when
`ANIMATOR_DURATION_SCALE` is 0 or touch exploration is on. Any pointer down
(Initial pass) marks the row touched; Compose's scroll container stops an
in-flight glide on press, and the cancelled glide ends the peek without a
return.

## Evidence and unverified behaviour

- Pest: element contract, rejections, Blade precompilation.
- Robolectric: peek distance and return, once per token, skip under reduced
  motion and touch exploration, touch during the glide and during the hold,
  no motion when the row fits.
- iOS XCTest: peek policy and token claim. XCTest's host does not advance
  SwiftUI's animated scroll, so the motion is checked in Showcase on an iOS
  27.0 simulator recording: a 47-point peek and return, and no motion with
  Reduce Motion on.
- Unverified: iOS touch cancellation (no touch injection was available), RTL
  direction on iOS, spoken VoiceOver and TalkBack output, and physical
  devices.
