<?php

use FirstlightUI\Elements\ChatComposer;
use FirstlightUI\Media\MediaValue;
use Illuminate\Support\Facades\Storage;
use Native\Mobile\Edge\CallbackRegistry;
use Native\Mobile\Edge\ElementRegistry;
use Native\Mobile\Edge\NativeElementCollector;

beforeEach(function () {
    NativeElementCollector::reset();
    ElementRegistry::reset();
    ElementRegistry::register('firstlight.chat-composer', ChatComposer::class);
    Storage::swap(new class
    {
        public function disk(string $name): object
        {
            return new class($name)
            {
                public function __construct(private string $name) {}

                public function path(string $path): string
                {
                    return "/data/{$this->name}/{$path}";
                }
            };
        }
    });
});

afterEach(function () {
    Storage::clearResolvedInstances();
    NativeElementCollector::reset();
    ElementRegistry::reset();
});

function collectComposer(array $attributes, ?CallbackRegistry $registry = null): array
{
    NativeElementCollector::leaf('firstlight.chat-composer', ['label' => 'Message to Sam', ...$attributes]);

    return NativeElementCollector::collect()->toArray($registry ?? new CallbackRegistry);
}

function composerFiles(): array
{
    return [
        new MediaValue('mobile_public', 'chat/p.jpg', 'image/jpeg', 1200, 40, 30),
        new MediaValue('mobile_public', 'chat/Invoice.pdf', 'application/pdf', 245760),
    ];
}

it('publishes the draft, sources and a removable tray', function () {
    $registry = new CallbackRegistry;
    $tree = collectComposer([
        'value' => 'On my way',
        'placeholder' => 'Message',
        'attach' => 'photos, camera,files',
        'attachments' => composerFiles(),
        'sync-mode' => 'debounce',
        '_send' => 'send',
        '_attach' => 'addAttachment',
        '_removeAttachment' => 'removeAttachment',
        '_typing' => 'whisperTyping',
    ], $registry);
    $tray = json_decode($tree['props']['attachments_json'], true);

    expect($tree['type'])->toBe('firstlight.chat-composer')
        ->and($tree['props'])->toMatchArray([
            'value' => 'On my way',
            'placeholder' => 'Message',
            'max_lines' => 6,
            'sync_mode' => 'debounce',
            'attach_sources' => ['photos', 'camera', 'files'],
            'can_send' => true,
            'send_label' => 'Send',
        ])
        ->and($tray[0])->toMatchArray(['kind' => 'image', 'path' => '/data/mobile_public/chat/p.jpg', 'name' => 'p.jpg'])
        ->and($tray[1])->toMatchArray(['kind' => 'file', 'name' => 'Invoice.pdf', 'size' => 245760])
        // The second tile removes index 1, not the first one.
        ->and($registry->resolve($tray[1]['on_remove'])['args'])->toBe([1])
        ->and($registry->resolve($tree['props']['on_attach'])['method'])->toBe('addAttachment')
        ->and($registry->resolve($tree['props']['on_typing'])['method'])->toBe('whisperTyping');
});

it('enables send only when there is something to send', function (array $attributes, bool $canSend) {
    expect(collectComposer(['_send' => 'send', ...$attributes])['props']['can_send'])->toBe($canSend);
})->with([
    'empty' => [[], false],
    'whitespace only' => [['value' => " \n "], false],
    'text' => [['value' => 'hi'], true],
    'attachment only' => [['attachments' => [composerFiles()[1]]], true],
    'disabled with text' => [['value' => 'hi', 'disabled' => true], false],
]);

it('cannot send without a send handler, and disabled tiles cannot be removed', function () {
    $tree = collectComposer(['value' => 'hi', 'disabled' => true, 'attachments' => composerFiles(), '_removeAttachment' => 'remove']);

    expect(collectComposer(['value' => 'hi'])['props']['can_send'])->toBeFalse()
        ->and(array_column(json_decode($tree['props']['attachments_json'], true), 'on_remove'))->toBe([0, 0]);
});

it('fails before publication for malformed composers', function (array $attributes, string $message) {
    expect(fn () => collectComposer($attributes))->toThrow(InvalidArgumentException::class, $message);
})->with([
    'missing label' => [['label' => ''], 'requires a `label`'],
    'unknown source' => [['attach' => 'photos,video', '_attach' => 'a'], 'unknown sources [video]'],
    'attach without handler' => [['attach' => 'files'], 'needs an `@attach` handler'],
    'non MediaValue' => [['attachments' => ['/tmp/a.jpg']], 'must be a MediaValue'],
    'too many attachments' => [['attachments' => array_fill(0, 11, composerFiles()[0])], 'at most 10'],
    'zero max-lines' => [['max-lines' => 0], 'at least 1'],
    'non-boolean disabled' => [['disabled' => 'yes'], 'must be a boolean'],
    'unknown sync mode' => [['sync-mode' => 'focus'], 'must be one of'],
    'disk' => [['disk' => 'mobile_public'], 'MediaStorage::commit()'],
    'submit' => [['_submit' => 'x'], 'use `@send`'],
]);
