---
title: Reach a private API over Tailscale
description: Join a tailnet by browser, QR code or auth key on iOS or Android, then send a private Laravel HTTP request.
type: how-to
audience: consumer
sources:
  - composer.json
  - nativephp.json
  - src/NativeComponent.php
  - vendor/nativephp/mobile/src/Attributes/On.php
  - vendor/nativephp/mobile/src/Concerns/RunsAndroid.php
---

# Reach a private API over Tailscale

Use [Tailnet](https://github.com/firstlightui/tailnet) to reach private servers
from your mobile app without exposing them to the public internet. It runs a
Tailscale node inside the app. You choose which Laravel HTTP requests use your
private Tailscale network (your *tailnet*).

This example checks the health of an internal API by its MagicDNS name.

**The Tailnet beta supports iOS and ARM64 Android.** A live join and a private
request on a phone still need verification.

## Install the beta

Tailnet requires PHP ^8.4 and NativePHP Mobile ^4.6.1. With Firstlight UI, use
NativePHP Mobile ^4.9. The example needs cURL with SOCKS5 support. Pin the
beta explicitly so Composer doesn’t select the older iOS-only package.

```bash
composer require firstlightui/tailnet:1.0.0-beta3
php artisan native:plugin:register firstlightui/tailnet
```

Rebuild the native app after registration. A PHP-only update cannot install the bridge.
The first build needs access to the [GitHub release assets](https://github.com/firstlightui/tailnet/releases/tag/v1.0.0-beta3).
Both platforms download a prebuilt library and verify its SHA-256 checksum.
You don’t need Go or any extra Android NDK configuration for Tailnet.

### Build for iOS

Tailnet requires iOS 18.1 or later. With Firstlight UI, target iOS 18.2 or
later. When upgrading, save your native customisations and run
`php artisan native:install ios` to regenerate the Xcode project. Then run
`php artisan native:run ios`. Check that Swift Package Manager resolves
Tailnet at `1.0.0-beta3` and downloads its TailscaleKit framework.

### Build for Android

Use an ARM64 (`arm64-v8a`) device. The library targets Android 8 (API 26), but
**Firstlight UI requires Android 10 (API 29) or later.** Showcase builds with
API 29 as its minimum. Check `php artisan config:show nativephp.android.min_sdk`
and keep any higher minimum your app, NativePHP or another plugin requires.

Run `php artisan native:run android`. The NativePHP build hook downloads
`libfirstlight_tailnet.so` and checks it before installation and reuse.
If the download fails or the checksum doesn’t match, the build stops.

Tailnet uses `INTERNET` and `ACCESS_NETWORK_STATE`. It runs inside the app
without a background service or a device-wide VPN.

## Sign in on this phone or scan a QR code

In your Connect action, call `Tailnet::start(hostName: 'mobile-client')` using
`FirstlightUI\Tailnet\Facades\Tailnet`. It returns immediately and reuses a saved
identity when possible. Read `Tailnet::status()` when the screen opens, when
the app returns from the browser and on each `TailnetStateChanged` event.

When the state is `needs_login`, offer two ways to open the same link:

1. **On this phone**, call `Tailnet::openLogin()` from a button. This asks the
   system browser to open the public sign-in page without the proxy. If it
   returns `false`, refresh status. Opening the browser doesn’t confirm sign-in.
2. **On another phone**, have a trusted person scan the QR and sign in to the
   intended tailnet. The app on the first phone joins. The [account that signs
   in](https://tailscale.com/docs/concepts/tailscale-identity) normally owns
   that node, so it can inherit that account’s access.

For a Blade WebView, install `composer require endroid/qr-code:^6.4` and use
SimpleXML to generate an SVG locally. In the view’s render code:

```php
use Endroid\QrCode\QrCode;
use Endroid\QrCode\Writer\SvgWriter;
use FirstlightUI\Tailnet\Facades\Tailnet;

$status = Tailnet::status();
$qr = null;
if (($status['state'] ?? null) === 'needs_login' && isset($status['authUrl'])) {
    $code = new QrCode(data: $status['authUrl'], size: 320, margin: 48);
    $qr = (new SvgWriter)->write($code)->getDataUri();
}
```

```blade
@if ($qr)
    <img src="{{ $qr }}" alt="Scan to sign this app in to Tailscale">
@endif
```

Replace the QR when `authUrl` changes. Hide both actions as soon as it disappears.
Keep links, event payloads and QR images out of logs, persistent storage and
external QR services. Only load trusted content in WebViews that receive events.

If the state is `needs_machine_auth`, sign-in is complete but an Owner, Admin
or IT admin must [approve the device in Machines](https://tailscale.com/docs/features/access-control/device-management/device-approval).
Wait for `running` before making a private request.

## Use an auth key instead

Have your backend issue a short-lived, single-use Tailscale auth key after
sign-in. Restrict the node’s access to the service it needs. Keep the key out
of the app bundle, logs and public screen properties.

```php
use FirstlightUI\Tailnet\Facades\Tailnet;

// In the Connect action, after receiving the key from your backend:
Tailnet::start($authKey, hostName: 'mobile-client');
```

`start()` returns before the node is ready. On a Firstlight screen, listen for
`FirstlightUI\Tailnet\Events\TailnetStateChanged` with `Native\Mobile\Attributes\On`
or check `Tailnet::status()['state']` when the screen opens. Wait for `running`
before enabling Refresh. On later launches, call `Tailnet::start()` without a
key to reuse the identity stored in the app.

## Refresh the server status

Replace the example URL with your server’s full MagicDNS name and HTTPS path.
The `socks5h` proxy resolves the name on the tailnet. **Stop if the proxy is
missing** so the client never falls back to a direct request.

```php
use FirstlightUI\Tailnet\Facades\Tailnet;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Http;

// In the Refresh action:
$proxy = Tailnet::proxyUrl();
if ($proxy === null) {
    $this->status = 'Not connected';
    return;
}

try {
    $response = Http::withOptions(['proxy' => $proxy])
        ->withoutRedirecting()
        ->timeout(5)
        ->get('https://api.example.ts.net/health');

    $this->status = $response->successful() ? 'Healthy' : 'Check failed';
} catch (ConnectionException) {
    $this->status = 'Server unreachable';
}
```

Declare `public string $status = 'Not connected';` on your screen. Show only
that message. The proxy URL and the full status array contain credentials.

## Reconnect or forget the device

iOS can reclaim the proxy while the app is suspended. Check the node state
on return. If it still says `running` but the proxy is unreachable, restart
the app. Calling `start()` again won’t replace a running node.

To cancel sign-in or forget the local identity, call `Tailnet::signOut()`.
This doesn’t revoke the device in the admin console. You can then sign in
again or supply a fresh key.

The **90-second connection timeout** pauses during login and device approval.
It is separate from the five-second HTTP timeout in Refresh. If the node reports `error`, check
network access and device approval before calling `Tailnet::start()` again.
Calling it while the node is still starting won’t reset the deadline.

## Distribute the app

Include the [TailscaleKit notice for iOS](https://github.com/firstlightui/tailnet/blob/main/LICENSE-TailscaleKit)
or the [Tailscale notice for Android](https://github.com/firstlightui/tailnet/blob/main/LICENSE-Tailscale)
along with applicable dependency notices. Account for WireGuard encryption in
your store export compliance answers.
