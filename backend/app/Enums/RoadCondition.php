<?php

namespace App\Enums;

enum RoadCondition: string
{
    case Passable = 'passable';
    case Caution = 'caution';
    case Impassable = 'impassable';
}
