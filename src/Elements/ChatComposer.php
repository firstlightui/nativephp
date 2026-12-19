<?php

namespace FirstlightUI\Elements;

use FirstlightUI\Media\MediaValue;
use FirstlightUI\Support\CallbackExpression;
use FirstlightUI\Support\Chrome;
use Illuminate\Support\Facades\Storage;
use InvalidArgumentException;
use Native\Mobile\Edge\CallbackRegistry;
use Native\Mobile\Edge\Element;
use Throwable;

/**
 * The message input of a chat: focused text that grows to max-lines, an attach menu, a tray
 * of files waiting to be sent, and a send action that is enabled only when there is something
 * to send. PHP owns the draft and the tray; native code owns editing and picking.
 */
class ChatComposer extends Element
{
    use Concerns\AcceptsConfirmationHaptic;

    public const MAX_ATTACHMENTS = 10;

    private const SOURCES = ['photos', 'camera', 'files'];

    protected string $type = 'firstlight.chat-composer';

    /** @var array<string, bool|int|string> */
    protected array $inputProps = [
        'value' => '',
        'label' => '',
        'placeholder' => '',
        'disabled' => false,
        'max_lines' => 6,
        'sync_mode' => 'live',
        'debounce_ms' => 300,
    ];

    /** @var list<string> */
    protected array $sources = [];

    /** @var list<MediaValue> */
    protected array $attachments = [];

    /** @var array<string, ?string> */
    protected array $callbacks = [
        'change' => null,
        'send' => null,
        'attach' => null,
        'remove_attachment' => null,
        'typing' => null,
    ];

    public static function make(): static
    {
        return new static;
    }

    public function applyAttributes(array $attrs): void
    {
        $attrs = $this->applyConfirmationHaptic($attrs);

        foreach (['_submit', '_press', 'disk', 'directory'] as $attribute) {
            if (array_key_exists($attribute, $attrs)) {
                throw new InvalidArgumentException(match ($attribute) {
                    'disk', 'directory' => "Chat Composer `{$attribute}` is not supported: `@attach` receives the picked file's temporary path, and the screen commits it with MediaStorage::commit().",
                    default => "Chat Composer `{$attribute}` is not supported; use `@send`.",
                });
            }
        }

        foreach (['value', 'label', 'placeholder'] as $attribute) {
            if (array_key_exists($attribute, $attrs)) {
                $this->inputProps[$attribute] = $this->strictString($attribute, $attrs[$attribute] ?? '');
            }
        }
        if (array_key_exists('disabled', $attrs)) {
            if (! is_bool($attrs['disabled'])) {
                throw new InvalidArgumentException('Chat Composer `disabled` must be a boolean.');
            }
            $this->disabled($attrs['disabled']);
        }
        $maxLines = $attrs['max-lines'] ?? $attrs['maxLines'] ?? null;
        if ($maxLines !== null) {
            $this->maxLines($this->strictInt('max-lines', $maxLines));
        }
        if (array_key_exists('attach', $attrs)) {
            $this->attach($attrs['attach']);
        }
        if (array_key_exists('attachments', $attrs)) {
            $this->attachments($attrs['attachments'] ?? []);
        }
        $syncMode = $attrs['sync-mode'] ?? $attrs['syncMode'] ?? null;
        if ($syncMode !== null) {
            $this->syncMode($this->strictString('sync-mode', $syncMode));
        }
        $debounce = $attrs['debounce-ms'] ?? $attrs['debounceMs'] ?? null;
        if ($debounce !== null) {
            $this->debounceMs($this->strictInt('debounce-ms', $debounce));
        }

        foreach ([
            'change' => ['_change'],
            'send' => ['_send'],
            'attach' => ['_attach'],
            'remove_attachment' => ['_removeAttachment', '_remove_attachment'],
            'typing' => ['_typing'],
        ] as $event => $keys) {
            foreach ($keys as $key) {
                if (array_key_exists($key, $attrs)) {
                    $this->callbacks[$event] = $this->strictString($key, $attrs[$key]);
                }
            }
        }

        $this->applyA11yAttributes($attrs);
    }

    public function disabled(bool $value = true): static
    {
        $this->inputProps['disabled'] = $value;

        return $this;
    }

    public function maxLines(int $lines): static
    {
        if ($lines < 1) {
            throw new InvalidArgumentException('Chat Composer `max-lines` must be at least 1.');
        }
        $this->inputProps['max_lines'] = $lines;

        return $this;
    }

    /** @param string|list<string> $sources  Any of photos, camera and files. */
    public function attach(mixed $sources): static
    {
        if (is_string($sources)) {
            $sources = $sources === '' ? [] : array_map('trim', explode(',', $sources));
        }
        if (! is_array($sources) || ! array_is_list($sources)) {
            throw new InvalidArgumentException('Chat Composer `attach` must list sources: photos, camera, files.');
        }
        $unknown = array_diff($sources, self::SOURCES);
        if ($unknown !== []) {
            throw new InvalidArgumentException('Chat Composer `attach` has unknown sources ['.implode(', ', $unknown).']; use photos, camera or files.');
        }
        $this->sources = array_values(array_unique($sources));

        return $this;
    }

    public function attachments(mixed $attachments): static
    {
        if (! is_array($attachments) || ! array_is_list($attachments)) {
            throw new InvalidArgumentException('Chat Composer `attachments` must be a list of MediaValue.');
        }
        if (count($attachments) > self::MAX_ATTACHMENTS) {
            throw new InvalidArgumentException('Chat Composer takes at most 10 attachments.');
        }
        foreach ($attachments as $index => $attachment) {
            if (! $attachment instanceof MediaValue) {
                throw new InvalidArgumentException("Chat Composer attachment [{$index}] must be a MediaValue.");
            }
        }
        $this->attachments = $attachments;

        return $this;
    }

    public function syncMode(string $mode): static
    {
        $mode = $mode === 'lazy' ? 'blur' : $mode;
        if (! in_array($mode, ['live', 'blur', 'debounce'], true)) {
            throw new InvalidArgumentException('Chat Composer sync-mode must be one of [live, blur, debounce].');
        }
        $this->inputProps['sync_mode'] = $mode;

        return $this;
    }

    public function debounceMs(int $milliseconds): static
    {
        if ($milliseconds < 50) {
            throw new InvalidArgumentException('Chat Composer debounce-ms must be at least 50 milliseconds.');
        }
        $this->inputProps['debounce_ms'] = $milliseconds;

        return $this;
    }

    public function onChange(string $method): static
    {
        $this->callbacks['change'] = $method;

        return $this;
    }

    public function onSend(string $method): static
    {
        $this->callbacks['send'] = $method;

        return $this;
    }

    public function onAttach(string $method): static
    {
        $this->callbacks['attach'] = $method;

        return $this;
    }

    public function onRemoveAttachment(string $method): static
    {
        $this->callbacks['remove_attachment'] = $method;

        return $this;
    }

    public function onTyping(string $method): static
    {
        $this->callbacks['typing'] = $method;

        return $this;
    }

    protected function resolveProps(CallbackRegistry $registry): array
    {
        if (trim((string) $this->inputProps['label']) === '') {
            throw new InvalidArgumentException('Chat Composer requires a `label`, such as "Message to Sam".');
        }
        if ($this->sources !== [] && $this->callbacks['attach'] === null) {
            throw new InvalidArgumentException('Chat Composer `attach` needs an `@attach` handler to receive picked files.');
        }

        $disabled = (bool) $this->inputProps['disabled'];
        $remove = $this->callbacks['remove_attachment'];

        $props = $this->inputProps;
        $props['attach_sources'] = $this->sources;
        $props['can_send'] = ! $disabled
            && $this->callbacks['send'] !== null
            && (trim((string) $this->inputProps['value']) !== '' || $this->attachments !== []);
        $props['attachments_json'] = json_encode(array_map(function (MediaValue $value, int $index) use ($registry, $remove, $disabled) {
            return [
                'path' => $this->localPath($value),
                'name' => basename($value->path),
                'mime' => $value->mime,
                'size' => $value->size,
                'kind' => str_starts_with($value->mime, 'image/') ? 'image' : 'file',
                'on_remove' => $remove !== null && ! $disabled
                    ? $registry->register(CallbackExpression::appendInteger($remove, $index))
                    : 0,
            ];
        }, $this->attachments, array_keys($this->attachments)), JSON_THROW_ON_ERROR | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);

        foreach (['change', 'send', 'attach', 'typing'] as $event) {
            if ($this->callbacks[$event] !== null) {
                $props["on_{$event}"] = $registry->register($this->callbacks[$event]);
            }
        }

        $props['send_label'] = Chrome::string('chat_send');
        $props['attach_label'] = Chrome::string('chat_attach');
        $props['remove_attachment_label'] = Chrome::string('chat_remove_attachment');
        $props['photo_library_label'] = Chrome::string('photo_library');
        $props['camera_label'] = Chrome::string('camera');
        $props['browse_files_label'] = Chrome::string('browse_files');

        return $props;
    }

    public function getStyle(): array
    {
        return [];
    }

    public function getLayout(): array
    {
        $layout = parent::getLayout();
        unset($layout['padding']);

        return $layout;
    }

    private function localPath(MediaValue $value): string
    {
        try {
            return Storage::disk($value->disk)->path($value->path);
        } catch (Throwable) {
            return '';
        }
    }

    private function strictString(string $attribute, mixed $value): string
    {
        if (! is_string($value)) {
            throw new InvalidArgumentException("Chat Composer `{$attribute}` must be a string.");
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

        throw new InvalidArgumentException("Chat Composer `{$attribute}` must be an integer.");
    }
}
