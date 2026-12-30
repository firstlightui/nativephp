---
title: Recognise speech on the device
description: Transcribe speech locally on iOS and Android, show partial results and keep the final transcript.
type: how-to
audience: consumer
sources:
  - src/NativeComponent.php
  - vendor/nativephp/mobile/src/Attributes/On.php
---

# Recognise speech on the device

Use [Local Speech](https://github.com/firstlightui/local-speech) to turn speech into text without uploading audio. This example shows a live preview while someone speaks and puts the final transcript in an editable text field.

## Install and rebuild

Use PHP ^8.3 and NativePHP Mobile ^4.10. Install the [Local Speech beta](https://packagist.org/packages/firstlightui/local-speech) from your Laravel app root.

```bash
composer require firstlightui/local-speech:1.0.0-beta2
php artisan native:plugin:register firstlightui/local-speech
php artisan native:plugin:validate vendor/firstlightui/local-speech
```

Check that `App\Providers\NativeServiceProvider::plugins()` includes `FirstlightUI\Speech\SpeechServiceProvider::class`. Rebuild with `php artisan native:run ios` or `php artisan native:run android`. Hot reload cannot add the native bridge or microphone permission.

## Let one button start and finish listening

Add this button to your SuperNative view. Show `$preview` separately from the editable `$transcript` and display `$speechError` when set.

```blade
<native:button @press="toggleMic">{{ $speechId === null ? 'Start listening' : 'Finish speaking' }}</native:button>
```

Import these classes and add the properties and handlers to your component. `start()` returns a session ID while permission and recognition are still pending. Keep it until a final result or failure arrives.

```php
use FirstlightUI\Speech\Events\FinalTranscript;
use FirstlightUI\Speech\Events\PartialTranscript;
use FirstlightUI\Speech\Events\SpeechFailed;
use FirstlightUI\Speech\Facades\Speech;
use Native\Mobile\Attributes\On;

// Inside the component:
public ?string $speechId = null;
public string $preview = '';
public string $transcript = '';
public ?string $speechError = null;

public function toggleMic(): void
{
    try {
        if ($this->speechId !== null) {
            Speech::stop($this->speechId);
            return;
        }

        $this->speechError = null;
        $this->preview = '';
        $this->speechId = Speech::start();
    } catch (\RuntimeException $e) {
        $this->speechId = null;
        $this->preview = '';
        $this->speechError = $e->getMessage();
    }
}

#[On(PartialTranscript::class)]
public function previewSpeech(string $id, string $text): void
{
    if ($id === $this->speechId) {
        $this->preview = $text;
    }
}

#[On(FinalTranscript::class)]
public function finishSpeech(string $id, string $text): void
{
    if ($id !== $this->speechId) {
        return;
    }

    $this->speechId = null;
    $this->preview = '';
    $this->transcript = trim($text);
}

#[On(SpeechFailed::class)]
public function speechFailed(string $id, string $code, string $message): void
{
    if ($id === $this->speechId) {
        $this->speechId = null;
        $this->preview = '';
        $this->speechError = $message;
    }
}
```

Tap **Start listening** and speak a sentence. Tap **Finish speaking** if the phone is still listening. A preview can change, arrive late or never appear. Only a matching `FinalTranscript` should replace the editable text. If recognition times out, keep the previous text and let the user retry.

`stop()` requests a final result. To discard a recording when leaving the screen, save the ID, clear `$speechId` and the preview, then call `Speech::stop()` with the saved ID. Late events will no longer match.

## Choose a language and handle missing support

`Speech::start()` follows the phone’s language preferences. Use `Speech::start(locale: 'en-AU')` only when you require Australian English. The plugin never switches to a cloud recogniser.

- On iOS 26 and later, SpeechAnalyzer needs microphone access and an installed transcription model. Earlier supported versions use SFSpeechRecognizer with local recognition and an additional speech permission. Build with Xcode 26 or later for iOS 18.2 or later.
- Android requires Android 12 (API 31) or later, microphone permission and an on-device speech provider. Android 13 and later can report installed languages. If the provider cannot report a match in time, the default request uses the provider’s language.

For `permission_denied`, explain how to enable access in Settings. For `unsupported_device`, `unsupported_locale` or `unavailable`, offer typing and suggest checking installed language packs. For silence or an interruption, let the user retry. Keyboard dictation is a separate user choice and may send audio off the device.
