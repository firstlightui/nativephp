<?php

namespace FirstlightUI\Components;

use FirstlightUI\Components\Concerns\DecodesBladeAttributes;
use Native\Mobile\Edge\Components\Native\NativeBladeComponent;

final class ChipBar extends NativeBladeComponent
{
    use DecodesBladeAttributes;

    protected function elementType(): string
    {
        return 'firstlight.chip-bar';
    }
}
