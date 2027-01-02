---
title: Transient Feedback maintained contract
description: Current public, wire, ownership, queue, lifecycle, accessibility, platform, failure, and evidence contract for app-level Transient Feedback.
status: current
audience: maintainer
sources:
  - Constitution.md
  - composer.json
  - nativephp.json
  - Package.swift
  - spec/screenshots.json
  - vendor/nativephp/mobile-ui/nativephp.json
  - src/Facades/Feedback.php
  - src/Feedback/PendingFeedback.php
  - src/Feedback/FeedbackManager.php
  - src/Feedback/FeedbackStore.php
  - src/Feedback/FeedbackRecord.php
  - src/Feedback/FeedbackTone.php
  - src/Feedback/FeedbackDismissReason.php
  - src/Events/FeedbackActionPressed.php
  - src/Events/FeedbackDismissed.php
  - src/Elements/FeedbackCenter.php
  - src/Elements/FeedbackItem.php
  - src/NativeComponents/FeedbackCenter.php
  - src/Support/CallbackExpression.php
  - src/FirstlightServiceProvider.php
  - resources/views/native/feedback-center.blade.php
  - resources/ios/FeedbackCenterState.swift
  - resources/ios/FeedbackCenterControl.swift
  - resources/ios/FeedbackCenterHost.swift
  - resources/ios/FirstlightUIInit.swift
  - resources/android/FeedbackCenterState.kt
  - resources/android/FeedbackCenterControl.kt
  - resources/android/FeedbackCenterHost.kt
  - resources/android/FirstlightUIInit.kt
  - tests/Feature/TransientFeedbackApiTest.php
  - tests/Feature/FeedbackCenterTest.php
  - tests/Feature/PluginManifestTest.php
  - tests/ios/FeedbackCenterTests.swift
  - tests/ios/FeedbackCenterSnapshotTests.swift
  - tests/android/src/test/kotlin/dev/firstlightui/plugins/firstlight_ui/ui/FeedbackCenterTest.kt
---

# Transient Feedback Maintained Contract

## Purpose and public boundary

Transient Feedback is a process-local app service for brief queued outcomes. The public authoring identity is `FirstlightUI\Facades\Feedback`; there is no public Blade tag, consumer-authored host, model, or direct renderer API.

The complete factory surface is `message(string)`, `success(string)`, `warning(string)`, and `danger(string)`, each returning immutable `PendingFeedback`. The builder surface is `id(string): self`, `action(string $label, string $key): self`, `hold(): self`, and `send(): string`. `Feedback::dismiss(string $id): bool` is the only programmatic removal API.

`FeedbackTone` has exactly `default`, `success`, `warning`, and `danger`. `FeedbackDismissReason` has exactly `timeout`, `manual`, and `action`.

## Official primitive audit

Installed `nativephp/mobile-ui` 0.3 has no toast, snackbar, feedback, or app-level message element in its manifest. A screen-authored composition also cannot own a queue across navigation or contribute package chrome. Transient Feedback therefore uses paired Firstlight root hosts while retaining official EDGE publication, stable callbacks, SwiftUI, Jetpack Compose, and Material 3.

The feature must not use `Dialog::toast`, `nativephp_call`, a WebView, a manifest `bridge_functions` entry, or a screen-local overlay. Semantic outcomes return only through official EDGE press callbacks. Native timing, focus, animation, and queue presentation stay on the platform thread.

## PHP ownership and records

`FirstlightServiceProvider::register()` binds one process-local singleton `FeedbackStore` and `FeedbackManager`. `FeedbackStore` is an insertion-ordered map keyed by record ID. A new ID appends; replacing an existing ID changes its record without moving it. `all()` returns FIFO values and `remove()` returns the removed record or `null`.

`FeedbackRecord` owns `id`, `message`, `tone`, `hold`, `actionLabel`, and `actionKey`. IDs, messages, labels, and keys reject blank values but preserve authored non-blank whitespace. Action label and key must both be null or both present. `PendingFeedback::send()` uses the authored ID or a generated UUID.

The store intentionally has no persistence adapter. Navigation preserves the singleton, but process termination empties the queue.

## Package chrome and wire contract

The service provider registers the internal component tag `firstlight-feedback-center` and contributes `resources/views/native/feedback-center.blade.php` through `ChromeContributorRegistry` on every screen. Consumers do not author or install this host.

The child component publishes one layout-free sentinel `firstlight.feedback-center` with zero or more layout-free `firstlight.feedback-item` children. Native frame decoding observes normalized `firstlight_feedback_center` at the root and consumes it through a registered root host named `firstlight.feedback-center`; child type matching remains `firstlight.feedback-item` after the consumed center is decoded.

Each item publishes:

| Wire prop | Publication contract |
| --- | --- |
| `feedback_id` | Required stable string ID. |
| `message` | Required non-blank message. |
| `tone` | One of the four exact wire tones. |
| `hold` | Required Boolean lifetime mode. |
| `action_label` | Present only with a complete optional action. |
| `on_action` | Package-owned callback present only with `action_label`; routes `action(id, key)`. |
| `on_timeout` | Present only for automatic records; routes `dismiss(id, timeout)`. |
| `on_manual` | Present for every record; routes `dismiss(id, manual)`. |

Publishing `on_manual` for every record is an internal ownership requirement. It routes Firstlight's visible dismiss control and Android's Material snackbar accessibility dismiss semantic, which exists for automatic, actionable, and held states, to the package child registry. It does not create a public prop. Firstlight's visible dismiss control appears on both platforms for held records and for automatic records with an action, so a timed Undo can be cleared before its timeout; automatic records without an action have no visible close button. Both native queues accept manual completion for any visible record that carries `on_manual`, and a manual completion cancels the record's pending timeout. There is no swipe-to-dismiss gesture: it would compete with scroll and system edge gestures near the bottom bars, and the visible control already gives every input method a dismissal path.

Callback IDs belong to the package `FeedbackCenter` child registry, never the consumer screen registry. NativePHP derives callback IDs from the expression string. Navigation renders of unchanged records retain their IDs in a fresh host registry. Each send, including a same-ID update, increments the record's publication generation in its callback expressions and produces fresh callback IDs. That generation distinguishes callback expressions; it is not a stale-event authorization check. The semantic ID, not a callback ID or native node ID, owns queue identity.

## Application outcomes

`FeedbackCenter::action($id, $key)` removes the record before validating the stored key. A missing record, duplicate callback, or mismatched key emits nothing. A valid action dispatches `FeedbackActionPressed($id, $key)` and then, in `finally`, `FeedbackDismissed($id, Action)`. An action-listener failure propagates after the dismissal event is dispatched.

`FeedbackCenter::dismiss($id, $reason)` accepts only `timeout` or `manual`. Malformed reasons and `action` fail closed without removal. A valid callback removes once and dispatches one `FeedbackDismissed`. `FeedbackManager::dismiss($id)` removes without either application event.

The events are final readonly payloads: `FeedbackActionPressed::$id/$actionKey` are strings; `FeedbackDismissed::$id` is a string and `$reason` is `FeedbackDismissReason`.

### Active-screen delivery decision

Use installed Mobile 4.6's official synchronous `NativeComponent::emit()` from the package-owned child, in addition to the existing Laravel `event()`. Do not add a concern, custom dispatcher, or `BroadcastsGlobally`. Inspection of `vendor/nativephp/mobile/src/Edge/NativeComponent.php` shows `emit()` invokes ancestor `#[On]` listeners and the enclosing interaction re-renders; `dispatch()` queues component delivery until after the action returns. Synchronous emission preserves action/dismissal order even when a screen listener throws. `dispatchNativeEvent()` and `Events/Concerns/BroadcastsGlobally.php` implement the opposite direction: an incoming native event is additionally sent to Laravel. Marking a PHP event alone cannot deliver it to a screen.

For each outcome Laravel listeners run before the matching screen listener. The successful sequence is Laravel action → screen action → Laravel dismissal → screen dismissal. Component payloads use named `id` / `actionKey` and `id` / `reason` arguments; `reason` is the enum instance, not its wire string and not the whole event object. Action removal precedes all listeners. The existing `finally` covers both Laravel and screen action exceptions. Exceptions propagate; a Laravel exception skips that outcome's screen emission, and a dismissal exception can supersede an action exception. Programmatic dismissal stays silent.

The complete screen-local Undo example is maintained in [Transient Feedback: Undo on the active screen](../../docs/components/transient-feedback.md#undo-on-the-active-screen). Its contract is: archive changes state and saves the generated feedback ID; `#[On(FeedbackActionPressed::class)] undo(string $id, string $actionKey)` restores only the matching ID/key; `#[On(FeedbackDismissed::class)] feedbackDismissed(string $id, FeedbackDismissReason $reason)` clears the matching pending ID after the action or on timeout/manual dismissal; `render()` returns a chrome-wrapped tree showing the updated state. The native callback interaction publishes that state without an explicit render call.

Delivery is to the current screen's ancestor chain, never an off-screen originating instance or unrelated sibling. Cross-navigation Undo requires application-owned authorized persistence and Laravel listeners, not retained screen state. Do not perform the same business mutation in both Laravel and screen listeners. Direct application `event()` calls remain Laravel-only.

Exactly-once consumption remains keyed by semantic ID. Publication generation continues to distinguish callback expressions, not authorize events: a still-owned callback from an older same-ID publication can consume the current record once if its action key matches. Subsequent stale/current callbacks see no record and emit neither Laravel nor screen outcomes. No new per-generation rejection or event replay is introduced by this delivery fix.

## Native queue and reconciliation

Each platform renders one record. Top and bottom use FIFO. Corner selects held records in FIFO order before non-held records in reverse publication order. Same-ID publication refreshes content, node ID, and callbacks in place without restarting elapsed time. Programmatic absence removes a record silently and advances the queue.

Completing an item inserts a native tombstone and advances immediately. A stale frame cannot resurrect or re-complete that ID; the tombstone is released only after a later publication omits the ID. Stale action, timeout, manual-dismiss, and host-dismiss results are bound to the initiating semantic ID and cannot affect its successor.

Duplicate IDs in one frame, blank identity/message, unsupported tone, and missing lifetime callbacks are ineligible. An incomplete action label/callback pair normalizes to no action; it does not make an otherwise eligible record ineligible. Automatic records require `on_timeout`. Held records require `on_manual`. Android additionally requires `on_manual` on all eligible records because its native snackbar dismiss semantic exists independently of Firstlight's visible close control. A fully empty center resets queue timing and the absence epoch.

## Timing, focus, and lifecycle

For top and bottom the automatic base duration is four seconds plus one second per 40 characters beyond the first 40, capped at ten seconds for message reading time. An action adds two seconds so a person has time to reach it; the visible dismiss control, not a shorter timeout, lets them clear actionable feedback sooner. Held records have infinite duration.

Corner uses four seconds for default and success, ten with an action, and no timeout for warning or danger. Neither time spent showing a persistent problem nor time reading an open card counts against a same-ID tick. At chrome publication the provider silently removes non-held corner warnings and dangers previously published for another screen instance. It tracks record objects weakly so new sends with reused IDs survive.

iOS doubles the resulting duration when VoiceOver or Switch Control is active. Android API 29 calls `AccessibilityManager.getRecommendedTimeoutMillis` with the calculated base plus text and icon content flags, adding the controls flag for actionable or held feedback. This platform policy is deterministic and injectable in tests.

Only foreground, unfocused time accrues. iOS pauses below active `scenePhase` and while an action or dismiss button owns accessibility focus. Android pauses below lifecycle `RESUMED` and while a feedback control owns focus. Resume resets the native clock origin without charging background time. Policy or same-ID content changes preserve elapsed time; shortening below elapsed completes once through the refreshed callback, immediately or on resume as appropriate.

The PHP singleton survives screen navigation. Package chrome remounts the child component for the current screen, republishes the full store, and refreshes child-owned callbacks. Application backgrounding pauses the renderer queue rather than changing PHP records. Process death clears PHP memory and native presentation; no restore is promised.

## Accessibility and platform expression

`firstlight.feedback.position` publishes `top` or `corner` on the center. Missing or unsupported values preserve the bottom wire shape. Individual records never set placement. Top feedback enters from above when motion is enabled and clears the status bar, side insets and visible top navigation. A screen without a bar reserves no navigation height. iOS measures the navigation bar relative to the host safe area. Android reserves the expanded Material bar and any stacked search row from the NativePHP root configuration.

Corner publishes `done_label`, `problem_label`, `show_hint` and `close_label` on the center. Held items use the full top notice. Otherwise a 30-point/dp circle sits below the trailing edge of the bar in a 44-point/48-dp button. The green tick draws in 0.45 seconds; the red exclamation pulses twice. Reduced motion uses fades. The badge excludes the visible record. The button combines Done or Problem with the full message and a hint. Its anchored card exposes the message, optional `on_action` and Close. Close and outside taps use `on_manual`, required for all corner items.

Both hosts announce each newly visible semantic ID once and do not repeat the announcement for same-ID content updates. Tone is conveyed through a distinct native symbol as well as colour, and symbols are decorative to assistive technology. Text wraps without truncation. Labelled actions remain native controls.

iOS composes a SwiftUI notice up to 560 points wide using SF Symbols and `Button`, with at least 44-point actions, `ViewThatFits` reflow, safe-area padding, dark mode, Dynamic Type, VoiceOver/Switch Control policy, and opacity-only Reduced Motion transitions. The notice uses Liquid Glass on iOS 26 and later.

Warning feedback uses the shared `warning` / `on-warning` surface and content pair on both platforms (an opaque warning surface replaces the iOS material for that tone). PHP publishes `warning_color`, `on_warning_color`, `dark_warning_color`, and `dark_on_warning_color` on each feedback item through `FirstlightUI\Support\WarningColors::props()`. Defaults are `#B45309` / `#FFFFFF` in light appearance and `#FBBF24` / `#1C1917` in dark appearance; effective NativePHP theme overrides take precedence. This is independent of `accent` and shared with Status Label and Callout.

Android composes a Material 3 `Snackbar`/`SnackbarHost` with at least 48-dp actions and decorative vector drawing. Default, success, and danger use Material's inverse-surface snackbar, with the action in the opposite appearance's theme primary (Mobile UI maps `inversePrimary` to `primary`), or the snackbar text colour below 4.5:1, as iOS keeps one neutral material, with the tone in the icon's shape and its colour taken from the opposite appearance's theme (falling back to the text colour below 3:1); warning keeps the shared warning pair. The action sits beside the message, which wraps, and moves to its own line only at font scale 1.5 and above. The host adds navigation-bar and IME padding at the bottom, a polite TalkBack live region, and the API 29 recommended-timeout adapter.

Native visuals need not have pixel parity. Both hosts must preserve placement-specific ordering, one visible item, outcome ordering, pause/resume, stale-event isolation, and the same authored PHP example.

## Failure and exclusion boundary

PHP validation throws `InvalidArgumentException` before publication for blank authored data or incomplete direct records. Native decoders omit records with invalid identity, message, tone, or required lifetime callbacks without crashing, while incomplete action metadata normalizes to no action. Unsupported dismiss reasons, wrong action keys, duplicates, zero lifetime callbacks, and stale results fail closed. No code path silently substitutes a different tone for an eligible malformed record.

Excluded public capabilities are Blade authoring, host installation, arbitrary duration or position, multiple actions, disabled/loading/model state, rich content, custom icons, swipe configuration, per-platform copy, untyped styling, durable persistence, and external queue mutation. Any such addition requires a new shared contract and paired-platform evidence.

## PHP testing fake

`Feedback::fake()` swaps the facade binding for a fresh `FeedbackFake`, leaving the native host's real store untouched. The final production manager and immutable pending builder remain in use against an isolated store. Only successful `send()` calls append readonly `FeedbackRecord` values to chronological history, including same-ID updates. Programmatic dismissal does not erase that history.

`assertSent(callable)` requires at least one matching record; `assertNotSent(callable)` requires no match; `assertNothingSent()` requires an empty history. Failures are PHPUnit assertion failures. `sent(?callable)` returns a snapshot collection, optionally filtered, with full semantic fields including application `actionKey`. Builder validation and authored/generated IDs retain production semantics. This fake supplies PHP application-test evidence only, not native lifecycle, accessibility, or renderer evidence.

## Compatibility and evidence boundary

The declared floors are PHP 8.4, NativePHP Mobile 4.9, NativePHP Mobile UI 0.11, iOS 18.2, Android API 29, and Swift tools 6.2. `nativephp.json` must retain exact init functions `registerFirstlightUI` and `dev.firstlightui.plugins.firstlight_ui.registerFirstlightUI`, with no `bridge_functions` key.

Current executable evidence covers the PHP facade/store/events, child-registry callbacks, navigation refresh, event ordering, queue/tombstones, platform timing, lifecycle suspension, accessibility semantics, init registration, large-text and RTL test cases, and API 29 compilation. Snapshot suites and committed goldens cover tones, actions, held feedback, long copy, large text, and RTL, but only a fresh passing `verifyPaparazziDebug` establishes current Android visual-regression evidence. The registered showcase route is `/captures/transient-feedback` with a focused `TransientFeedbackCaptureTest.php` command and four standard image outputs.

The showcase fixture, runtime screenshot matrix, simulator/emulator execution, VoiceOver, TalkBack, and physical-device review are separate evidence. `bin/check-transient-feedback --development` may report absent evidence without failing. Release mode uses the default sibling showcase or `--showcase=PATH`. Both roots must be clean Git worktrees. The showcase must contain the canonical route plus the exact Task 6 capture component, view, and focused test paths. Before execution, the focused test must resolve `Native\Mobile\Testing\Native` (with ordinary aliases or a fully qualified name), visit exactly `/captures/transient-feedback`, assert the `Firstlight Transient Feedback` capture screen identity, and assert the single deterministic `FeedbackStore` record: success tone, `Appointment saved`, `transient-feedback-capture`, held lifetime, `Undo`, and `undo-save`. The exact manifest command then runs without a shell through a continuously drained process with a five-second timeout and a 4,000-byte combined diagnostic ceiling.

The diagnostic reserves 2,000 bytes per stream, reported stdout then stderr rather than as an interleaved transcript. Early stdout flooding cannot crowd out later stderr; both streams continue draining after capture fills.

PNG validation reads no whole screenshot, combined IDAT payload, or complete decoded image into memory. Files are limited to 32 MiB, individual chunks to 16 MiB, portrait dimensions to 4096 by 8192 and 20 million pixels, and expected decoded scanlines to 64 MiB. The gate checks every chunk CRC, streams consecutive IDAT bytes through incremental zlib inflate, enforces the exact scanline count and filter bytes for either non-interlaced data or all seven Adam7 passes, and requires an empty IEND at EOF. A compressed stream that expands beyond the format-derived scanline count is rejected before it can act as a zip bomb.

### Release review schema

`spec/reviews/transient-feedback-alpha.md` uses the maintained-page frontmatter title `Transient Feedback alpha review evidence`, `status: current`, and `audience: maintainer`. Its two-column `Field | Evidence` identity table contains exactly one row for each of:

- `Component` with `Transient Feedback`;
- `Capture mode` with `release`;
- `Review date` in `YYYY-MM-DD` form;
- a substantive `Reviewer`;
- a real `Reviewed package revision`;
- the exact clean `Showcase revision` HEAD;
- substantive `iOS release target` and `Android release target` descriptions.

The reviewed package commit must exist and be an ancestor of package HEAD. From that revision through HEAD, the only permitted publication paths are `spec/reviews/transient-feedback-alpha.md` and the four manifest PNG paths. Production, tests, public documentation, specifications, gates, and unrelated generated artefacts cannot change after the reviewed source revision.

The four-column `Variant | Path | Result | Detail` table contains each manifest variant exactly once, its exact manifest path, `PASS`, and at least 24 bytes of meaningful detail. The three-column `Evidence | Result | Detail` table contains exactly one substantive row for each of `Focused showcase test`, `Release screenshot capture`, `iOS platform runtime`, `Android platform runtime`, `Navigation and background lifecycle`, `VoiceOver`, `TalkBack`, `iOS physical device`, `Android physical device`, and `Visual approval`. Every row uses `PASS`, except `Visual approval`, which uses `APPROVED`; every detail is at least 24 meaningful bytes. The visual-approval detail also names the exact recorded reviewer and review date.

Missing or duplicate rows, wrong screenshot paths, placeholder hashes, open checklist items, and empty or one-character evidence are release-blocking. Placeholder words are matched case-insensitively as complete words anywhere in identity values, reviewer/date/targets, screenshot details, or evidence details; this includes `PLACEHOLDER`, `TBD`, `TBC`, `UNKNOWN`, `OPEN`, `PENDING`, `DEFERRED`, `NOT RUN`, `SKIP`, `SKIPPED`, `TODO`, `FIXME`, `SAMPLE`, `FAKE`, `DUMMY`, `BLOCKED`, `FAIL`, and `FAILED`. Word matching does not reject incidental substrings such as “sampled”. The future review file is not created until real Task 8 evidence exists.
