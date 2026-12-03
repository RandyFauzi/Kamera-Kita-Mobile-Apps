<?php

use Illuminate\Foundation\Application;
use Illuminate\Http\Request;

define('LARAVEL_START', microtime(true));

// Determine if the application is in maintenance mode...
if (file_exists($maintenance = __DIR__.'/../storage/framework/maintenance.php')) {
    require $maintenance;
}

// Register the Composer autoloader...
require __DIR__.'/../vendor/autoload.php';

// Auto-invalidate stale route cache after shared-hosting Git deploys...
$routeCache = __DIR__.'/../bootstrap/cache/routes-v7.php';
if (is_file($routeCache)) {
    $cacheMtime = (int) @filemtime($routeCache);
    foreach ([__DIR__.'/../routes/web.php', __DIR__.'/../routes/api.php', __FILE__] as $routeSource) {
        if (is_file($routeSource) && (int) @filemtime($routeSource) > $cacheMtime) {
            @unlink($routeCache);
            break;
        }
    }
}

// Bootstrap Laravel and handle the request...
/** @var Application $app */
$app = require_once __DIR__.'/../bootstrap/app.php';

$app->handleRequest(Request::capture());
