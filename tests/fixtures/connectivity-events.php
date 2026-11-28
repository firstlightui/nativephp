<?php

// The events Connectivity listens for, from packages Firstlight does not
// require: nativephp/mobile-network#4.

namespace NativePHP\Network\Events {
    use Native\Mobile\Events\Concerns\BroadcastsGlobally;

    if (! class_exists(NetworkStatusChanged::class)) {
        class NetworkStatusChanged implements BroadcastsGlobally
        {
            public function __construct(
                public bool $connected,
                public string $type,
                public bool $isExpensive = false,
                public bool $isConstrained = false,
            ) {}
        }
    }
}
