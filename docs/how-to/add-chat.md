---
title: Add chat to your app
description: Coming soon. Recipe for native one-to-one and group chat with an offline outbox, receipts, typing, photos and files, on your own Laravel backend.
type: how-to
audience: consumer
sources:
  - src/Elements/Chat.php
  - src/Elements/ChatComposer.php
  - src/NativeComponent.php
---

# Add Chat to Your App

**Coming soon.** The chat packages are in beta and not yet on Packagist. This
page describes how they fit together so you can plan for them.

This recipe gives an app a conversation list and a conversation screen. People
message each other one to one or in groups, with photos and files, delivery
and read receipts, typing and unread badges. Messages sent offline wait in an
outbox and go out in order when the phone is back online.

It runs in the [showcase app](https://github.com/firstlightui/showcase), under
Plugins > Chat, where
[`ChatRecipeTest`](https://github.com/firstlightui/showcase/blob/main/tests/Feature/Recipes/ChatRecipeTest.php)
exercises it.

## The pieces

Chat is three free, MIT-licensed packages on top of Firstlight's
[Chat](../components/chat.md) and [Chat Composer](../components/chat-composer.md)
controls:

| Package | Runs on | Does |
| --- | --- | --- |
| [`firstlightui/chat`](https://github.com/firstlightui/chat) | The phone | Keeps an offline cache of conversations, sends through the outbox, syncs, and fills the controls. |
| [`firstlightui/chat-server`](https://github.com/firstlightui/chat-server) | Your Laravel backend | Stores conversations, messages, cursors and private attachments, broadcasts changes and hands new messages to your push notifier. |
| [`firstlightui/chat-protocol`](https://github.com/firstlightui/chat-protocol) | Both | The wire format the two share. |

The controls work on their own too: any PHP that produces messages can publish
them.

## 1. Add the server to your backend

```bash
composer require firstlightui/chat-server
php artisan migrate
```

Routes live under `/api/chat` behind `auth:sanctum`. Your app decides who can
talk to whom, so it creates conversations:

```php
use FirstlightUI\ChatServer\Facades\Chat;

$direct = Chat::direct($jo, $sam);
$group = Chat::group('Dinner', [$jo, $sam]);
```

Push stays with your provider. After each message the server calls a
`ChatNotifier` with every other member and their unread total; the default
sends a Laravel notification through the channels you configure.

## 2. Add the plugin to the app

```bash
composer require "firstlightui/chat:^1.0@beta"
php artisan native:plugin:register firstlightui/chat
```

Set `CHAT_SERVER_URL` to your backend, then tell the plugin who is signed in:

```php
use FirstlightUI\Chat\Facades\Chat;
use Native\Mobile\Facades\SecureStorage;

Chat::authenticateUsing(fn () => SecureStorage::get('api_token'));
Chat::identifyUsing(fn () => SecureStorage::get('user_id'));
```

Call `Chat::forget()` on sign-out to clear the cache on the phone.

For real-time messages, receipts and typing, also configure
[Vibe](https://github.com/NativePHP/mobile-vibe). Without it, an open
conversation syncs every 5 seconds, the list every 10, and nobody sees typing.

## 3. Build the conversation screen

The `ShowsChat` concern loads one conversation and handles every event the
controls send:

```php
use FirstlightUI\Chat\Concerns\ShowsChat;
use FirstlightUI\NativeComponent;

class Conversation extends NativeComponent
{
    use ShowsChat;

    public function mount(string $conversation): void
    {
        $this->openChat($conversation);
    }

    public function render()
    {
        return view('native.conversation');
    }
}
```

```blade
<native:column class="w-full flex-1">
    <firstlight:chat
        class="w-full flex-1"
        :messages="$chatMessages"
        me="{{ $chatMe }}"
        :typing="$chatTyping"
        :has-older="$chatHasOlder"
        @read="chatRead"
        @retry="chatRetry"
        @loadOlder="chatLoadOlder"
        @openAttachment="chatOpenAttachment"
        label="Chat with {{ $chatTitle }}"
    />

    <native:bottom-bar>
        <firstlight:chat-composer
            native:model.debounce.300ms="chatDraft"
            :attachments="$chatPending"
            attach="photos,camera,files"
            placeholder="Message"
            @send="chatSend"
            @attach="chatAttach"
            @removeAttachment="chatRemoveAttachment"
            @typing="chatTyped"
            label="Message to {{ $chatTitle }}"
        />
    </native:bottom-bar>
</native:column>
```

The `ListsConversations` concern does the same for the conversation list:
call `listConversations()` in `mount()`, render `$chatConversations` with
List Item, and use `$chatTotalUnread` for a tab badge.

## What to expect

- Screens read only the cache on the phone, so they open at once, even
  offline. Network calls run in the background.
- A message the server refuses is marked failed, and Try again sends it again.
- Long conversations open at the newest page and load older history as the
  reader scrolls.
- Replying from a notification on iOS is planned and not in the beta.
