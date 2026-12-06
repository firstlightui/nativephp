<?php

use FirstlightUI\Elements\Chat;
use FirstlightUI\FirstlightTagPrecompiler;
use FirstlightUI\Media\MediaValue;
use Illuminate\Container\Container;
use Illuminate\Support\Facades\Storage;
use Native\Mobile\Edge\CallbackRegistry;
use Native\Mobile\Edge\ElementRegistry;
use Native\Mobile\Edge\NativeElementCollector;
use Native\Mobile\Edge\NativeTagPrecompiler;

beforeEach(function () {
    NativeElementCollector::reset();
    ElementRegistry::reset();
    ElementRegistry::register('firstlight.chat', Chat::class);
});

afterEach(function () {
    Storage::clearResolvedInstances();
    NativeElementCollector::reset();
    ElementRegistry::reset();
});

function collectChat(array $attributes, ?CallbackRegistry $registry = null): array
{
    NativeElementCollector::leaf('firstlight.chat', [
        'me' => 'u1',
        'label' => 'Chat with Sam',
        ...$attributes,
    ]);

    return NativeElementCollector::collect()->toArray($registry ?? new CallbackRegistry);
}

function chatMessages(): array
{
    return [
        ['id' => 'm1', 'author' => 'u2', 'author-name' => 'Sam', 'body' => 'See you at 6', 'sent-at' => '2026-11-27T23:59:00+11:00'],
        ['id' => 'm2', 'author' => 'u1', 'body' => 'On my way', 'sent-at' => '2026-11-28T00:01:00+11:00', 'status' => 'read', 'read-by' => ['Sam', 'Alex', 'Kim']],
        ['id' => 'm3', 'author' => 'u1', 'body' => '', 'sent-at' => '2026-11-28T00:02:00+11:00', 'status' => 'failed', 'attachments' => [
            ['id' => 'a1', 'kind' => 'image', 'source' => 'https://cdn.example.com/p.jpg', 'width' => 800, 'height' => 600, 'progress' => 0.5],
            ['id' => 'a2', 'kind' => 'file', 'name' => 'Invoice.pdf', 'mime' => 'application/pdf', 'size' => 245760],
        ]],
    ];
}

function chatWire(array $tree): array
{
    return json_decode($tree['props']['messages_json'], true, flags: JSON_THROW_ON_ERROR);
}

it('publishes messages oldest first with outgoing status, receipts and attachments', function () {
    $tree = collectChat(['messages' => chatMessages(), 'typing' => ['Sam'], 'has-older' => true]);
    $messages = chatWire($tree);

    expect($tree['type'])->toBe('firstlight.chat')
        ->and($tree['props'])->toMatchArray([
            'label' => 'Chat with Sam',
            'me' => 'u1',
            'typing' => ['Sam'],
            'has_older' => true,
            'windowed' => false,
            'count' => 3,
            'window_from' => 0,
            'window_to' => 2,
            'scroll_to' => '',
        ])
        ->and(array_column($messages, 'id'))->toBe(['m1', 'm2', 'm3'])
        // Instants cross midnight in +11:00, so the wire carries absolute milliseconds, not local dates.
        ->and($messages[0]['sent_at'])->toBe(1795784340000)
        ->and($messages[0]['status'])->toBe('')
        ->and($messages[1]['read_by'])->toBe(['Sam', 'Alex', 'Kim'])
        ->and($messages[2]['attachments'][0])->toMatchArray(['kind' => 'image', 'url' => 'https://cdn.example.com/p.jpg', 'path' => '', 'width' => 800, 'progress' => 0.5])
        ->and($messages[2]['attachments'][1])->toMatchArray(['kind' => 'file', 'name' => 'Invoice.pdf', 'size' => 245760, 'progress' => -1])
        ->and($tree['props']['typing_text'])->toBe('Sam is typing')
        // Only the newest outgoing message (m3, failed) carries a line; failed shows Not sent natively.
        ->and(array_column($messages, 'status_line'))->toBe(['', '', ''])
        ->and($messages[2]['photos_text'])->toBe('1 photo');
});

it('words the newest outgoing status from its readers', function (array $readBy, string $line) {
    $messages = array_slice(chatMessages(), 0, 2);
    $messages[1]['read-by'] = $readBy;

    expect(chatWire(collectChat(['messages' => $messages]))[1]['status_line'])->toBe($line);
})->with([
    'nobody named' => [[], 'Read'],
    'one' => [['Sam'], 'Read by Sam'],
    'two' => [['Sam', 'Alex'], 'Read by Sam and Alex'],
    'three' => [['Sam', 'Alex', 'Kim'], 'Read by Sam and 2 others'],
    'two others counted from one' => [['Sam', 'Alex', 'Kim', 'Lee'], 'Read by Sam and 3 others'],
]);

it('ticks every settled outgoing message only when asked', function () {
    $messages = [
        chatMessages()[0],
        ['id' => 'm2', 'author' => 'u1', 'body' => 'One', 'sent-at' => '2026-11-28T00:01:00+11:00', 'status' => 'read', 'read-by' => ['Sam']],
        ['id' => 'm3', 'author' => 'u1', 'body' => 'Two', 'sent-at' => '2026-11-28T00:02:00+11:00', 'status' => 'delivered'],
        ['id' => 'm4', 'author' => 'u1', 'body' => 'Three', 'sent-at' => '2026-11-28T00:03:00+11:00', 'status' => 'failed'],
        ['id' => 'm5', 'author' => 'u1', 'body' => 'Four', 'sent-at' => '2026-11-28T00:04:00+11:00'],
        ['id' => 'm6', 'author' => 'u1', 'body' => 'Five', 'sent-at' => '2026-11-28T00:05:00+11:00', 'status' => 'sending'],
        ['id' => 'm7', 'author' => 'u1', 'body' => 'Six', 'sent-at' => '2026-11-28T00:06:00+11:00', 'status' => 'sent'],
    ];

    expect(array_column(chatWire(collectChat(['messages' => $messages])), 'tick'))->toBe(['', '', '', '', '', '', '']);

    $wire = chatWire(collectChat(['messages' => $messages, 'ticks' => true]));
    expect(array_column($wire, 'tick'))->toBe(['', 'read', 'delivered', '', '', '', 'sent'])
        ->and(array_column($wire, 'tick_label'))->toBe(['', 'Read', 'Delivered', '', '', '', 'Sent'])
        // The newest outgoing message keeps its status line beside its tick.
        ->and(array_column($wire, 'status_line'))->toBe(['', '', '', '', '', '', 'Sent']);
});

it('shows no status when the window ends before the newest message', function () {
    $tree = collectChat(['messages' => array_slice(chatMessages(), 0, 2), 'count' => 10, 'window-from' => 0, 'window-to' => 1]);

    expect(array_column(chatWire($tree), 'status_line'))->toBe(['', '']);
});

it('words several people typing', function () {
    expect(collectChat(['messages' => [], 'typing' => ['Sam', 'Alex']])['props']['typing_text'])->toBe('Sam and Alex are typing')
        ->and(collectChat(['messages' => [], 'typing' => ['Sam', 'Alex', 'Kim']])['props']['typing_text'])->toBe('Several people are typing');
});

it('passes the action key and then the message id to the action handler', function () {
    $registry = new CallbackRegistry;
    $messages = chatMessages();
    $messages[1]['actions'] = ['reply', 'delete'];
    $tree = collectChat([
        'messages' => $messages,
        'actions' => ['reply' => 'Reply', 'delete' => ['label' => 'Delete', 'destructive' => true]],
        '_action' => 'messageAction',
    ], $registry);
    $actions = json_decode($tree['props']['actions_json'], true);

    expect(array_column($actions, 'key'))->toBe(['reply', 'delete'])
        ->and($actions[1]['destructive'])->toBeTrue()
        ->and($actions[0]['destructive'])->toBeFalse()
        // Native sends the message id as the event text, which core appends after these args.
        ->and($registry->resolve($actions[1]['on_select'])['args'])->toBe(['delete']);
});

it('registers an open callback only for files with no local copy', function () {
    $registry = new CallbackRegistry;
    $messages = chatMessages();
    $messages[2]['attachments'][] = ['id' => 'a3', 'kind' => 'file', 'source' => '/data/cache/notes.txt'];
    $tree = collectChat(['messages' => $messages, '_openAttachment' => 'download'], $registry);
    $attachments = chatWire($tree)[2]['attachments'];

    expect($attachments[0]['on_open'])->toBe(0)
        ->and($registry->resolve($attachments[1]['on_open'])['args'])->toBe(['m3'])
        ->and($attachments[2]['on_open'])->toBe(0)
        ->and($attachments[2]['name'])->toBe('notes.txt');
});

it('resolves a MediaValue attachment to its local path and metadata', function () {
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
    $messages = [['id' => 'm1', 'author' => 'u1', 'sent-at' => '2026-11-28T00:00:00Z', 'attachments' => [
        ['id' => 'a1', 'kind' => 'image', 'source' => new MediaValue('mobile_public', 'chat/p.jpg', 'image/jpeg', 1, 40, 30)],
    ]]];

    $attachment = chatWire(collectChat(['messages' => $messages]))[0]['attachments'][0];

    expect($attachment['path'])->toBe('/data/mobile_public/chat/p.jpg')
        ->and($attachment)->toMatchArray(['mime' => 'image/jpeg', 'width' => 40, 'height' => 30, 'url' => '']);
});

it('publishes a window of a longer chat and decodes window changes as two integers', function () {
    $registry = new CallbackRegistry;
    $tree = collectChat([
        'messages' => array_slice(chatMessages(), 1),
        'count' => 1200,
        'window-from' => 1198,
        'window-to' => 1300,
        '_windowChange' => 'setVirtualWindow',
    ], $registry);

    expect($tree['props'])->toMatchArray(['windowed' => true, 'count' => 1200, 'window_from' => 1198, 'window_to' => 1199])
        ->and($registry->kind($tree['props']['on_window_change']))->toBe('virtual_window');
});

it('registers the plain read, retry and load-older callbacks', function () {
    $registry = new CallbackRegistry;
    $tree = collectChat(['messages' => chatMessages(), '_read' => 'markReadUpTo', '_retry' => 'resend', '_loadOlder' => 'loadOlder'], $registry);

    expect($registry->resolve($tree['props']['on_read'])['method'])->toBe('markReadUpTo')
        ->and($registry->resolve($tree['props']['on_retry'])['args'])->toBe([])
        ->and($registry->resolve($tree['props']['on_load_older'])['method'])->toBe('loadOlder');
});

it("shows times in the phone's timezone unless the chat names one", function () {
    $previous = Container::getInstance();
    $container = new Container;
    Container::setInstance($container);
    $container->instance('config', new class
    {
        public function get(string $key, mixed $default = null): mixed
        {
            return $key === 'app.timezone' ? 'UTC' : $default;
        }
    });

    try {
        expect(collectChat(['messages' => []])['props']['timezone'])->toBe('')
            ->and(collectChat(['messages' => [], 'timezone' => 'Australia/Sydney'])['props']['timezone'])->toBe('Australia/Sydney');
    } finally {
        Container::setInstance($previous);
    }
});

it('fails before publication for malformed chats', function (array $attributes, string $message) {
    expect(fn () => collectChat($attributes))->toThrow(InvalidArgumentException::class, $message);
})->with([
    'missing me' => [['me' => null, 'messages' => []], 'requires `me`'],
    'missing label' => [['label' => '', 'messages' => []], 'requires a `label`'],
    'duplicate id' => [['messages' => [chatMessages()[0], chatMessages()[0]]], 'duplicate message id [m1]'],
    'out of order' => [['messages' => [chatMessages()[1], chatMessages()[0]]], 'out of order'],
    'empty message' => [['messages' => [['id' => 'x', 'author' => 'u2', 'body' => '  ', 'sent-at' => '2026-11-28T00:00:00Z']]], 'needs a body, attachments, or both'],
    'bad instant' => [['messages' => [['id' => 'x', 'author' => 'u2', 'body' => 'hi', 'sent-at' => 'soon']]], 'parsable ISO 8601'],
    'incoming status' => [['messages' => [[...chatMessages()[0], 'status' => 'read']]], "is incoming, so it can't have a `status`"],
    'incoming read-by' => [['messages' => [[...chatMessages()[0], 'read-by' => ['Sam']]]], "can't have `read-by`"],
    'unknown status' => [['messages' => [[...chatMessages()[1], 'status' => 'seen']]], '`status` must be one of'],
    'unknown action' => [['messages' => [[...chatMessages()[1], 'actions' => ['reply', 'delete']]], 'actions' => ['reply' => 'Reply']], 'unknown action [delete]'],
    'remote file' => [['messages' => [['id' => 'x', 'author' => 'u1', 'sent-at' => '2026-11-28T00:00:00Z', 'attachments' => [['id' => 'a', 'kind' => 'file', 'source' => 'https://x.test/f.pdf']]]]], 'file with a remote URL'],
    'http image' => [['messages' => [['id' => 'x', 'author' => 'u1', 'sent-at' => '2026-11-28T00:00:00Z', 'attachments' => [['id' => 'a', 'kind' => 'image', 'source' => 'http://x.test/p.jpg']]]]], '`source` must be'],
    'progress over 1' => [['messages' => [['id' => 'x', 'author' => 'u1', 'sent-at' => '2026-11-28T00:00:00Z', 'attachments' => [['id' => 'a', 'kind' => 'image', 'source' => '/p.jpg', 'progress' => 1.5]]]]], '`progress` must be'],
    'too many actions' => [['messages' => [], 'actions' => ['a' => 'A', 'b' => 'B', 'c' => 'C', 'd' => 'D', 'e' => 'E']], 'at most 4'],
    'partial window' => [['messages' => [], 'count' => 10], 'together'],
    'window size mismatch' => [['messages' => chatMessages(), 'count' => 10, 'window-from' => 0, 'window-to' => 3], 'holds 4 messages but 3'],
    'window change without window' => [['messages' => [], '_windowChange' => 'w'], 'needs windowed mode'],
    'unknown scroll-to' => [['messages' => chatMessages(), 'scroll-to' => 'm9'], "isn't a published message id"],
    'non-boolean has-older' => [['messages' => [], 'has-older' => 'yes'], 'must be a boolean'],
    'non-boolean ticks' => [['messages' => [], 'ticks' => 'yes'], '`ticks` must be a boolean'],
    'native:model' => [['messages' => [], '_change' => 'x'], 'not supported'],
    'unknown timezone' => [['messages' => [], 'timezone' => 'Sydney'], 'valid IANA timezone'],
]);

it('caps a publication at 500 messages', function () {
    $messages = array_map(fn (int $i) => ['id' => "m{$i}", 'author' => 'u2', 'body' => 'hi', 'sent-at' => '2026-11-28T00:00:00Z'], range(1, 501));

    expect(fn () => collectChat(['messages' => $messages]))->toThrow(InvalidArgumentException::class, 'at most 500');
});

it('precompiles both public tags with their manifest events through the NativePHP Blade seam', function () {
    $manifest = json_decode(file_get_contents(dirname(__DIR__, 2).'/nativephp.json'), true, flags: JSON_THROW_ON_ERROR);
    foreach ($manifest['components'] as $component) {
        NativeTagPrecompiler::registerElementEvents($component['element_events'] ?? []);
    }
    NativeTagPrecompiler::setActive(true);

    try {
        $compiled = (new FirstlightTagPrecompiler)(
            '<firstlight:chat :messages="$messages" me="u1" @loadOlder="older" @read="read" @retry="retry" @action="act" @openAttachment="open" @windowChange="slide" label="Chat" />'
            .'<firstlight:chat-composer native:model="draft" @send="send" @attach="attach" @removeAttachment="remove" @typing="typing" label="Message" />'
        );
    } finally {
        NativeTagPrecompiler::setActive(false);
        NativeTagPrecompiler::resetElementEvents();
    }

    // `chat` must not swallow the `chat-composer` tag, and each event must reach the element.
    expect($compiled)
        ->toContain('<x-native-firstlight-chat ')
        ->toContain('<x-native-firstlight-chat-composer ')
        ->toContain('_loadOlder="older"')
        ->toContain('_openAttachment="open"')
        ->toContain('_windowChange="slide"')
        ->toContain('_removeAttachment="remove"')
        ->toContain('_typing="typing"')
        ->not->toContain('<firstlight:');
});
