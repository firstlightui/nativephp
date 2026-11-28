---
title: Sound support research
description: What sound support NativePHP Mobile, its plugins, Mobile UI and Firstlight have today, what each platform offers, and where each idea would belong.
status: research
audience: maintainer
sources:
  - src/Haptics/Haptic.php
  - src/Feedback/FeedbackTone.php
  - resources/android/FirstlightHaptics.kt
  - spec/reference/haptics.md
  - spec/reference/catalogue-boundary.md
---

# Sound support in NativePHP Mobile and Firstlight

Research only; nothing here is built. Sources: `nativephp/mobile` 4.9.0 and the other plugins in Showcase's vendor folder, `NativePHP/mobile-air` main (at `5c33ad7`, 27 Nov 2026), the plugins' public GitHub repositories, the NativePHP marketplace, and this repository.

## Short answer

- **NativePHP core plays no sound.** Its only sound call is `AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)`, which is how iOS runs `Device::vibrate()`. Core does play web audio: Android WebViews allow autoplay (`mediaPlaybackRequiresUserGesture = false`), and iOS allows inline media playback. Plugins can bundle sound files (`assets` to `res/raw/` or iOS `Resources/`) and can declare the iOS `audio` background mode. Upstream main has no sound work and no sound issues open. Two related issues exist: #74, where the OS killed the PHP runtime during background audio and the WebView could not recover (closed), and #144, about `getUserMedia` on Android (open).
- **Mobile UI and Firstlight play no sound.** They play haptics only. Firstlight has a full haptic vocabulary (`Haptic`, `Haptics::impact()`, control defaults, Feedback tones). None of its controls calls `playSoundEffect`, `playInputClick` or any audio API.
- **Plugins cover playback, recording and speech, but not UI or system sounds.** Nobody offers system sounds, Android click sounds, notification-tone playback or sounds paired with haptics.
- **The biggest gap is the iOS audio session.** Every plugin sets the shared `AVAudioSession` itself, and the last one wins. sfx uses `.playback`, so its sounds **ignore the silent switch and stop other apps' audio**. That is wrong for UI sounds.

## What exists today

| Package | What it does | How it plays | Silent switch / ringer |
| --- | --- | --- | --- |
| Core `Device::vibrate()` | Vibrates | iOS `kSystemSoundID_Vibrate`; Android a 200 ms one-shot | Vibration only |
| Core `Microphone` facade, with the official `nativephp/mobile-microphone` (free) | Records m4a, with pause, resume and level metering | `AVAudioRecorder`; Android foreground service type `microphone`, `RECORD_AUDIO` | Saves the previous session category and restores it afterwards (the only plugin that does) |
| `stupidbrains/mobile-sfx` 1.0.0 (free; [repo](https://github.com/kirilldakhniuk/nativephp-mobile-sfx)) | `Sfx::preload([...])`, `play($name)`, `unload()` for short WAVs | iOS: one `AVAudioPlayer` per clip, session `.playback`. Android: `SoundPool`, 4 streams, `USAGE_MEDIA` | **Ignores** the silent switch, interrupts other apps' audio, and plays at media volume on Android. No system sounds, no haptics |
| `nativephp/mobile-media-player` 1.1.0 (official, free) | Shared player with play, pause, seek and volume; full-screen system player; `<video-player>` and `<animated-image>` elements | `AVPlayer` with `.playback` / `.moviePlayback`; Android `MediaPlayer`/`VideoView` | Ignores the silent switch, which is correct for media. No lock-screen controls, Now Playing info or background mode |
| `theunwindfront/nativephp-audio` 1.4.1 (free) | Music and podcast player: playlists, live streams, sleep timer, rate | Android `MediaSessionCompat` with a foreground service of type `mediaPlayback`; iOS background mode `audio`, remote commands | Ignores the silent switch (media). Handles audio focus, with focus and ducking events |
| `partek/text-to-speech` 1.2.1 (paid) | Reads text aloud with the system voices, offline | Not checked: the source is private | Not checked |
| `partek/speech-to-text`, `vikas5914/fluidaudio` | Speech recognition | Input, not output | — |
| `jvdluk/pro-vibration` (paid) | Core Haptics and `VibrationEffect` | Source is private; it may or may not use Core Haptics' audio events | — |
| `nativephp/mobile-local-notifications` (paid), `mobile-firebase` (paid), `fatlum/nativephp-push` (free) | Notifications | Sources are private, so whether they support custom notification sounds is unchecked | — |
| `partek/native-calls`, `thelemon2020/nativephp-shazamkit`, `weswecan/nativephp-mobile-osc` | CallKit/Telecom, song recognition, OSC messages | Specialist; OSC sends messages and plays no sound | — |
| Firstlight (this repository) | Haptics only, with Android impact vibrations tagged `USAGE_TOUCH` / sonification | — | Follows System Haptics and Android Touch feedback |

## What each platform offers

### System and UI sounds

- **iOS, `AudioServicesPlaySystemSound(id)`.** Plays at ringer volume and **follows the silent switch**. Clips must be 30 seconds or shorter, and their volume can't be set. Registering your own files with `AudioServicesCreateSystemSoundID` is safe. **Apple doesn't document the built-in IDs** (for example 1104, the keyboard tick, or 1057, the PIN tick). App Review doesn't reject them as private API, but they can change between releases. Use your own files, not those IDs.
- **iOS, `UIDevice.current.playInputClick()`.** Plays only from a visible input view or input accessory that adopts `UIInputViewAudioFeedback`. It follows the user's Keyboard Clicks setting and the silent switch. It is for custom keyboards and keypads, such as a PIN pad, not general buttons. **iOS controls don't click on tap**, so silence is the native default on iOS.
- **Android, `View.playSoundEffect(SoundEffectConstants.CLICK)`** (also `NAVIGATION_LEFT/UP/RIGHT/DOWN`, and `NAVIGATION_REPEAT_*` on API 34+). It follows the system **Touch sounds** setting and ringer mode, and needs no permission. Android Views click by default on `performClick`. Compose's `clickable` is believed not to play this sound, so Compose-drawn Firstlight and Mobile UI controls stay silent while native View buttons click. Check this on a device before relying on it.
- **Android, `AudioManager.playSoundEffect(FX_KEY_CLICK, FX_KEYPRESS_*, …)`.** Plays the same system effects without a View.
- **Android, `RingtoneManager.getRingtone(context, uri).play()`** with the default `TYPE_NOTIFICATION`, `TYPE_ALARM` or `TYPE_RINGTONE` URI. Plays the user's chosen tones, and `ACTION_RINGTONE_PICKER` lets the user pick one. **iOS has no public API to play the user's ringtone or notification tone.**

### Short effects with low latency

- **iOS:** `AVAudioPlayer`, prepared ahead of time, is what sfx uses. `AVAudioEngine` gives tighter timing. **The session category decides the behaviour:**
  - `.ambient`: mixes with other apps' audio and **goes quiet with the silent switch**. Use it for UI sounds.
  - `.soloAmbient` (the default): goes quiet with the silent switch but stops other apps' audio.
  - `.playback`: plays through the silent switch. Use it only for audio that is the app's purpose.
- **Android:** `SoundPool` with `USAGE_ASSISTANCE_SONIFICATION` plays on the system stream at system volume and goes quiet in silent and vibrate mode. With `USAGE_GAME` or `USAGE_MEDIA` it plays at media volume even in silent mode. sfx uses `USAGE_MEDIA`.
- **Both:** there is no public way to read the iOS silent switch. To respect it, choose the right category.

### Background audio, music and lock-screen controls

- **iOS:** `UIBackgroundModes: audio`, `MPNowPlayingInfoCenter` and `MPRemoteCommandCenter`. App Review guideline 2.5.4 allows background audio only for audible content the user expects. Don't use it to keep PHP alive.
- **Android:** a Media3 `MediaSessionService` running as a foreground service of type `mediaPlayback`, which needs the `FOREGROUND_SERVICE_MEDIA_PLAYBACK` permission. Since Android 14, Play requires a declaration form for foreground-service types. `POST_NOTIFICATIONS` (API 33+) is needed for the media notification.
- **NativePHP-specific:** issue #74 showed that a backgrounded PHP runtime can be killed mid-playback. Any player must run fully natively in the background.

### Audio session and focus (ducking, interruptions)

- **iOS:** `.duckOthers` and `.mixWithOthers` options, interruption and route-change notifications, and `setActive(false, .notifyOthersOnDeactivation)` so the music the app ducked comes back.
- **Android:** `AudioFocusRequest` with `AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK` for a short sound over the user's music. The system ducks automatically on API 26+.

### Recording

The official microphone plugin covers recording. It needs `NSMicrophoneUsageDescription`, `RECORD_AUDIO`, and a foreground service of type `microphone` for recording in the background.

### Text to speech

- **iOS:** `AVSpeechSynthesizer`, with no permission. It mixes or ducks according to the session.
- **Android:** `TextToSpeech`. Apps targeting API 30+ need a `<queries>` entry for `android.intent.action.TTS_SERVICE`.
- **Marketplace:** only a paid third-party plugin exists.

### Sounds paired with haptics

- **iOS:** Core Haptics (`CHHapticEngine`, AHAP files) can schedule **audio events in sync with haptic events**, including custom audio files. The engine follows System Haptics, and its audio follows the session category. UIKit feedback generators and SwiftUI `sensoryFeedback` play no sound.
- **Android:** there is no built-in way to pair them. Play `performHapticFeedback` and `playSoundEffect` or `SoundPool` on the same frame. Each follows its own system setting (Touch feedback, Touch sounds).

### Custom notification sounds

- **iOS:** `UNNotificationSound(named:)` plays a caf, aiff or wav file of 30 seconds or less, from the bundle or `Library/Sounds`. Push payloads use `"sound": "name.caf"`. Critical alerts, which play through the silent switch, need an entitlement that Apple must approve.
- **Android:** the sound is set on the **notification channel** when the channel is created, from a `res/raw` file, and the app can't change it afterwards. Changing the sound means a new channel ID.

## Where each idea belongs, and a small first version

The rule: general improvements go upstream, opinionated UI feedback goes in Firstlight, and anything else standalone goes in a new firstlightui plugin. Paid plugins are assumed not to change.

| Idea | Where it goes | Small first version |
| --- | --- | --- |
| **Shared iOS audio-session policy**, so sfx, media-player and microphone stop overriding each other | **Upstream, in NativePHP core** | A core `AudioSession` helper in Swift that plugins call to request a category (ambient for effects, playback for media, record) and that restores the previous one. See the comparison with the push PRs below. |
| **sfx respecting the silent switch and other apps' audio** | **Upstream, in the sfx plugin** (third party; offer a PR) | A `mode` option: `ambient` (iOS `.ambient`, Android `USAGE_ASSISTANCE_SONIFICATION`) for UI sounds, and the current `playback` mode for games. |
| **Lock-screen controls and Now Playing in the official media player** | **Upstream, in `nativephp/mobile-media-player`** | Opt-in title, artist and artwork, with play/pause remote commands. `theunwindfront/nativephp-audio` already covers full music apps, so this can stay small. |
| **Notification sounds** | **Upstream, in the free notification plugins** | A `sound` field on a local notification and on the Android channel definition, with files bundled through the existing `assets` support. |
| **Native Android click sounds on Firstlight controls** | **Firstlight** | Call `view.playSoundEffect(CLICK)` on tap in Button, Icon Button, Switch, Checkbox, Pill Group, Segmented and Tabs on Android. This follows Touch sounds, so it is off when the user turned it off. On iOS, stay silent, which matches native iOS. It is a native-parity fix, like the Android `firstlight:tabs` exception, and needs no PHP API. Verify Compose's default on a device first. |
| **Semantic UI sounds next to haptics** (`success`, `warning`, `error`, `tap`) | **Firstlight**, matching the 13 Nov decision to keep haptics in Firstlight core | A `Sound` vocabulary, a `sound` attribute next to `haptic` on controls, and an opt-in setting so Feedback tones can play a sound. Ship a few short bundled sounds. Play them through System Sound Services on iOS and `USAGE_ASSISTANCE_SONIFICATION` on Android, so both follow silent mode and mix with the user's music. Keep everything off by default. |
| **Sound paired with haptics** | **Firstlight** (same player) | iOS: a Core Haptics pattern with an audio event for `success` and `error` when sound is on. Android: play the haptic and the sound together. |
| **Keypad clicks** | **Firstlight**, only if a PIN or keypad control is added | iOS `playInputClick` from an input view; Android `playSoundEffect`. |
| **System tones** (play the user's notification or alarm tone, and a tone picker) | **New firstlightui plugin**, or upstream into sfx | Android only, using `RingtoneManager`. iOS has no API for this, which breaks Firstlight's rule that iOS and Android get the same contract, so it shouldn't be a Firstlight tag. |
| **Text to speech** | **New firstlightui plugin** (a free alternative to the paid one), or skip | `Speech::say($text, locale, rate)` with an event when it finishes, ducking other audio. |
| **Background music** | Already covered (theunwindfront, media-player) | Nothing to build. |
| **Recording** | Already covered (official microphone plugin) | Nothing to build. |

## The audio session compared with the push PRs (#780, #781)

**The shape is the same.** iOS has one process-wide object, every plugin takes it over, and the last one wins:

- **Push:** #780 handles the single `UNUserNotificationCenter` delegate, and #781 handles `setNotificationCategories`, which replaces every category.
- **Audio:** `AVAudioSession.sharedInstance()`, whose category, options and active state all apply to the whole app.

Both push PRs fix this in core without needing plugins to change. #780 puts a core router in front of the delegate and passes every call on to the plugin's delegate. #781 adds a registry that merges categories.

**The audio session is harder in two ways:**

- **Core can't wrap it.** A delegate can be chained, but plugins call `setCategory` directly, so core can't step in front of an unchanged plugin. The only way would be swizzling (replacing `setCategory`'s implementation at runtime for the whole process), which is fragile, surprising and not acceptable for a framework. Core can offer a coordinator that free plugins adopt (sfx, media-player, microphone, theunwindfront), but paid plugins that call `setCategory` themselves will still override it. Their source is private, so which ones do is unknown. CallKit-based plugins such as native-calls must own the session during a call anyway.
- **The failure is behaviour, not lost data.** With push, taps never reached PHP. Here sounds play in silent mode, other apps' music stays stopped or ducked, or a recording leaves the session in the wrong category.

**Android has no equivalent problem.** Each player sets its own `AudioAttributes`, and audio focus is requested per use, so this is iOS-only.

**Smallest upstream version, modelled on #781:** a native-only `AudioSession.request(.ambient | .playback | .record, options)` in core. Requests stack: the strongest active request wins, and the previous category comes back when it ends, the way the microphone plugin already restores it. Core also sets `.ambient` at launch, so an app with no audio plugin follows the silent switch. Free plugins move to it one PR at a time. The PR should state that a plugin calling `setCategory` itself still wins, just as #781 says about `setNotificationCategories`.

### Using the coordinator is optional for plugins

Even once merged, plugins use the coordinator only if they choose to. Without swizzling, the most core can do is:

- **Warn at build time.** Plugin native source is in `vendor/`, paid plugins included, so the plugin compiler could flag direct `AVAudioSession` `setCategory` calls, much as `detectConflicts` flags clashes today. This only nudges authors.
- **Detect changes at runtime and limit the damage.** A plugin changing the category posts `AVAudioSession.routeChangeNotification` with reason `.categoryChange`, so core can see that it happened. Core can't know whether the plugin still needs that category. At most it can put `.ambient` back at safe points, such as when the app comes to the foreground with nothing playing.

**Firstlight doesn't need any of this for UI sounds:**

- **iOS:** register its own short files with `AudioServicesCreateSystemSoundID` and play them with `AudioServicesPlaySystemSound`. System Sound Services goes quiet with the silent switch and mixes with other audio. It is believed not to be affected by the app's session category, but that needs checking on a device with `.playback` active. The cost: no volume control, and clips of 30 seconds or less.
- **Android:** use `SoundPool` with `USAGE_ASSISTANCE_SONIFICATION`, or `playSoundEffect`. These follow ringer mode and Touch sounds whatever other plugins do.

So the upstream coordinator is a general improvement for the plugin ecosystem, not something Firstlight depends on.

## Store rules and permissions to keep in mind

- UI sounds need no permission on either platform.
- iOS background audio is only for audible content the user expects (guideline 2.5.4). Critical alerts need Apple's approval.
- Android foreground services of type `mediaPlayback` or `microphone` need the matching permission and, since Android 14, a Play Console declaration. Media notifications need `POST_NOTIFICATIONS` (API 33+).
- Microphone access needs `NSMicrophoneUsageDescription` and `RECORD_AUDIO`.
- Don't rely on Apple's undocumented system sound IDs. Bundle your own files.

**What follows the silent switch or ringer:** `AudioServicesPlaySystemSound`, `playInputClick`, `.ambient` and `.soloAmbient` sessions, Android `playSoundEffect` (and the Touch sounds setting), and Android sonification or notification usages. **What plays through it:** iOS `.playback` (sfx, media-player, the audio plugin) and Android `USAGE_MEDIA` or `USAGE_GAME`.

## Open checks

- Whether Compose's `clickable` plays the Android click sound (believed not).
- Whether System Sound Services ignores a `.playback` session set by another plugin.
- Whether the paid plugins set the audio session or support notification sounds; their source is private.
