<?php

namespace FirstlightUI\Elements;

use DateTimeImmutable;
use DateTimeZone;
use FirstlightUI\Media\MediaValue;
use FirstlightUI\Support\CallbackExpression;
use FirstlightUI\Support\Chrome;
use Illuminate\Support\Facades\Storage;
use InvalidArgumentException;
use Native\Mobile\Edge\CallbackRegistry;
use Native\Mobile\Edge\Element;
use Native\Mobile\Icon\IconResolver;
use Throwable;

/**
 * A chat transcript. PHP publishes messages as data, oldest first; native code keys them by
 * ID, groups them, opens at the newest one, and keeps the reader's place when older messages
 * arrive. Reads, retries, message actions and file opens come back as message IDs.
 */
class Chat extends Element
{
    use Concerns\AcceptsConfirmationHaptic;

    public const MAX_MESSAGES = 500;

    public const MAX_ATTACHMENTS = 10;

    public const MAX_ACTIONS = 4;

    private const STATUSES = ['sending', 'sent', 'delivered', 'read', 'failed'];

    protected string $type = 'firstlight.chat';

    /** @var list<array<string, mixed>> */
    protected array $messages = [];

    protected ?string $me = null;

    /** @var list<string> */
    protected array $typing = [];

    protected bool $hasOlder = false;

    /** Draws a sent, delivered or read tick beside every outgoing message that has that status. */
    protected bool $ticks = false;

    /** @var array<string, array{label: string, destructive: bool, icon: string}> */
    protected array $actions = [];

    protected ?int $count = null;

    protected ?int $windowFrom = null;

    protected ?int $windowTo = null;

    protected ?string $scrollTo = null;

    /** Null shows times in the phone's timezone. */
    protected ?string $timezone = null;

    protected string $label = '';

    /** @var array<string, ?string> */
    protected array $callbacks = [
        'load_older' => null,
        'read' => null,
        'retry' => null,
        'action' => null,
        'open_attachment' => null,
        'window_change' => null,
    ];

    public static function make(): static
    {
        return new static;
    }

    public function applyAttributes(array $attrs): void
    {
        $attrs = $this->applyConfirmationHaptic($attrs);

        foreach (['value', '_change', '_press', '_submit'] as $attribute) {
            if (array_key_exists($attribute, $attrs)) {
                throw new InvalidArgumentException("Firstlight Chat `{$attribute}` is not supported; Chat only displays messages and reports intent.");
            }
        }

        if (array_key_exists('messages', $attrs)) {
            $this->messages($attrs['messages']);
        }
        if (($attrs['me'] ?? null) !== null) {
            $this->me($attrs['me']);
        }
        if (array_key_exists('typing', $attrs)) {
            $this->typing($attrs['typing'] ?? []);
        }
        $hasOlder = $attrs['has-older'] ?? $attrs['hasOlder'] ?? null;
        if ($hasOlder !== null) {
            $this->hasOlder($this->strictBool('has-older', $hasOlder));
        }
        if (($attrs['ticks'] ?? null) !== null) {
            $this->ticks($this->strictBool('ticks', $attrs['ticks']));
        }
        if (array_key_exists('actions', $attrs)) {
            $this->actions($attrs['actions'] ?? []);
        }
        foreach (['count' => 'count', 'window-from' => 'windowFrom', 'window-to' => 'windowTo'] as $kebab => $camel) {
            $value = $attrs[$kebab] ?? $attrs[$camel] ?? null;
            if ($value !== null) {
                $this->{$camel} = $this->strictInt($kebab, $value);
            }
        }
        $scrollTo = $attrs['scroll-to'] ?? $attrs['scrollTo'] ?? null;
        if ($scrollTo !== null && $scrollTo !== '') {
            $this->scrollTo($this->strictString('scroll-to', $scrollTo));
        }
        if (array_key_exists('label', $attrs)) {
            $this->label = (string) $attrs['label'];
        }
        if (array_key_exists('timezone', $attrs)) {
            $this->timezone($attrs['timezone']);
        }

        foreach ([
            'load_older' => ['_loadOlder', '_load_older'],
            'read' => ['_read'],
            'retry' => ['_retry'],
            'action' => ['_action'],
            'open_attachment' => ['_openAttachment', '_open_attachment'],
            'window_change' => ['_windowChange', '_window_change'],
        ] as $event => $keys) {
            foreach ($keys as $key) {
                if (array_key_exists($key, $attrs)) {
                    $this->callbacks[$event] = $this->strictString($key, $attrs[$key]);
                }
            }
        }

        $this->applyA11yAttributes($attrs);
    }

    public function messages(mixed $messages): static
    {
        if (! is_array($messages) || ! array_is_list($messages)) {
            throw new InvalidArgumentException('Chat messages must be a list of message arrays, oldest first.');
        }
        if (count($messages) > self::MAX_MESSAGES) {
            throw new InvalidArgumentException('Chat publishes at most 500 messages at a time. Use windowed mode (`count`, `window-from`, `window-to`) for longer chats.');
        }

        $seen = [];
        $previous = null;
        $this->messages = [];

        foreach ($messages as $index => $message) {
            if (! is_array($message)) {
                throw new InvalidArgumentException("Chat message [{$index}] must be an array.");
            }

            $id = $message['id'] ?? null;
            if (! is_string($id) || $id === '') {
                throw new InvalidArgumentException("Chat message [{$index}] needs a non-empty string `id`.");
            }
            if (isset($seen[$id])) {
                throw new InvalidArgumentException("Chat has a duplicate message id [{$id}].");
            }
            $seen[$id] = true;

            $author = $message['author'] ?? null;
            if (! is_string($author) || $author === '') {
                throw new InvalidArgumentException("Chat message [{$id}] needs a non-empty string `author`.");
            }

            $sentAt = $this->parseInstant($id, $message['sent-at'] ?? $message['sentAt'] ?? null);
            if ($previous !== null && $sentAt < $previous) {
                throw new InvalidArgumentException("Chat message [{$id}] is out of order: messages must be published oldest first by `sent-at`.");
            }
            $previous = $sentAt;

            $body = $message['body'] ?? '';
            if (! is_string($body)) {
                throw new InvalidArgumentException("Chat message [{$id}] `body` must be text.");
            }

            $attachments = $this->attachments($id, $message['attachments'] ?? []);
            if (trim($body) === '' && $attachments === []) {
                throw new InvalidArgumentException("Chat message [{$id}] needs a body, attachments, or both.");
            }

            $this->messages[] = [
                'id' => $id,
                'author' => $author,
                'author_name' => (string) ($message['author-name'] ?? $message['authorName'] ?? ''),
                'body' => $body,
                'sent_at' => (int) $sentAt->format('Uv'),
                'status' => $message['status'] ?? null,
                'read_by' => $message['read-by'] ?? $message['readBy'] ?? null,
                'actions' => $message['actions'] ?? [],
                'attachments' => $attachments,
            ];
        }

        return $this;
    }

    public function me(mixed $me): static
    {
        $this->me = $this->strictString('me', $me);

        return $this;
    }

    public function typing(mixed $names): static
    {
        if (! is_array($names) || ! array_is_list($names)) {
            throw new InvalidArgumentException('Chat `typing` must be a list of display names.');
        }
        foreach ($names as $name) {
            if (! is_string($name) || trim($name) === '') {
                throw new InvalidArgumentException('Chat `typing` names must be non-empty strings.');
            }
        }
        $this->typing = $names;

        return $this;
    }

    public function hasOlder(bool $hasOlder = true): static
    {
        $this->hasOlder = $hasOlder;

        return $this;
    }

    public function ticks(bool $ticks = true): static
    {
        $this->ticks = $ticks;

        return $this;
    }

    public function actions(mixed $actions): static
    {
        if (! is_array($actions) || ($actions !== [] && array_is_list($actions))) {
            throw new InvalidArgumentException('Chat `actions` must be a map of action key to label.');
        }
        if (count($actions) > self::MAX_ACTIONS) {
            throw new InvalidArgumentException('Chat takes at most 4 message actions.');
        }

        $this->actions = [];
        foreach ($actions as $key => $action) {
            $key = (string) $key;
            $action = is_string($action) ? ['label' => $action] : $action;
            if (! is_array($action) || ! is_string($action['label'] ?? null) || trim($action['label']) === '') {
                throw new InvalidArgumentException("Chat action [{$key}] needs a visible label.");
            }

            $icon = '';
            if (($action['icon'] ?? null) !== null) {
                $icon = (string) IconResolver::resolve(
                    (string) $action['icon'],
                    $action['icon-ios'] ?? $action['iconIos'] ?? null,
                    $action['icon-android'] ?? $action['iconAndroid'] ?? null,
                )['icon'];
            }

            $this->actions[$key] = [
                'label' => $action['label'],
                'destructive' => $this->strictBool("actions.{$key}.destructive", $action['destructive'] ?? false),
                'icon' => $icon,
            ];
        }

        return $this;
    }

    public function window(int $count, int $from, int $to): static
    {
        $this->count = $count;
        $this->windowFrom = $from;
        $this->windowTo = $to;

        return $this;
    }

    public function scrollTo(string $id): static
    {
        $this->scrollTo = $id;

        return $this;
    }

    /** Day separators and times use this IANA timezone instead of the phone's. */
    public function timezone(mixed $value): static
    {
        if (! is_string($value) || $value === '' || ! in_array($value, DateTimeZone::listIdentifiers(DateTimeZone::ALL_WITH_BC), true)) {
            throw new InvalidArgumentException('Chat `timezone` must be a valid IANA timezone identifier.');
        }

        $this->timezone = $value;

        return $this;
    }

    public function onLoadOlder(string $method): static
    {
        $this->callbacks['load_older'] = $method;

        return $this;
    }

    public function onRead(string $method): static
    {
        $this->callbacks['read'] = $method;

        return $this;
    }

    public function onRetry(string $method): static
    {
        $this->callbacks['retry'] = $method;

        return $this;
    }

    public function onAction(string $method): static
    {
        $this->callbacks['action'] = $method;

        return $this;
    }

    public function onOpenAttachment(string $method): static
    {
        $this->callbacks['open_attachment'] = $method;

        return $this;
    }

    public function onWindowChange(string $method): static
    {
        $this->callbacks['window_change'] = $method;

        return $this;
    }

    protected function resolveProps(CallbackRegistry $registry): array
    {
        if ($this->me === null || $this->me === '') {
            throw new InvalidArgumentException('Chat requires `me`, the author value of the current user.');
        }
        if (trim($this->label) === '') {
            throw new InvalidArgumentException('Chat requires a `label`, such as "Chat with Sam".');
        }

        $this->assertWindow();
        $this->assertMessageRoles();

        $ids = array_column($this->messages, 'id');
        if ($this->scrollTo !== null && ! in_array($this->scrollTo, $ids, true)) {
            throw new InvalidArgumentException("Chat `scroll-to` [{$this->scrollTo}] isn't a published message id.");
        }

        $props = [
            'label' => $this->label,
            'me' => $this->me,
            'messages_json' => json_encode($this->wireMessages($registry), JSON_THROW_ON_ERROR | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE),
            'actions_json' => json_encode($this->wireActions($registry), JSON_THROW_ON_ERROR | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE),
            'typing' => $this->typing,
            'has_older' => $this->hasOlder,
            'scroll_to' => $this->scrollTo ?? '',
            'windowed' => $this->count !== null,
            'count' => $this->count ?? count($this->messages),
            'window_from' => $this->windowFrom ?? 0,
            'window_to' => $this->count !== null
                ? min((int) $this->windowTo, $this->count - 1)
                : count($this->messages) - 1,
            'locale' => Chrome::applicationLocale() ?? '',
            'timezone' => $this->timezone ?? '',
            'copy_label' => Chrome::string('chat_copy'),
            'retry_label' => Chrome::string('chat_retry'),
            'not_sent_label' => Chrome::string('chat_not_sent'),
            'typing_text' => $this->typingText(),
            'you_label' => Chrome::string('chat_you'),
            'new_messages_label' => Chrome::string('chat_new_messages'),
            'file_label' => Chrome::string('chat_file'),
            'open_attachment_label' => Chrome::string('chat_open_attachment'),
            'close_label' => Chrome::string('close'),
        ];

        foreach (['load_older', 'read', 'retry'] as $event) {
            if ($this->callbacks[$event] !== null) {
                $props["on_{$event}"] = $registry->register($this->callbacks[$event]);
            }
        }
        if ($this->callbacks['window_change'] !== null) {
            // Core decodes the event's "from,to" text into two integers for this kind.
            $props['on_window_change'] = $registry->register($this->callbacks['window_change'], 'virtual_window');
        }

        return $props;
    }

    public function getStyle(): array
    {
        return [];
    }

    /**
     * @return list<array<string, mixed>>
     */
    private function wireMessages(CallbackRegistry $registry): array
    {
        $open = $this->callbacks['open_attachment'];
        $newestOutgoing = $this->newestOutgoingId();

        return array_map(function (array $message) use ($registry, $open, $newestOutgoing) {
            $message['status_line'] = $message['id'] === $newestOutgoing ? $this->statusLine($message) : '';
            // Sending and failed keep their own presentation, so only settled statuses get a tick.
            $message['tick'] = $this->ticks && in_array($message['status'], ['sent', 'delivered', 'read'], true) ? $message['status'] : '';
            $message['tick_label'] = $message['tick'] !== '' ? Chrome::string('chat_'.$message['tick']) : '';
            $photos = count(array_filter($message['attachments'], fn (array $attachment) => $attachment['kind'] === 'image'));
            $message['photos_text'] = $photos > 0 ? Chrome::choice('chat_photos', $photos) : '';
            $message['status'] ??= '';
            $message['read_by'] ??= [];
            $message['attachments'] = array_map(function (array $attachment) use ($registry, $open, $message) {
                $attachment['on_open'] = $attachment['kind'] === 'file' && $attachment['path'] === '' && $open !== null
                    ? $registry->register(CallbackExpression::appendValue($open, $message['id']))
                    : 0;

                return $attachment;
            }, $message['attachments']);

            return $message;
        }, $this->messages);
    }

    /**
     * The newest outgoing message, which alone shows its status, when the published messages
     * reach the newest one. A window that ends earlier shows no status.
     */
    private function newestOutgoingId(): ?string
    {
        if ($this->count !== null && min((int) $this->windowTo, $this->count - 1) !== $this->count - 1) {
            return null;
        }
        foreach (array_reverse($this->messages) as $message) {
            if ($message['author'] === $this->me) {
                return $message['id'];
            }
        }

        return null;
    }

    /** @param array<string, mixed> $message */
    private function statusLine(array $message): string
    {
        $readBy = $message['read_by'] ?? [];

        return match (true) {
            $message['status'] === null, $message['status'] === 'failed' => '',
            $message['status'] === 'read' && count($readBy) === 1 => Chrome::string('chat_read_by_one', ['name' => $readBy[0]]),
            $message['status'] === 'read' && count($readBy) === 2 => Chrome::string('chat_read_by_two', ['first' => $readBy[0], 'second' => $readBy[1]]),
            $message['status'] === 'read' && count($readBy) > 2 => Chrome::choice('chat_read_by_many', count($readBy) - 1, ['name' => $readBy[0]]),
            default => Chrome::string('chat_'.$message['status']),
        };
    }

    private function typingText(): string
    {
        return match (count($this->typing)) {
            0 => '',
            1 => Chrome::string('chat_typing_one', ['name' => $this->typing[0]]),
            2 => Chrome::string('chat_typing_two', ['first' => $this->typing[0], 'second' => $this->typing[1]]),
            default => Chrome::string('chat_typing_many'),
        };
    }

    /**
     * @return list<array{key: string, label: string, destructive: bool, icon: string, on_select: int}>
     */
    private function wireActions(CallbackRegistry $registry): array
    {
        $wire = [];
        foreach ($this->actions as $key => $action) {
            $wire[] = [
                'key' => $key,
                ...$action,
                'on_select' => $this->callbacks['action'] !== null
                    ? $registry->register(CallbackExpression::appendValue($this->callbacks['action'], $key))
                    : 0,
            ];
        }

        return $wire;
    }

    /**
     * @return list<array<string, mixed>>
     */
    private function attachments(string $messageId, mixed $attachments): array
    {
        if ($attachments === null) {
            return [];
        }
        if (! is_array($attachments) || ! array_is_list($attachments)) {
            throw new InvalidArgumentException("Chat message [{$messageId}] `attachments` must be a list.");
        }
        if (count($attachments) > self::MAX_ATTACHMENTS) {
            throw new InvalidArgumentException("Chat message [{$messageId}] has more than 10 attachments.");
        }

        $seen = [];
        $wire = [];
        foreach ($attachments as $index => $attachment) {
            $where = "Chat message [{$messageId}] attachment [{$index}]";
            if (! is_array($attachment)) {
                throw new InvalidArgumentException("{$where} must be an array.");
            }

            $id = $attachment['id'] ?? null;
            if (! is_string($id) || $id === '') {
                throw new InvalidArgumentException("{$where} needs a non-empty string `id`.");
            }
            if (isset($seen[$id])) {
                throw new InvalidArgumentException("Chat message [{$messageId}] has a duplicate attachment id [{$id}].");
            }
            $seen[$id] = true;

            $kind = $attachment['kind'] ?? null;
            if (! in_array($kind, ['image', 'file'], true)) {
                throw new InvalidArgumentException("{$where} `kind` must be `image` or `file`.");
            }

            [$path, $url, $mime, $size, $width, $height] = $this->attachmentSource($where, $kind, $attachment['source'] ?? null);

            $progress = $attachment['progress'] ?? null;
            if ($progress !== null && ((! is_int($progress) && ! is_float($progress)) || $progress < 0 || $progress > 1)) {
                throw new InvalidArgumentException("{$where} `progress` must be a number from 0 to 1.");
            }

            $wire[] = [
                'id' => $id,
                'kind' => $kind,
                'path' => $path,
                'url' => $url,
                'name' => (string) ($attachment['name'] ?? ($path !== '' ? basename($path) : '')),
                'mime' => (string) ($attachment['mime'] ?? $mime),
                'size' => (int) ($attachment['size'] ?? $size),
                'width' => (int) ($attachment['width'] ?? $width),
                'height' => (int) ($attachment['height'] ?? $height),
                'progress' => $progress === null ? -1 : (float) $progress,
                'a11y_label' => (string) ($attachment['a11y-label'] ?? $attachment['a11yLabel'] ?? ''),
            ];
        }

        return $wire;
    }

    /**
     * @return array{0: string, 1: string, 2: string, 3: int, 4: int, 5: int}
     */
    private function attachmentSource(string $where, string $kind, mixed $source): array
    {
        if ($source instanceof MediaValue) {
            try {
                $path = Storage::disk($source->disk)->path($source->path);
            } catch (Throwable) {
                $path = '';
            }

            return [$path, '', $source->mime, $source->size, $source->width ?? 0, $source->height ?? 0];
        }

        if (is_string($source) && str_starts_with($source, 'https://')) {
            if ($kind !== 'image') {
                throw new InvalidArgumentException("{$where} is a file with a remote URL. Download it and publish a local path, or leave `source` empty and handle `@openAttachment`.");
            }

            return ['', $source, '', 0, 0, 0];
        }

        if (is_string($source) && str_starts_with($source, '/')) {
            return [$source, '', '', 0, 0, 0];
        }

        if ($source === null && $kind === 'file') {
            return ['', '', '', 0, 0, 0];
        }

        throw new InvalidArgumentException("{$where} `source` must be a MediaValue, an absolute local path, or (for images) an https URL.");
    }

    private function assertWindow(): void
    {
        $given = array_filter([$this->count, $this->windowFrom, $this->windowTo], fn ($value) => $value !== null);
        if ($given === []) {
            if ($this->callbacks['window_change'] !== null) {
                throw new InvalidArgumentException('Chat `@windowChange` needs windowed mode: `count`, `window-from` and `window-to`.');
            }

            return;
        }
        if (count($given) !== 3) {
            throw new InvalidArgumentException('Chat windowed mode needs `count`, `window-from` and `window-to` together.');
        }

        $count = (int) $this->count;
        $from = (int) $this->windowFrom;
        $to = min((int) $this->windowTo, $count - 1);

        if ($count < 0 || $from < 0 || ($count > 0 && $from > $to) || ($count === 0 && $from !== 0)) {
            throw new InvalidArgumentException("Chat window [{$this->windowFrom}, {$this->windowTo}] doesn't fit a chat of {$count} messages.");
        }

        $size = $count === 0 ? 0 : $to - $from + 1;
        if (count($this->messages) !== $size) {
            throw new InvalidArgumentException('Chat window holds '.$size.' messages but '.count($this->messages).' were published. Publish exactly the messages from `window-from` to `window-to`.');
        }
    }

    private function assertMessageRoles(): void
    {
        foreach ($this->messages as $message) {
            $id = $message['id'];
            $outgoing = $message['author'] === $this->me;

            if ($message['status'] !== null) {
                if (! $outgoing) {
                    throw new InvalidArgumentException("Chat message [{$id}] is incoming, so it can't have a `status`.");
                }
                if (! in_array($message['status'], self::STATUSES, true)) {
                    throw new InvalidArgumentException("Chat message [{$id}] `status` must be one of: ".implode(', ', self::STATUSES).'.');
                }
            }

            if ($message['read_by'] !== null) {
                if (! $outgoing) {
                    throw new InvalidArgumentException("Chat message [{$id}] is incoming, so it can't have `read-by`.");
                }
                if (! is_array($message['read_by']) || ! array_is_list($message['read_by'])) {
                    throw new InvalidArgumentException("Chat message [{$id}] `read-by` must be a list of display names.");
                }
                foreach ($message['read_by'] as $name) {
                    if (! is_string($name) || trim($name) === '') {
                        throw new InvalidArgumentException("Chat message [{$id}] `read-by` names must be non-empty strings.");
                    }
                }
            }

            if (! is_array($message['actions']) || ! array_is_list($message['actions'])) {
                throw new InvalidArgumentException("Chat message [{$id}] `actions` must be a list of action keys.");
            }
            foreach ($message['actions'] as $key) {
                if (! is_string($key) || ! array_key_exists($key, $this->actions)) {
                    throw new InvalidArgumentException("Chat message [{$id}] names an unknown action [".(is_scalar($key) ? $key : gettype($key)).'].');
                }
            }
        }
    }

    private function parseInstant(string $id, mixed $value): DateTimeImmutable
    {
        if ($value instanceof \DateTimeInterface) {
            return DateTimeImmutable::createFromInterface($value);
        }
        if (is_string($value) && $value !== '') {
            try {
                return new DateTimeImmutable($value);
            } catch (Throwable) {
            }
        }

        throw new InvalidArgumentException("Chat message [{$id}] needs a parsable ISO 8601 `sent-at`.");
    }

    private function strictBool(string $attribute, mixed $value): bool
    {
        if (! is_bool($value)) {
            throw new InvalidArgumentException("Chat `{$attribute}` must be a boolean.");
        }

        return $value;
    }

    private function strictInt(string $attribute, mixed $value): int
    {
        if (is_int($value)) {
            return $value;
        }
        if (is_string($value) && preg_match('/^-?\d+$/', $value) === 1) {
            return (int) $value;
        }

        throw new InvalidArgumentException("Chat `{$attribute}` must be an integer.");
    }

    private function strictString(string $attribute, mixed $value): string
    {
        if (is_int($value)) {
            return (string) $value;
        }
        if (! is_string($value)) {
            throw new InvalidArgumentException("Chat `{$attribute}` must be a string.");
        }

        return $value;
    }
}
