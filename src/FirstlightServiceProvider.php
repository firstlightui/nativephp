<?php

namespace FirstlightUI;

use FirstlightUI\Connectivity\ConnectivityManager;
use FirstlightUI\Console\InstallIconCommand;
use FirstlightUI\Console\MakeScreenCommand;
use FirstlightUI\Console\StarterCommand;
use FirstlightUI\Drafts\DraftStore;
use FirstlightUI\Feedback\FeedbackManager;
use FirstlightUI\Feedback\FeedbackStore;
use FirstlightUI\Feedback\FeedbackTone;
use FirstlightUI\Haptics\HapticsManager;
use FirstlightUI\NativeComponents\FeedbackCenter;
use Illuminate\Support\ServiceProvider;
use Native\Mobile\Edge\ChromeContributorRegistry;
use Native\Mobile\Edge\ComponentRegistry;
use Native\Mobile\Edge\Element;
use Native\Mobile\Edge\Layouts\NativeLayout;
use Native\Mobile\Edge\NativeComponent;

class FirstlightServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->app->singleton(FeedbackStore::class);
        $this->app->singleton(FeedbackManager::class);
        $this->app->singleton(DraftStore::class);
        $this->app->singleton(ConnectivityManager::class);
        $this->app->singleton(HapticsManager::class);

        ComponentRegistry::register('firstlight-feedback-center', FeedbackCenter::class);
    }

    public function boot(): void
    {
        $this->loadFirstlightTranslations();
        $this->loadFirstlightViews();

        if ($this->app->bound('events')) {
            $this->app->make(ConnectivityManager::class)->listen($this->app->make('events'));
        }

        // Track publications, not IDs: a new screen can send the same ID before its first frame.
        $problemScreens = new \WeakMap;
        ChromeContributorRegistry::register(function (NativeComponent $screen, ?NativeLayout $layout, callable $renderPartial) use ($problemScreens): Element {
            if (data_get(app(), 'config.firstlight.feedback.position') === 'corner') {
                $store = app(FeedbackStore::class);
                foreach ($store->all() as $record) {
                    if ($record->hold || ! in_array($record->tone, [FeedbackTone::Warning, FeedbackTone::Danger], true)) {
                        continue;
                    }
                    if (! isset($problemScreens[$record])) {
                        $problemScreens[$record] = \WeakReference::create($screen);
                    } elseif ($problemScreens[$record]->get() !== $screen) {
                        $store->remove($record->id);
                    }
                }
            }

            return $renderPartial(view('firstlight::native.feedback-center'));
        });

        $this->app->make('blade.compiler')->prepareStringsForCompilationUsing(
            new FirstlightTagPrecompiler
        );

        if (method_exists($this->app, 'runningInConsole') && $this->app->runningInConsole()) {
            $this->commands([MakeScreenCommand::class, InstallIconCommand::class, StarterCommand::class]);
        }
    }

    private function loadFirstlightTranslations(): void
    {
        $path = __DIR__.'/../lang';

        if ($this->app->bound('translator')) {
            $this->loadTranslationsFrom($path, 'firstlight');
        } else {
            $this->app->afterResolving('translator', function (): void {
                $this->loadTranslationsFrom(__DIR__.'/../lang', 'firstlight');
            });
        }

        if (method_exists($this->app, 'langPath')) {
            $this->publishes([
                $path => $this->app->langPath('vendor/firstlight'),
            ], 'firstlight-lang');
        }
    }

    private function loadFirstlightViews(): void
    {
        $config = $this->app->bound('config')
            ? $this->app->make('config')
            : null;

        if (is_array($config) || $config instanceof \ArrayAccess) {
            $this->loadViewsFrom(__DIR__.'/../resources/views', 'firstlight');

            return;
        }

        $register = fn ($view) => $view->addNamespace(
            'firstlight',
            __DIR__.'/../resources/views',
        );

        $this->app->afterResolving('view', $register);

        if ($this->app->resolved('view')) {
            $register($this->app->make('view'));
        }
    }
}
