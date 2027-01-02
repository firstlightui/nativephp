<?php

use FirstlightUI\Elements\FeedbackCenter as FeedbackCenterElement;
use FirstlightUI\Events\FeedbackActionPressed;
use FirstlightUI\Events\FeedbackDismissed;
use FirstlightUI\Feedback\FeedbackDismissReason;
use FirstlightUI\Feedback\FeedbackManager;
use FirstlightUI\Feedback\FeedbackStore;
use FirstlightUI\FirstlightServiceProvider;
use FirstlightUI\NativeComponents\FeedbackCenter;
use FirstlightUI\Support\WarningColors;
use Illuminate\Container\Container;
use Illuminate\Contracts\Events\Dispatcher as DispatcherContract;
use Illuminate\Events\Dispatcher;
use Illuminate\Filesystem\Filesystem;
use Illuminate\View\Compilers\BladeCompiler;
use Illuminate\View\Engines\CompilerEngine;
use Illuminate\View\Engines\EngineResolver;
use Illuminate\View\Factory;
use Illuminate\View\FileViewFinder;
use Illuminate\View\View;
use Native\Mobile\Attributes\On;
use Native\Mobile\Edge\CallbackRegistry;
use Native\Mobile\Edge\ChromeContributorRegistry;
use Native\Mobile\Edge\ComponentRegistry;
use Native\Mobile\Edge\Element;
use Native\Mobile\Edge\Elements\Column;
use Native\Mobile\Edge\Elements\Text;
use Native\Mobile\Edge\NativeComponent;
use Native\Mobile\Edge\NativeElementCollector;
use Native\Mobile\Edge\NativeTagPrecompiler;
use Native\Mobile\Testing\Native;

require_once __DIR__.'/../../vendor/nativephp/mobile/src/jump_bridge_functions.php';

if (! function_exists('app')) {
    function app(?string $abstract = null): mixed
    {
        $container = Container::getInstance();

        return $abstract === null ? $container : $container->make($abstract);
    }
}

if (! function_exists('event')) {
    function event(object $event): mixed
    {
        return app('events')->dispatch($event);
    }
}

if (! function_exists('config')) {
    function config(?string $key = null, mixed $default = null): mixed
    {
        if ($key === null) {
            return app('config');
        }

        return match ($key) {
            'app.debug' => false,
            default => $default,
        };
    }
}

if (! function_exists('view')) {
    function view(?string $view = null, array $data = []): Factory|View
    {
        $factory = app('view');

        return $view === null ? $factory : $factory->make($view, $data);
    }
}

if (! function_exists('config')) {
    function config(?string $key = null, mixed $default = null): mixed
    {
        /** @var ArrayObject<string, mixed> $repository */
        $repository = app('config');

        if ($key === null) {
            return $repository;
        }

        $segments = explode('.', $key);
        $value = $repository[array_shift($segments)] ?? null;

        foreach ($segments as $segment) {
            if (! is_array($value) || ! array_key_exists($segment, $value)) {
                return $default;
            }

            $value = $value[$segment];
        }

        return $value;
    }
}

final class FeedbackUndoTestScreen extends \FirstlightUI\NativeComponent
{
    public bool $archived = false;

    public bool $failUndo = false;

    public array $outcomes = [];

    public function archive(): void
    {
        $this->archived = true;
        app(FeedbackManager::class)->success('Archived')->id('archive')
            ->action('Undo', 'undo-archive')->send();
    }

    #[On(FeedbackActionPressed::class)]
    public function undo(string $id, string $actionKey): void
    {
        $this->outcomes[] = ['action', $id, $actionKey];
        if ($this->failUndo) {
            throw new RuntimeException('screen undo failed');
        }
        if ($id === 'archive' && $actionKey === 'undo-archive') {
            $this->archived = false;
        }
    }

    #[On(FeedbackDismissed::class)]
    public function dismissed(string $id, FeedbackDismissReason $reason): void
    {
        $this->outcomes[] = ['dismissed', $id, $reason];
    }

    public function replayCallback(int $callbackId): void
    {
        $this->dispatchUiEvent(['type' => 1, 'callback_id' => $callbackId]);
    }

    public function render(): Element
    {
        return $this->response(Column::make(
            Text::make($this->archived ? 'Archived item' : 'Active item'),
            Text::make('Archive')->onPress('archive'),
        ));
    }
}

final class FeedbackCenterTestHost extends NativeComponent
{
    public function __construct(private readonly CallbackRegistry $consumerCallbacks)
    {
        $this->nativeCallbacks = $consumerCallbacks;
    }

    /** @return array<string, mixed> */
    public function renderFeedbackCenter(): array
    {
        NativeElementCollector::reset();
        NativeElementCollector::setCallbacks($this->consumerCallbacks);
        NativeElementCollector::setOwner($this);

        $this->mountChildComponent('firstlight-feedback-center', [
            'key' => 'firstlight-feedback-center',
        ]);

        return NativeElementCollector::collect()->toArray($this->consumerCallbacks);
    }

    public function feedbackCenter(): NativeComponent
    {
        return $this->nativeChildComponents['firstlight-feedback-center|key:firstlight-feedback-center'];
    }

    public function feedbackCallbacks(): CallbackRegistry
    {
        return $this->feedbackCenter()->nativeCallbacks;
    }

    public function dispatchFeedbackCallback(int $callbackId): void
    {
        $this->dispatchUiEvent([
            'callback_id' => $callbackId,
            'type' => 1,
        ]);
    }

    public function renderPartial(View $view): Element
    {
        return $this->fromViewPartial($view);
    }
}

beforeEach(function () {
    $this->previousContainer = Container::getInstance();
    $this->container = new Container;
    Container::setInstance($this->container);

    $this->events = new Dispatcher($this->container);
    $this->container->instance('events', $this->events);
    $this->container->instance(DispatcherContract::class, $this->events);
    $this->container->instance('config', new ArrayObject([
        'app' => ['debug' => false],
        'view' => ['paths' => []],
        'app' => ['debug' => false],
    ]));

    ComponentRegistry::reset();
    ChromeContributorRegistry::reset();
    NativeElementCollector::reset();

    $this->provider = new FirstlightServiceProvider($this->container);
    $this->provider->register();
});

afterEach(function () {
    NativeTagPrecompiler::setActive(false);
    NativeElementCollector::reset();
    ComponentRegistry::reset();
    ChromeContributorRegistry::reset();
    Container::setInstance($this->previousContainer);
});

/** @return array{tree: array<string, mixed>, host: FeedbackCenterTestHost, consumer: CallbackRegistry} */
function renderFeedbackCenterFrame(FeedbackStore $store): array
{
    expect(app(FeedbackStore::class))->toBe($store);

    $consumer = new CallbackRegistry;
    $host = new FeedbackCenterTestHost($consumer);

    return [
        'tree' => $host->renderFeedbackCenter(),
        'host' => $host,
        'consumer' => $consumer,
    ];
}

/** @return array<string, mixed> */
function renderFeedbackCenter(FeedbackStore $store): array
{
    return renderFeedbackCenterFrame($store)['tree'];
}

function configureFeedbackCenterViews(Container $container, Dispatcher $events): void
{
    $files = new Filesystem;
    $cache = sys_get_temp_dir().'/firstlight-feedback-center-blade';
    $files->ensureDirectoryExists($cache);

    $blade = new BladeCompiler($files, $cache);
    $blade->precompiler(new NativeTagPrecompiler);

    $engines = new EngineResolver;
    $engines->register('blade', fn () => new CompilerEngine($blade, $files));

    $views = new Factory($engines, new FileViewFinder($files, []), $events);
    $views->setContainer($container);

    $container->instance('blade.compiler', $blade);
    $container->instance('view', $views);
}

it('delivers feedback outcomes through the mounted screen lifecycle and republishes Undo state', function () {
    configureFeedbackCenterViews($this->container, $this->events);
    $this->provider->boot();

    $global = [];
    $screen = null;
    $this->events->listen(FeedbackActionPressed::class, function (FeedbackActionPressed $event) use (&$global, &$screen): void {
        expect($screen->instance()->outcomes)->toBe([]);
        $global[] = ['action', $event->id, $event->actionKey];
    });
    $this->events->listen(FeedbackDismissed::class, function (FeedbackDismissed $event) use (&$global, &$screen): void {
        expect($screen->instance()->outcomes)->toBe([['action', $event->id, 'undo-archive']]);
        $global[] = ['dismissed', $event->id, $event->reason];
    });

    $screen = Native::test(FeedbackUndoTestScreen::class)
        ->assertSee('Active item')->fireEvent('archive', 1)->assertSee('Archived item');
    $screen->fireEvent('action', 1)->assertSet('archived', false)->assertSee('Active item');

    $expected = [
        ['action', 'archive', 'undo-archive'],
        ['dismissed', 'archive', FeedbackDismissReason::Action],
    ];
    expect($screen->instance()->outcomes)->toBe($expected)
        ->and($global)->toBe($expected)
        ->and(app(FeedbackStore::class)->all())->toBe([]);
});

it('delivers dismissal when a screen action throws and propagates the failure', function () {
    configureFeedbackCenterViews($this->container, $this->events);
    $this->provider->boot();
    $screen = Native::test(FeedbackUndoTestScreen::class)
        ->fireEvent('archive', 1)->set('failUndo', true);

    expect(fn () => $screen->fireEvent('action', 1))
        ->toThrow(RuntimeException::class, 'screen undo failed');
    expect($screen->instance()->outcomes)->toBe([
        ['action', 'archive', 'undo-archive'],
        ['dismissed', 'archive', FeedbackDismissReason::Action],
    ])->and(app(FeedbackStore::class)->all())->toBe([]);
});

it('delivers typed dismissal payloads to the screen without an action', function (string $reason) {
    configureFeedbackCenterViews($this->container, $this->events);
    $this->provider->boot();

    $screen = Native::test(FeedbackUndoTestScreen::class)->fireEvent('archive', 1);
    $screen->fireEvent('dismiss("archive", "'.$reason.'", 1)', 1)
        ->assertSet('archived', true);

    expect($screen->instance()->outcomes)->toBe([
        ['dismissed', 'archive', FeedbackDismissReason::from($reason)],
    ]);
})->with(['timeout', 'manual']);

it('completes a semantic id once across refreshed and stale publications on the active screen', function () {
    configureFeedbackCenterViews($this->container, $this->events);
    $this->provider->boot();

    $screen = Native::test(FeedbackUndoTestScreen::class)->fireEvent('archive', 1);
    $findAction = function (array $node) use (&$findAction): ?int {
        if ($node['type'] === 'firstlight.feedback-item') {
            return $node['props']['on_action'];
        }
        foreach ($node['children'] ?? [] as $child) {
            if (($id = $findAction($child)) !== null) {
                return $id;
            }
        }

        return null;
    };
    $oldCallback = $findAction($screen->tree());
    expect($oldCallback)->toBeInt();

    // Generation distinguishes publications, not authorization: a still-owned
    // old callback can complete the current semantic record, but only once.
    $screen->fireEvent('archive', 1);
    $currentCallback = $findAction($screen->tree());
    expect($currentCallback)->not->toBe($oldCallback);
    $screen->call('replayCallback', $oldCallback)
        ->call('replayCallback', $currentCallback)
        ->call('replayCallback', $oldCallback)
        ->assertSet('archived', false)->assertSee('Active item');
    expect($screen->instance()->outcomes)->toBe([
        ['action', 'archive', 'undo-archive'],
        ['dismissed', 'archive', FeedbackDismissReason::Action],
    ]);
});

it('publishes placement once on the center and defaults to bottom', function () {
    $store = app(FeedbackStore::class);
    app(FeedbackManager::class)->success('Saved')->send();
    expect(renderFeedbackCenter($store)['props']['position'] ?? 'bottom')->toBe('bottom');

    app('config')['firstlight'] = ['feedback' => ['position' => 'top']];
    $tree = renderFeedbackCenter($store);
    expect($tree['props']['position'] ?? null)->toBe('top')
        ->and($tree['children'][0]['props'])->not->toHaveKey('position');

    app('config')['firstlight'] = ['feedback' => ['position' => 'corner']];
    expect(renderFeedbackCenter($store)['props'])->toMatchArray([
        'position' => 'corner', 'done_label' => 'Done', 'problem_label' => 'Problem',
        'show_hint' => 'Show message', 'close_label' => 'Close',
    ]);

    app('config')['firstlight'] = ['feedback' => ['position' => 'middle']];
    expect(renderFeedbackCenter($store)['props']['position'] ?? 'bottom')->toBe('bottom');
});

it('expires only previously published corner problems on a new screen instance', function () {
    configureFeedbackCenterViews($this->container, $this->events);
    $this->provider->boot();
    app('config')['firstlight'] = ['feedback' => ['position' => 'corner']];
    $feedback = app(FeedbackManager::class);
    $feedback->warning('Offline')->id('old')->send();
    $feedback->danger('Retry')->id('held')->hold()->send();
    $feedback->message('Saved')->id('saved')->send();
    $feedback->danger('Failed')->id('retry')->send();
    $screen = Native::test(FeedbackUndoTestScreen::class);
    $screen->set('archived', true);
    expect(array_column(app(FeedbackStore::class)->all(), 'id'))->toContain('old');
    $feedback->warning('New failure')->id('retry')->send();
    Native::test(FeedbackUndoTestScreen::class);
    expect(array_column(app(FeedbackStore::class)->all(), 'id'))->toBe(['held', 'saved', 'retry']);
});

it('publishes the full fifo queue with package-owned callbacks', function () {
    $store = app(FeedbackStore::class);
    app(FeedbackManager::class)->success('Saved')->id('saved')
        ->action('Undo', 'undo-save')->send();
    app(FeedbackManager::class)->warning('Offline')->id('offline')->hold()->send();

    $frame = renderFeedbackCenterFrame($store);
    $tree = $frame['tree'];
    $automaticProps = $tree['children'][0]['props'];
    $heldProps = $tree['children'][1]['props'];
    $actionCallback = $automaticProps['on_action'];
    $timeoutCallback = $automaticProps['on_timeout'];
    $automaticManualCallback = $automaticProps['on_manual'];
    $heldManualCallback = $heldProps['on_manual'];

    expect($tree['type'])->toBe('firstlight.feedback-center')
        ->and(array_column($tree['children'], 'type'))->toBe([
            'firstlight.feedback-item',
            'firstlight.feedback-item',
        ])
        ->and($tree['children'])->toHaveCount(2)
        ->and($automaticProps)->toBe([
            'feedback_id' => 'saved',
            'message' => 'Saved',
            'tone' => 'success',
            'hold' => false,
            'action_label' => 'Undo',
            'on_action' => $actionCallback,
            'on_timeout' => $timeoutCallback,
            'on_manual' => $automaticManualCallback,
            'dismiss_label' => 'Dismiss',
            'dismiss_a11y_label' => 'Dismiss feedback',
        ])
        ->and($actionCallback)->toBeInt()->not->toBe(0)
        ->and($timeoutCallback)->toBeInt()->not->toBe(0)
        ->and($automaticManualCallback)->toBeInt()->not->toBe(0)
        ->and($heldProps)->toBe([
            'feedback_id' => 'offline',
            'message' => 'Offline',
            'tone' => 'warning',
            'hold' => true,
            'on_manual' => $heldManualCallback,
            'dismiss_label' => 'Dismiss',
            'dismiss_a11y_label' => 'Dismiss feedback',
            ...WarningColors::props(),
        ])
        ->and($heldManualCallback)->toBeInt()->not->toBe(0)
        ->and($tree)->not->toHaveKeys(['layout', 'style'])
        ->and($tree['children'][0])->not->toHaveKeys(['layout', 'style']);

    foreach ([
        $actionCallback,
        $timeoutCallback,
        $automaticManualCallback,
        $heldManualCallback,
    ] as $callbackId) {

        expect($frame['consumer']->resolve($callbackId))->toBeNull()
            ->and($frame['host']->feedbackCallbacks()->resolve($callbackId))->not->toBeNull();
    }
});

it('removes an action first and dispatches action then dismissal exactly once', function () {
    $feedbackId = "saved'\"|,()\\path";
    $actionKey = "undo'\"|,()\\key";
    $store = app(FeedbackStore::class);
    app(FeedbackManager::class)->success('Saved')->id($feedbackId)
        ->action('Undo', $actionKey)->send();

    $observed = [];
    $this->events->listen(FeedbackActionPressed::class, function (FeedbackActionPressed $event) use ($store, &$observed): void {
        expect($store->all())->toBe([]);
        $observed[] = ['action', $event->id, $event->actionKey];
    });
    $this->events->listen(FeedbackDismissed::class, function (FeedbackDismissed $event) use (&$observed): void {
        $observed[] = ['dismissed', $event->id, $event->reason];
    });

    $frame = renderFeedbackCenterFrame($store);
    $callbackId = $frame['tree']['children'][0]['props']['on_action'];

    expect($frame['host']->feedbackCallbacks()->resolve($callbackId))->toBe([
        'method' => 'action',
        'args' => [$feedbackId, $actionKey, 1],
    ]);

    $frame['host']->dispatchFeedbackCallback($callbackId);
    $frame['host']->dispatchFeedbackCallback($callbackId);

    expect($observed)->toBe([
        ['action', $feedbackId, $actionKey],
        ['dismissed', $feedbackId, FeedbackDismissReason::Action],
    ])->and($store->all())->toBe([]);
});

it('removes a record before rejecting a mismatched action key without dispatching events', function () {
    $feedbackId = "saved'\"|,()\\path";
    $store = app(FeedbackStore::class);
    app(FeedbackManager::class)->success('Saved')->id($feedbackId)
        ->action('Undo', "undo'\"|,()\\key")->send();

    $observed = [];
    $this->events->listen(FeedbackActionPressed::class, function (FeedbackActionPressed $event) use (&$observed): void {
        $observed[] = $event;
    });
    $this->events->listen(FeedbackDismissed::class, function (FeedbackDismissed $event) use (&$observed): void {
        $observed[] = $event;
    });

    $frame = renderFeedbackCenterFrame($store);
    $frame['host']->feedbackCenter()->action($feedbackId, "wrong'\"|,()\\key");

    expect($store->all())->toBe([])
        ->and($observed)->toBe([]);
});

it('guarantees action dismissal when an action listener throws without swallowing the failure', function () {
    $store = app(FeedbackStore::class);
    app(FeedbackManager::class)->message('Retry?')->id('retry')
        ->action('Retry', 'retry-now')->send();

    $dismissals = [];
    $this->events->listen(FeedbackActionPressed::class, function (): never {
        throw new RuntimeException('application listener failed');
    });
    $this->events->listen(FeedbackDismissed::class, function (FeedbackDismissed $event) use (&$dismissals): void {
        $dismissals[] = [$event->id, $event->reason];
    });

    $frame = renderFeedbackCenterFrame($store);
    $callbackId = $frame['tree']['children'][0]['props']['on_action'];

    expect(fn () => $frame['host']->dispatchFeedbackCallback($callbackId))
        ->toThrow(RuntimeException::class, 'application listener failed')
        ->and($dismissals)->toBe([['retry', FeedbackDismissReason::Action]])
        ->and($store->all())->toBe([]);
});

it('dispatches only the supported user dismissal reason', function (
    bool $hold,
    string $callbackProp,
    FeedbackDismissReason $expectedReason,
) {
    $store = app(FeedbackStore::class);
    $pending = app(FeedbackManager::class)->message('Status')->id('status');
    ($hold ? $pending->hold() : $pending)->send();

    $observed = [];
    $this->events->listen(FeedbackDismissed::class, function (FeedbackDismissed $event) use (&$observed): void {
        $observed[] = [$event->id, $event->reason];
    });

    $frame = renderFeedbackCenterFrame($store);
    $callbackId = $frame['tree']['children'][0]['props'][$callbackProp];

    expect($frame['host']->feedbackCallbacks()->resolve($callbackId))->toBe([
        'method' => 'dismiss',
        'args' => ['status', $expectedReason->value, 1],
    ]);

    $frame['host']->dispatchFeedbackCallback($callbackId);
    $frame['host']->dispatchFeedbackCallback($callbackId);

    expect($observed)->toBe([['status', $expectedReason]])
        ->and($store->all())->toBe([]);
})->with([
    'automatic timeout' => [false, 'on_timeout', FeedbackDismissReason::Timeout],
    'automatic platform dismissal' => [false, 'on_manual', FeedbackDismissReason::Manual],
    'held manual dismissal' => [true, 'on_manual', FeedbackDismissReason::Manual],
]);

it('fails closed for malformed and action dismissal reasons', function (string $reason) {
    $store = app(FeedbackStore::class);
    app(FeedbackManager::class)->message('Status')->id('status')->hold()->send();

    $observed = [];
    $this->events->listen(FeedbackDismissed::class, function (FeedbackDismissed $event) use (&$observed): void {
        $observed[] = $event;
    });

    $frame = renderFeedbackCenterFrame($store);
    $frame['host']->feedbackCenter()->dismiss('status', $reason);

    expect($store->all())->toHaveCount(1)
        ->and($store->all()[0]->id)->toBe('status')
        ->and($observed)->toBe([]);
})->with(['', 'later', FeedbackDismissReason::Action->value]);

it('keeps callback ids stable on navigation and refreshes them when records are republished', function () {
    $store = app(FeedbackStore::class);
    app(FeedbackManager::class)->success('Saved')->id('saved')
        ->action('Undo', 'undo-save')->send();
    app(FeedbackManager::class)->warning('Offline')->id('offline')->hold()->send();

    $first = renderFeedbackCenterFrame($store);
    $navigation = renderFeedbackCenterFrame($store);

    app(FeedbackManager::class)->success('Saved again')->id('saved')
        ->action('Undo', 'undo-save')->send();
    app(FeedbackManager::class)->warning('Offline again')->id('offline')->hold()->send();

    $second = renderFeedbackCenterFrame($store);

    expect(array_column(array_column($second['tree']['children'], 'props'), 'feedback_id'))
        ->toBe(['saved', 'offline'])
        ->and($second['tree']['children'][0]['props']['message'])->toBe('Saved again')
        ->and($second['tree']['children'][1]['props']['message'])->toBe('Offline again');

    foreach ([
        [0, 'on_action'],
        [0, 'on_timeout'],
        [0, 'on_manual'],
        [1, 'on_manual'],
    ] as [$itemIndex, $callbackProp]) {
        $priorCallback = $first['tree']['children'][$itemIndex]['props'][$callbackProp];
        $navigationCallback = $navigation['tree']['children'][$itemIndex]['props'][$callbackProp];
        $refreshedCallback = $second['tree']['children'][$itemIndex]['props'][$callbackProp];

        expect($navigationCallback)->toBe($priorCallback)
            ->and($navigation['host']->feedbackCallbacks()->resolve($navigationCallback))->not->toBeNull()
            ->and($refreshedCallback)->toBeInt()->not->toBe(0)
            ->and($refreshedCallback)->not->toBe($priorCallback)
            ->and($second['consumer']->resolve($refreshedCallback))->toBeNull()
            ->and($second['host']->feedbackCallbacks()->resolve($refreshedCallback))->not->toBeNull();
    }
});

it('registers package chrome that always renders the empty feedback sentinel', function () {
    configureFeedbackCenterViews($this->container, $this->events);
    $this->provider->boot();

    $consumer = new CallbackRegistry;
    $screen = new FeedbackCenterTestHost($consumer);
    $published = ChromeContributorRegistry::collect(
        $screen,
        null,
        fn (View $view): Element => $screen->renderPartial($view),
    );

    expect(ComponentRegistry::resolve('firstlight-feedback-center'))
        ->toBe(FeedbackCenter::class)
        ->and($published)->toHaveCount(1)
        ->and($published[0])->toBeInstanceOf(FeedbackCenterElement::class)
        ->and($published[0]->toArray($consumer)['type'])->toBe('firstlight.feedback-center')
        ->and($published[0]->toArray($consumer))->not->toHaveKey('children');
});

it('keeps native root hosts aligned with the published feedback center wire type', function () {
    $wireType = FeedbackCenterElement::make()->toArray(new CallbackRegistry)['type'];
    $root = dirname(__DIR__, 2);
    $ios = file_get_contents($root.'/resources/ios/FirstlightUIInit.swift');
    $android = file_get_contents($root.'/resources/android/FirstlightUIInit.kt');

    expect($wireType)->toBe('firstlight.feedback-center')
        ->and($ios)->toContain('consumes: "'.$wireType.'"')
        ->toContain('$0.type == "'.$wireType.'"')
        ->and($android)->toContain('consumes = "'.$wireType.'"')
        ->toContain('it.type == "'.$wireType.'"');
});
