<?php
/**
 * Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de>
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * App fuers Handy (Web-App / PWA)
 *
 * Unter <webseite>/relais-app/ steht die Statusanzeige als eigene Seite im
 * Vollbild, ohne das Design der Webseite. Mit Manifest und Service Worker
 * laesst sie sich auf Android und iPhone als App auf den Startbildschirm legen.
 *
 *   /relais-app/                Seite
 *   /relais-app/manifest.json   App-Beschreibung (Name, Symbol, Farben)
 *   /relais-app/sw.js           Service Worker (Seite offline, Status immer live)
 *
 * Ohne "schoene" Permalinks gehen dieselben Adressen als ?svxstatus_app=...
 * (dann ohne Service Worker).
 */

if (!defined('ABSPATH')) {
    exit;
}

define('SVXSTATUS_APP_SLUG', 'relais-app');

function svxstatus_app_pretty()
{
    return (bool) get_option('permalink_structure');
}

function svxstatus_app_url($file = '')
{
    if (svxstatus_app_pretty()) {
        return home_url('/' . SVXSTATUS_APP_SLUG . '/' . $file);
    }
    return add_query_arg('svxstatus_app', $file === '' ? 'page' : $file, home_url('/'));
}

function svxstatus_app_asset($file)
{
    $path = plugin_dir_path(SVXSTATUS_FILE) . 'assets/' . $file;
    $ver = SVXSTATUS_VERSION . (file_exists($path) ? '.' . filemtime($path) : '');
    return plugins_url('assets/' . $file, SVXSTATUS_FILE) . '?ver=' . $ver;
}

/** Rufzeichen aus den letzten Daten vom Pi, sonst "Relais" */
function svxstatus_app_call()
{
    $d = get_option('svxstatus_data');
    $call = is_array($d) && isset($d['station']['call']) ? trim((string) $d['station']['call']) : '';
    return $call !== '' ? $call : 'Relais';
}

/* ------------------------------------------------------------ Adressen */

add_action('init', function () {
    add_rewrite_rule('^' . SVXSTATUS_APP_SLUG . '/?$', 'index.php?svxstatus_app=page', 'top');
    add_rewrite_rule('^' . SVXSTATUS_APP_SLUG . '/(manifest\.json|sw\.js)$',
        'index.php?svxstatus_app=$matches[1]', 'top');
    // Nach Installation oder Update die Adressen einmal neu einlesen
    if (get_option('svxstatus_app_rules') !== SVXSTATUS_VERSION) {
        flush_rewrite_rules(false);
        update_option('svxstatus_app_rules', SVXSTATUS_VERSION, true);
    }
});

add_filter('query_vars', function ($vars) {
    $vars[] = 'svxstatus_app';
    return $vars;
});

register_deactivation_hook(SVXSTATUS_FILE, function () {
    delete_option('svxstatus_app_rules');
    delete_option('rewrite_rules');   // wird beim naechsten Aufruf ohne die App neu erzeugt
});

add_action('parse_request', function ($wp) {
    $what = isset($wp->query_vars['svxstatus_app']) ? (string) $wp->query_vars['svxstatus_app'] : '';
    if ($what === '') {
        return;
    }
    nocache_headers();
    header('X-Content-Type-Options: nosniff');
    switch ($what) {
        case 'manifest.json':
            header('Content-Type: application/manifest+json; charset=utf-8');
            echo svxstatus_app_manifest();
            break;
        case 'sw.js':
            header('Content-Type: application/javascript; charset=utf-8');
            echo svxstatus_app_sw();
            break;
        default:
            header('Content-Type: text/html; charset=utf-8');
            echo svxstatus_app_page();
    }
    exit;
});

/* ------------------------------------------------------------ Inhalte */

function svxstatus_app_manifest()
{
    $call = svxstatus_app_call();
    $icons = array();
    foreach (array(192, 512) as $n) {
        $icons[] = array(
            'src' => svxstatus_app_asset('icon-' . $n . '.png'),
            'sizes' => $n . 'x' . $n,
            'type' => 'image/png',
            'purpose' => 'any',
        );
    }
    $icons[] = array(
        'src' => svxstatus_app_asset('icon-512.png'),
        'sizes' => '512x512',
        'type' => 'image/png',
        'purpose' => 'maskable',
    );
    $m = array(
        'id' => svxstatus_app_url(),
        'name' => $call . ' Relais-Status',
        'short_name' => $call,
        'description' => 'Live-Status des Relais ' . $call,
        'lang' => 'de',
        'start_url' => svxstatus_app_url(),
        'display' => 'standalone',
        'orientation' => 'any',
        'background_color' => '#101418',
        'theme_color' => '#101418',
        'icons' => $icons,
    );
    if (svxstatus_app_pretty()) {
        $m['scope'] = svxstatus_app_url();
    }
    return wp_json_encode($m, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE | JSON_PRETTY_PRINT);
}

function svxstatus_app_sw()
{
    $shell = array(
        svxstatus_app_url(),
        svxstatus_app_url('manifest.json'),
        svxstatus_app_asset('status.css'),
        svxstatus_app_asset('status.js'),
        svxstatus_app_asset('app.js'),
        svxstatus_app_asset('control.js'),
        svxstatus_app_asset('icon-192.png'),
    );
    $paths = array_map(function ($u) {
        return (string) wp_parse_url($u, PHP_URL_PATH);
    }, $shell);
    $cache = 'svxstatus-app-' . md5(implode('|', $shell));
    return "/* Service Worker der Relais-App: Seite auch offline, Status immer live */\n"
        . 'var CACHE = ' . wp_json_encode($cache) . ";\n"
        . 'var SHELL = ' . wp_json_encode($shell, JSON_UNESCAPED_SLASHES) . ";\n"
        . 'var PATHS = ' . wp_json_encode($paths, JSON_UNESCAPED_SLASHES) . ";\n"
        . <<<'JS'

self.addEventListener('install', function (e) {
  e.waitUntil(caches.open(CACHE).then(function (c) { return c.addAll(SHELL); })
    .then(function () { return self.skipWaiting(); }));
});

self.addEventListener('activate', function (e) {
  e.waitUntil(caches.keys().then(function (keys) {
    return Promise.all(keys.filter(function (k) {
      return k.indexOf('svxstatus-app-') === 0 && k !== CACHE;
    }).map(function (k) { return caches.delete(k); }));
  }).then(function () { return self.clients.claim(); }));
});

self.addEventListener('fetch', function (e) {
  var req = e.request;
  if (req.method !== 'GET') return;
  var url = new URL(req.url);
  if (url.origin !== self.location.origin) return;
  // Statusdaten nie aus dem Speicher - immer live vom Server
  if (url.pathname.indexOf('/wp-json/') >= 0 || url.searchParams.has('rest_route')) return;
  if (req.mode !== 'navigate' && PATHS.indexOf(url.pathname) < 0) return;
  // Erst Netz (Aenderungen kommen sofort an), ohne Netz die gespeicherte Fassung
  function stored() {
    return caches.match(req, { ignoreSearch: true }).then(function (r) {
      return r || caches.match(SHELL[0]);
    });
  }
  e.respondWith(fetch(req).then(function (res) {
    if (res.ok) {
      var copy = res.clone();
      caches.open(CACHE).then(function (c) { c.put(req, copy); });
      return res;
    }
    // Fehlerseite des Servers: lieber die gespeicherte Fassung zeigen
    return stored().then(function (r) { return r || res; });
  }).catch(stored));
});
JS;
}

function svxstatus_app_page()
{
    $call = esc_html(svxstatus_app_call());
    $sw = svxstatus_app_pretty() ? esc_url(svxstatus_app_url('sw.js')) : '';
    $manifest = esc_url(svxstatus_app_url('manifest.json'));
    $rest = esc_url(rest_url('svxstatus/v1/status'));
    $css = esc_url(svxstatus_app_asset('status.css'));
    $js = esc_url(svxstatus_app_asset('status.js'));
    $appjs = esc_url(svxstatus_app_asset('app.js'));
    $ctl = svxstatus_ctl_html();
    $ctlcls = $ctl !== '' ? ' svxstatus-has-ctl' : '';
    $ctljs = $ctl !== '' ? '<script src="' . esc_url(svxstatus_app_asset('control.js')) . '"></script>' : '';
    $i180 = esc_url(svxstatus_app_asset('icon-180.png'));
    $i192 = esc_url(svxstatus_app_asset('icon-192.png'));
    return <<<HTML
<!DOCTYPE html>
<html lang="de">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>{$call} Relais-Status</title>
<meta name="robots" content="noindex">
<meta name="theme-color" content="#101418">
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<meta name="apple-mobile-web-app-title" content="{$call}">
<link rel="manifest" href="{$manifest}">
<link rel="icon" type="image/png" sizes="192x192" href="{$i192}">
<link rel="apple-touch-icon" href="{$i180}">
<link rel="stylesheet" href="{$css}">
</head>
<body class="svxstatus-app-body{$ctlcls}" data-sw="{$sw}">
<div class="svxlink-status svxstatus-app" data-url="{$rest}" data-refresh="5">
<div class="svxstatus-loading">Relais-Status wird geladen &hellip;</div>
<noscript>Für die Statusanzeige wird JavaScript benötigt.</noscript>
</div>
{$ctl}
<div class="svxstatus-install" id="svxstatus-install" hidden>
<span class="svxstatus-install-txt"></span>
<button type="button" class="svxstatus-install-ok" hidden>Installieren</button>
<button type="button" class="svxstatus-install-x" aria-label="Hinweis schließen">&times;</button>
</div>
<script src="{$js}"></script>
<script src="{$appjs}"></script>
{$ctljs}
</body>
</html>
HTML;
}
