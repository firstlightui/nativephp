---
title: Reach a private API over Tailscale
description: Join a tailnet on iOS or Android and send a Laravel HTTP request through the app’s local proxy.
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

Tailnet requires PHP ^8.4 and NativePHP Mobile ^4.6. With Firstlight UI, use
NativePHP Mobile ^4.9. The example needs cURL with SOCKS5 support. Pin the
beta explicitly so Composer doesn’t select the older iOS-only package.

```bash
composer require firstlightui/tailnet:1.0.0-beta2
php artisan native:plugin:register firstlightui/tailnet
```

Rebuild the native app after registration. A PHP-only update cannot install the bridge.
The first build needs access to the [GitHub release assets](https://github.com/firstlightui/tailnet/releases/tag/v1.0.0-beta2).
Both platforms download a prebuilt library and verify its SHA-256 checksum.
You don’t need Go or any extra Android NDK configuration for Tailnet.

### Build for iOS

Tailnet requires iOS 18.1 or later. With Firstlight UI, target iOS 18.2 or
later. Run `php artisan native:run ios`. Swift Package Manager downloads
TailscaleKit. If you’re upgrading from beta1, check that Xcode resolves Tailnet
at `1.0.0-beta2` or later. If it still references `0.1.0`, save your native
customisations before regenerating the project.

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

## Join once per installation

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
on return. If the request fails, call `Tailnet::start()` again and retry
when the node is ready. Don’t rely on background access.

To forget the local identity, call `Tailnet::signOut()`. The next connection
needs a fresh key.

The Android node has **90 seconds to connect**. This deadline is separate from
the five-second HTTP timeout in Refresh. If the node reports `error`, check
network access and device approval before calling `Tailnet::start()` again.
Calling it while the node is still starting won’t reset the deadline.

## Distribute the app

Include the [TailscaleKit notice for iOS](https://github.com/firstlightui/tailnet/blob/main/LICENSE-TailscaleKit)
or the [Tailscale notice for Android](https://github.com/firstlightui/tailnet/blob/main/LICENSE-Tailscale)
along with applicable dependency notices. Account for WireGuard encryption in
your store export compliance answers.
