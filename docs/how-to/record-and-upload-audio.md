---
title: Record and upload audio
description: Record playable AAC chunks with Chunked Recorder, show upload progress across screens and recover after interruptions.
type: how-to
audience: consumer
sources:
  - src/NativeComponent.php
  - vendor/nativephp/mobile/src/Attributes/On.php
---

# Record and upload audio

Use [Chunked Recorder](https://github.com/firstlightui/chunked-recorder/tree/v1.0.0)
to send audio while someone records a voice note. Your app supplies the controls,
consent flow and server. Native code keeps recording when the user changes screens.

## Install the plugin

Use PHP 8.3 or later, NativePHP Mobile ^4.10.2 and iOS 18.2 or Android API 29
or later. Mobile 4.10.2 defaults to API 33. For Android 10 through 12L, set
`NATIVEPHP_ANDROID_MIN_SDK=29` before rebuilding if all your plugins support it.

```bash
composer require firstlightui/chunked-recorder
php artisan native:plugin:register firstlightui/chunked-recorder
php artisan native:plugin:validate vendor/firstlightui/chunked-recorder
```

Rebuild the native app. An over-the-air update cannot install microphone permissions,
the Android foreground service or the iOS background handlers. Check the
[host configuration](https://github.com/firstlightui/chunked-recorder#install-in-a-native-build)
if your app already handles iOS background transfers.

## Give each recording its own destination

Have your server issue an opaque ID and a short-lived grant that can only upload
to this recording. Save the ID and URL template before starting. Keep grants out
of logs, URLs and public component properties. Never use a login token. **Use a
direct HTTPS endpoint with no redirects** because iOS follows them automatically.

```php
use FirstlightUI\ChunkedRecorder\Facades\ChunkedRecorder as Recorder;
use FirstlightUI\ChunkedRecorder\RecorderException;

// In the Start action, with the app visible and the user's consent:
$url = "{$prefix}/{$id}/segments/{$segmentId}/chunks/".'{n}';
try {
    $snapshot = Recorder::start($segmentId, $url, [
        'Authorization' => 'Bearer '.$grant,
    ], timesliceMs: 5000);
} catch (RecorderException $error) {
    if ($error->reason !== 'PERMISSION_PENDING') {
        throw $error;
    }
    // Let the user tap Start again after the system prompt.
    return;
}
```

Each PUT carries one playable mono AAC file (`audio/aac`, ADTS) at about 64 kbps.
The first replaces `{n}` with `0`. Store each index once. Return `201` for a
new chunk and `204` for an identical retry, with no body or `Location` header.
Reserve `409` for a sealed or discarded recording: it deletes the rejected chunk.
See the [response rules](https://github.com/firstlightui/chunked-recorder#upload-refresh-and-delete)
before handling expired grants or upload failures.

## Keep controls available across screens

Put a recording indicator in your app shell. On each screen activation, read
`Recorder::status($segmentId)`. Use `level` for the meter, `elapsedMs` for
the timer and `uploaded` out of `total` for progress. Refresh on
`#[On(RecordingUpdated::class)]` using `Native\Mobile\Attributes\On`
and `FirstlightUI\ChunkedRecorder\Events\RecordingUpdated`.
Events can be missed while the app sleeps, so read status again on return.

Connect Pause to `Recorder::pause($segmentId)`. When `state` is `paused`,
show `reason`, including calls (`interruption`), microphone loss (`mic_lost`)
or a change of input (`route_changed`). Only call `Recorder::resume($segmentId)`
when the user taps Resume. Never restart capture from a lifecycle event.

## Stop capture and finish the upload

```php
$stopped = Recorder::stop($segmentId);
$counts = $stopped->finalCounts(); // For example, ['note_7' => 3].
```

Send the expected count to your server even if uploads are pending. Keep accepting
PUTs until all expected chunks arrive, then join the bytes in numeric order.
Call `Recorder::cancel($segmentId)` only after server confirmation or deliberate
discard. Calling it early removes unsent audio.

Screen lock can leave capture running. Android shows an ongoing notification
and encrypts queued audio with a Keystore-backed key. iOS uses file protection
that keeps audio readable to the app while locked after first unlock. The system
can retain upload copies. Neither platform guarantees when background retries run.

On logout, block new actions, revoke grants and run `Recorder::wipe()` even if
offline. Retry a failed wipe before allowing another account. Wiping cannot
recall in-flight requests or remove server copies. Test these cases with the
[Pest fake](https://github.com/firstlightui/chunked-recorder#pest) and the
[device checklist](https://github.com/firstlightui/chunked-recorder/blob/v1.0.0/VERIFICATION.md).
