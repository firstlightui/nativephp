---
title: Firstlight UI documentation
description: Build a standard NativePHP forms app, by hand or with a coding agent, from genuine SwiftUI and Jetpack Compose controls, Laravel validation, and tested recipes.
type: reference
audience: consumer
sources:
  - composer.json
  - nativephp.json
  - resources/boost/guidelines/core.blade.php
  - resources/boost/skills/building-firstlight-screens/SKILL.md
  - resources/boost/skills/firstlight-init/SKILL.md
  - CHANGELOG.md
---

# Firstlight UI Documentation

Firstlight is the app-shell layer for NativePHP. Install it with Laravel Boost,
and you or your coding agent have what a standard forms app needs: lists and
detail, search, forms with Laravel validation, settings, sheets and dialogs, and
feedback.

Every control is a genuine SwiftUI control on iOS and a Jetpack Compose
Material 3 control on Android. One Blade API becomes the right pattern on each
platform. Navigation chrome comes from NativePHP's own native chrome, and
VoiceOver, TalkBack, larger text, right-to-left layout, and Reduce Motion reach
every control the way they reach the platform's own apps.

## Start with a recipe

Each recipe is a complete screen you can copy. Each one runs unchanged in the
[showcase app](https://github.com/firstlightui/showcase), whose Pest tests
exercise it. Build the list and detail flow first: it is the app shell the other
recipes run inside.

- [Build a list and detail flow](how-to/build-a-list-detail-flow.md) — Give the app a native navigation shell with a list screen that pushes a detail screen.
- [Build a searchable list screen](how-to/build-a-searchable-list-screen.md) — Search, paginate, refresh, open, and delete records from one native List.
- [Build a large list screen](how-to/build-a-large-list-screen.md) — Scroll thousands of local records with a virtual list that builds only the visible rows.
- [Build a form screen](how-to/build-a-form-screen.md) — Validate with a Form Request, show field and form-level errors, and save with Feedback.
- [Build a settings screen](how-to/build-a-settings-screen.md) — Group switches and pickers in native sections that save on change.
- [Build a photo upload screen](how-to/build-a-photo-upload-screen.md) — Crop, validate, and save a photo to a model only when the user taps Save.
- [Build an app lock screen](how-to/build-an-app-lock-screen.md) — Hide the app in the app switcher, lock it after time away, and unlock with Face ID, Touch ID, or a fingerprint.
- [Add Siri and app icon shortcuts](how-to/add-app-shortcuts.md) — Open screens or run PHP from Siri, Spotlight, the Shortcuts app, and the app icon's long-press menu, even when the app is closed.
- [Scan documents and read their text](how-to/scan-documents.md) — Scan paper documents with the system scanner and read their text on the device with Local OCR.
- [Record and upload audio](how-to/record-and-upload-audio.md) — Upload playable AAC chunks as you record and recover after an interruption.
- [Recognise speech on the device](how-to/recognise-speech.md) — Add a mic button with Local Speech, preview text as someone speaks and keep the final transcript.
- [Generate text on the device](how-to/generate-text-on-device.md) — Stream answers from the phone's own language model with Local AI, and fall back where it can't run.
- [Let people customise their tabs](how-to/let-people-customise-tabs.md) — Let people rearrange the tab bar with a More screen and a drag-and-drop editor, within the tabs, locks and limits you declare.
- [Add Live Activities](how-to/add-live-activities.md) — Show live progress on the lock screen with a Live Activity on iOS and a Live Update on Android, with a button that runs PHP while the app is closed.
- [Add Control Center controls and Quick Settings tiles](how-to/add-quick-controls.md) — Toggles and buttons in Control Center and Quick Settings that run PHP, even when the app is closed.
- [Add home and lock screen widgets](how-to/add-widgets.md) — Home Screen and Lock Screen widgets filled from PHP, with buttons that run PHP while the app is closed.
- [Add chat to your app](how-to/add-chat.md) — Native one-to-one and group chat with an offline outbox, receipts, typing, photos and files, on your own Laravel backend.

## Get started

- [Installation](getting-started/installation.md) — Install Firstlight and Laravel Boost, and make the native renderers available to a NativePHP application.
- [Start a new app](getting-started/start-a-new-app.md) — Describe your app to a coding agent, confirm the plan it proposes, and get a themed NativePHP app with Firstlight screens, the plugins it needs, and Pest tests.
- [Build with a coding agent](getting-started/build-with-a-coding-agent.md) — What the Boost guideline, the `firstlight-init` and `building-firstlight-screens` skills, and `llms.txt` give your agent.
- [Add your first component](getting-started/first-component.md) — Add a complete Segmented control with server-backed state.
- [Theming](getting-started/theming.md) — Configure the semantic NativePHP theme tokens inherited by Firstlight components.
- [Use custom icons](how-to/use-custom-icons.md) — Install SVGs from Lucide, Heroicons, Font Awesome and other sets with `firstlight:icon`, and draw them as native icons in Firstlight controls.
- [Support landscape and iPad](how-to/support-landscape-and-ipad.md) — Turn on landscape and iPad in NativePHP's config, and use Firstlight's Android tab bar so tabs make room for the keyboard and short landscape screens.

## Laravel on native screens

- [Guard screens](how-to/guard-screens.md) — Keep signed-out or locked users off protected screens with route middleware, re-check on resume, and test both.
- [Validate fields](how-to/validate-fields.md) — Show Laravel validation messages on Firstlight fields with `validate()`, `validateOnly()`, and Form Requests.
- [Submit forms](how-to/submit-forms.md) — Validate Firstlight fields, run a PHP action once, and publish success Feedback.
- [Authorize actions](how-to/authorize-actions.md) — Hide, disable, or guard Firstlight actions with Laravel Gate and Policy decisions.
- [Paginate lists](how-to/paginate-lists.md) — Bind Laravel paginators to List pull-to-refresh and end-reached.
- [Destroy list items](how-to/destroy-list-items.md) — Authorize Confirmation Dialog deletion of List rows by stable keys.
- [Keep drafts across navigation](how-to/keep-drafts.md) — Keep a screen's unsaved changes when the user goes back, and offer them when the screen reopens.
- [Show connectivity and refresh on reconnect](how-to/show-connectivity.md) — Show Offline and sync status in the nav bar subtitle, display your app's write queue, and refresh stale data when the device comes back online.
- [Reach a private API over Tailscale](how-to/reach-a-private-api.md) — Sign in by browser, QR code or auth key and route a Laravel HTTP request through Tailnet on iOS and Android.
- [Show data freshness](how-to/show-data-freshness.md) — Tell users how old a screen's data is, that they're seeing cached data while offline, and that a refresh failed, with a Try again action.
- [Play haptics](how-to/play-haptics.md) — Use the haptics Firstlight controls and Feedback already play, give keypads and buttons a touch haptic, play outcomes from PHP, and turn haptics off.
- [Test screens](how-to/test-screens.md) — Scaffold a screen with `make:firstlight-screen` and test fields, lists, dialogs, and Feedback with `Native::test()`.
- [Localize chrome](how-to/localize.md) — Override Firstlight-owned chrome labels and inherit application locale and timezone for Date and Time pickers.

## Understand Firstlight

- [What Firstlight is](concepts/firstlight-and-mobile-ui.md) — The app-shell layer for NativePHP: what Firstlight provides, what NativePHP and Mobile UI provide, and what Firstlight is not.
- [Accessibility](concepts/accessibility.md) — What VoiceOver, TalkBack, larger-text, right-to-left, and Reduce Motion users get, what is tested, what is still unverified, and what your app owns.
- [SuperNative components](concepts/supernative-components.md) — Understand how an EDGE component becomes genuine platform UI.
- [Server-authoritative state](concepts/server-authoritative-state.md) — Understand interaction, PHP acceptance, and native reconciliation.

## Components

- [Activity Indicator](components/activity-indicator.md) — Communicate indeterminate native activity with semantic sizes and one polite appearance announcement.
- [Skeleton](components/skeleton.md) — Reserve space for loading text with pulsing or static lines.
- [Button](components/button.md) — Look up labelled actions, semantic variants, loading and disabled states, accessibility, and adapter behaviour.
- [Callout](components/callout.md) — Present persistent semantic messages with one optional labelled action.
- [Transient Feedback](components/transient-feedback.md) — Publish queued app-level outcomes with semantic tones, optional actions, and automatic or held lifetime.
- [Badge](components/badge.md) — Present compact display-only counts or short markers with semantic tones and contextual accessibility.
- [Checkbox](components/checkbox.md) — Configure strict Boolean form and checklist state with server-authoritative proposals.
- [Choice Group](components/choice-group.md) — Configure visible single-radio or multiple-checkbox choice rows with stable values.
- [Reorder List](components/reorder-list.md) — Let people reorder items, optionally across sections, by dragging or with accessibility actions.
- [Chat](components/chat.md) — Show a conversation with grouped bubbles, photos and files, receipts, typing and a windowed mode for long chats.
- [Chat Composer](components/chat-composer.md) — Write and send messages with a growing field, attachments and throttled typing events.
- [Media](components/media.md) — Capture one image or document into Storage with optional crop and ValidatesFields.
- [Alert Dialog](components/alert-dialog.md) — Present one native acknowledgement with a single action.
- [Confirmation Dialog](components/confirmation-dialog.md) — Ask for one native confirmation with explicit cancellation and destructive action semantics.
- [Modal](components/modal.md) — Present authored content in a full-screen native overlay with server-controlled dismissal.
- [Bottom Sheet](components/bottom-sheet.md) — Present authored content in a native bottom sheet with server-controlled dismissal.
- [Date Picker](components/date-picker.md) — Choose strict nullable calendar dates with inclusive bounds and native confirmation.
- [Time Picker](components/time-picker.md) — Choose strict nullable wall-clock times with localized native confirmation.
- [Icon Button](components/icon-button.md) — Configure compact icon-only actions, platform icon overrides, semantic variants, states, and accessibility.
- [List Item](components/list-item.md) — Configure tappable application rows with leading identity, trailing affordances, disabled behaviour, and platform icon overrides.
- [List](components/list.md) — Compose finite vertical collections of List Item rows with optional grouped sections and refresh or pagination hooks.
- [List Section](components/list-section.md) — Group List Item rows with optional headers and footers inside a parent List.
- [Pill Group](components/pill-group.md) — Configure compact single- or multiple-selection native options.
- [Progress](components/progress.md) — Communicate determinate or indeterminate work with strict values and native accessibility.
- [Segmented](components/segmented.md) — Look up the Segmented control's complete public contract and platform evidence.
- [Tabs](components/tabs.md) — Switch between sections of one object with stable values, counts, and native tab semantics.
- [Search Field](components/search-field.md) — Configure native query entry, clear, submission, and synchronisation behaviour.
- [Select](components/select.md) — Choose one stable string or integer value with automatic searchable presentation for larger option sets.
- [Slider](components/slider.md) — Choose one strictly validated numeric value from an evenly spaced native range.
- [Stepper](components/stepper.md) — Increment or decrement an exact bounded number while PHP remains authoritative.
- [Status Label](components/status-label.md) — Look up display-only status text, semantic tones, accessibility, and platform evidence.
- [Metric](components/metric.md) — Display one labelled value with tabular figures, optional detail and grouped accessibility.
- [Text Field](components/text-field.md) — Configure native single-line editing, input hints, icons, and synchronisation.
- [Text Area](components/text-area.md) — Configure native multiline editing, line bounds, validation, accessibility, and synchronisation.
- [Code Editor](components/code-editor.md) — Edit JSON, YAML, env, and plain text with native indentation, a key row, and follow mode for live logs.
- [Chip Bar](components/chip-bar.md) — Put picker chips in one scrolling row that peeks once to show there are more, without moving under Reduce Motion.
- [Toolbar](components/toolbar.md) — Give a screen a bottom row of icon actions with one separate primary action, drawn by each platform's own toolbar.
- [Toolbar Item](components/toolbar-item.md) — Configure one toolbar action, menu or primary action with badges, disabled state and accessibility.
- [Switch](components/switch.md) — Configure native boolean settings, server-authoritative state, and accessibility.

## Reference

- [ValidatesFields](reference/validates-fields.md) — Look up the public `validate()` contract, MessageBag binding, and current limitations.
- [Screen assertions](reference/screen-assertions.md) — Look up the Firstlight `Native::test()` assertions and the `make:firstlight-screen` options.
- [Compatibility](reference/compatibility.md) — Check the currently supported PHP, NativePHP, iOS, Android, and Swift versions.
