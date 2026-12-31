---
title: Skeleton alpha review evidence
description: Display-only contract findings, approved development captures and outstanding release checks for Skeleton.
status: incomplete
audience: maintainer
sources:
  - Constitution.md
  - spec/workflows/adding-components.md
  - spec/screenshots.json
  - docs/components/skeleton.md
  - nativephp.json
  - src/Components/Skeleton.php
  - src/Elements/Skeleton.php
  - tests/Feature/SkeletonElementTest.php
  - resources/ios/SkeletonControl.swift
  - resources/ios/SkeletonRenderer.swift
  - resources/android/SkeletonControl.kt
  - resources/android/SkeletonRenderer.kt
  - tests/ios/SkeletonSnapshotTests.swift
  - tests/android/src/test/kotlin/dev/firstlightui/plugins/firstlight_ui/ui/SkeletonTest.kt
---

# Skeleton component review

**Display-only contract and development checks: PASS.** Skeleton rejects actions before EDGE registers callbacks. **Component release: BLOCKED.** The four development images have visual approval. Clean release evidence and both physical-device checks remain outstanding.

Reviewed 2026-12-31 UTC against local changes on package `182c76564fc279f1f9cabce55705557af33e85c4` and Showcase `a3bc1f42cfba47083c7e2e471de921e5c419f24f`. Neither base commit alone contains the reviewed changes. The [public contract](../../docs/components/skeleton.md) defines `<firstlight:skeleton>` as an inert display element.

## Skeleton rejects actions before publication

With `FirstlightUI\Elements\Skeleton` and `Native\Mobile\Edge\CallbackRegistry`, this call now throws `InvalidArgumentException`:

```php
$tree = Skeleton::make()->a11yLabel('Loading')->onPress('open')->toArray(new CallbackRegistry);
```

Previously this published `on_press`. `SkeletonElementTest.php` now verifies that all eight fluent action and navigation cases leave the callback and navigation registries empty. The tests also cover direct model and event attributes and a callback ID supplied through `setProp()`. All 15 new cases failed before their respective guards and passed afterwards.

In Showcase, `Blade::render()` with the native precompiler active produced `firstlight.skeleton` for a labelled, full-width tag. Adding `@press`, `@doubleTap`, `@swipeDelete` or `native:model` individually raised the expected unsupported-attribute error. The compiler expands the model binding to `_change`.

## Constitutional findings

| Article | Verdict | Evidence |
| --- | --- | --- |
| I. SuperNative | PASS | `nativephp.json` maps `firstlight.skeleton` to the EDGE element and both Skeleton renderers. Native phase and transition APIs run the pulse without PHP frames. |
| II. API | PASS | `src/Components/Skeleton.php` and `src/Elements/Skeleton.php` expose a self-closing tag, `lines`, `animated` and a required label. No icons. |
| III. State | PASS | `src/Elements/Skeleton.php` checks Blade attributes and fluent state before serialization. `tests/Feature/SkeletonElementTest.php` passed 26 tests with 57 assertions, including layout classes before and after the required label. |
| IV. Platform parity | PASS | Both `SkeletonRenderer` implementations read the same props. Both Showcase builds render one, three and six lines. No action is needed for these examples. |
| V. Native expression | PASS | `SkeletonControl.swift` uses SwiftUI phase animation and `SkeletonControl.kt` uses a Compose reversing transition and Material shapes. Motion samples show a fade without layout shifts, with the six-line comparison still. |
| VI. Accessibility | BLOCKED | iPhone simulator exposed three named regions and four identical content crops under Reduce Motion. `SkeletonSnapshotTests.swift` checks larger Dynamic Type. `SkeletonTest.kt` checks a named node without a click action. Spoken output, live Android motion settings and the device matrix below remain unverified. |
| VII. Theme | PASS | Both renderers resolve `onSurface` through Native UI. Light and dark images below show the result. SwiftUI also increases opacity for increased contrast. |
| VIII. Scope | PASS | The existing activity indicator and static virtual-list placeholders do not reserve configurable text lines independently. Showcase uses the new control without changing those primitives. |
| IX. Evidence | BLOCKED | Development runs below cover both hosts. Release capture, physical accessibility and reconciliation evidence remain open. |
| X. Catalogue | BLOCKED | This review cannot establish catalogue readiness or authorize publication. |
| XI. Review | PASS | `firstlight-review-component` applied. The development checks pass and the release gate flags the incomplete checklist. |

Article XII does not apply. No constitutional amendment is proposed.

## Development evidence

- After incorporating beta9 and correcting fluent layout, `composer test -- --colors=never` passed 1,878 tests with nine skips and one ListContainer deprecation. The focused Showcase tests and plugin validation passed again. `tests/android/gradlew -p tests/android --no-daemon --max-workers=1 testDebugUnitTest` passed on the unchanged Android sources.
- Showcase used a fresh Composer path install. Its installed `Skeleton.php` matched the corrected source byte for byte. The consumer PHP tests and plugin validation below ran again after the fix. The iOS suite, native host builds and approved captures predate this PHP-only fix. Neither renderer changed.
- `bin/typecheck-ios --active` and `xcodebuild` build-for-testing followed by test-without-building for `FirstlightIOSControls` on iPhone 17 Pro, iOS 27.0: 404 executed, nine skipped, zero failures.
- Showcase: `php artisan test` passed 379 tests, including the suite containing `ShowcaseNavigationTest.php`; the focused Skeleton run passed two tests. `php artisan native:plugin:validate ../nativephp` passed. Both `native:build --simulated` on iOS and `native:run android --build=release --no-tty --fresh` used local package overrides verified in the bundle. The stock Showcase lock pins beta4 and does not supply Skeleton.
- `/components/skeleton` replaces three animated lines with notes and restores them on iOS. The single line pulses and the six-line block remains still. Android motion evidence came from Paparazzi. `/captures/skeleton` omits the toggle and navigation chrome. The example error message belongs to the host, not a Skeleton state.

## Release checklist

- [x] Maintainer approved all four development captures on 2026-12-31 at 22:49 UTC: [iOS light](../../docs/screenshots/skeleton/ios-light.png), [iOS dark](../../docs/screenshots/skeleton/ios-dark.png), [Android light](../../docs/screenshots/skeleton/android-light.png), [Android dark](../../docs/screenshots/skeleton/android-dark.png). `bin/capture-doc-screenshots Skeleton` used iPhone 17 Pro (iOS 27.0, `C2AB68C3-3ED0-4BAE-B081-6C636C670145`) and `emulator-5584` (`EventCheck_API_37`).
- [x] Reject unsupported actions and bindings, add regression coverage and repeat the contract review.
- [ ] Verify the exact package in clean Showcase and package checkouts, repeat both host builds and suites, capture with `--release`, review any changed images and pass `bin/check-component Skeleton`.
- [ ] Physical iOS: record model, OS, tester, date and revisions. Check one VoiceOver label per block without repeated announcements, AX5, Increase Contrast, Reduce Motion, RTL and light/dark appearance. Toggle notes rapidly offline and confirm only the intended pulse returns.
- [ ] Physical Android: record model, OS, tester, date and revisions. Check TalkBack labels without repeats, maximum font and display scale, high contrast, animator scale zero and restored, RTL and light/dark appearance. Repeat the rapid offline toggle and check for stale blocks or unexpected actions.
