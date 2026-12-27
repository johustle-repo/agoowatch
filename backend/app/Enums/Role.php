<?php

namespace App\Enums;

enum Role: string
{
    case Public = 'public';
    case Staff = 'staff';
    case Admin = 'admin';

    public function label(): string
    {
        return match ($this) {
            self::Public => 'Public user',
            self::Staff => 'Responder / staff',
            self::Admin => 'Administrator',
        };
    }

    /** The page each role lands on after signing in. */
    public function homeRoute(): string
    {
        return match ($this) {
            self::Public => 'dashboard',
            self::Staff => 'staff.home',
            self::Admin => 'admin.home',
        };
    }
}
