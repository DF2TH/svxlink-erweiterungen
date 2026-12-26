<?php
/**
 * Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de>
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * Bedienung ueber die Webseite (Sprechgruppe, DTMF-Sperre, Sender, Textansagen)
 *
 * Aus, bis unter Einstellungen ein Bedien-Passwort gesetzt ist UND am Pi
 * CONTROL=1 in relais-web.conf steht.
 *
 * Ablauf: Anmelden mit Passwort -> Sitzungsschluessel (zufaellig, laeuft nach
 * 15 Minuten ohne Bedienung ab). Ein Befehl landet in einer Warteschlange, der
 * Pi holt ihn ab. Von aussen gibt es keinen Weg zum Pi.
 *
 *   POST /login    {password}        -> {token}
 *   POST /control  {token, a, v}     -> Zustand; mit a/v auch ein neuer Befehl
 *   POST /logout   {token}
 *   POST /command  (Schluessel des Pi) {done:[...]} -> {cmds:[...], active}
 *
 * Der Sitzungsschluessel kommt immer im Inhalt der Anfrage, nie als Cookie -
 * fremde Webseiten koennen deshalb nichts ausloesen.
 */

if (!defined('ABSPATH')) {
    exit;
}

define('SVXSTATUS_CTL_MIN_PASS', 10);      // Zeichen
define('SVXSTATUS_CTL_IDLE', 900);         // s ohne Bedienung bis zur Abmeldung
define('SVXSTATUS_CTL_MAX', 43200);        // s, spaetestens dann neu anmelden
define('SVXSTATUS_CTL_TRIES', 5);          // Fehlversuche je Anschluss ...
define('SVXSTATUS_CTL_LOCK', 900);         // ... dann so viele s gesperrt
define('SVXSTATUS_CTL_CMD_TTL', 30);       // s, aeltere Befehle verfallen
define('SVXSTATUS_CTL_SAY_MAX', 800);      // Zeichen je Textansage, wie in relais-ansage

function svxstatus_ctl_enabled()
{
    return (string) get_option('svxstatus_ctl_pass', '') !== '';
}

function svxstatus_ctl_arr($option)
{
    $v = get_option($option, array());
    return is_array($v) ? $v : array();
}

function svxstatus_ctl_log($text)
{
    $log = svxstatus_ctl_arr('svxstatus_ctl_log');
    array_unshift($log, array('t' => time(), 'x' => $text));
    update_option('svxstatus_ctl_log', array_slice($log, 0, 40), false);
}

/* ------------------------------------------------------------ Anmeldung */

/** Zaehler je Anschluss. IPv6: ganzes /64, sonst waeren Versuche unbegrenzt. */
function svxstatus_ctl_ip_key()
{
    $ip = isset($_SERVER['REMOTE_ADDR']) ? (string) $_SERVER['REMOTE_ADDR'] : '';
    $bin = @inet_pton($ip);
    if ($bin !== false && strlen($bin) === 16) {
        $v4 = substr($bin, 0, 12) === str_repeat("\0", 10) . "\xff\xff";
        $ip = bin2hex($v4 ? substr($bin, 12) : substr($bin, 0, 8));
    }
    return 'svxstatus_ctl_f_' . md5($ip);
}

function svxstatus_ctl_https()
{
    return is_ssl() || strpos(home_url('/'), 'https://') === 0;
}

function svxstatus_ctl_error($code, $text, $status)
{
    return new WP_Error('svxstatus_' . $code, $text, array('status' => $status));
}

function svxstatus_ctl_reply($data)
{
    $r = rest_ensure_response($data);
    $r->header('Cache-Control', 'no-store, no-cache, must-revalidate, max-age=0');
    return $r;
}

function svxstatus_ctl_body(WP_REST_Request $req)
{
    if (strlen($req->get_body()) > 12288) {
        return array();
    }
    $j = $req->get_json_params();
    return is_array($j) ? $j : array();
}

function svxstatus_ctl_login(WP_REST_Request $req)
{
    if (!svxstatus_ctl_enabled()) {
        return svxstatus_ctl_error('off', 'Die Bedienung ist nicht eingerichtet.', 403);
    }
    if (!svxstatus_ctl_https()) {
        return svxstatus_ctl_error('https', 'Anmelden geht nur über https.', 403);
    }
    $key = svxstatus_ctl_ip_key();
    $n = (int) get_transient($key);
    if ($n >= SVXSTATUS_CTL_TRIES) {
        return svxstatus_ctl_error('locked', 'Zu viele Fehlversuche. Bitte in 15 Minuten erneut versuchen.', 429);
    }
    // Erst zaehlen, dann pruefen: gleichzeitige Versuche zaehlen so auch
    set_transient($key, $n + 1, SVXSTATUS_CTL_LOCK);
    $j = svxstatus_ctl_body($req);
    $pass = isset($j['password']) && is_string($j['password']) ? $j['password'] : '';
    if ($pass === '' || strlen($pass) > 200
        || !wp_check_password($pass, (string) get_option('svxstatus_ctl_pass'))) {
        svxstatus_ctl_log('Anmeldung fehlgeschlagen');
        return svxstatus_ctl_error('wrong', 'Das Passwort stimmt nicht.', 403);
    }
    delete_transient($key);

    $token = bin2hex(random_bytes(32));
    $now = time();
    $s = array_filter(svxstatus_ctl_arr('svxstatus_ctl_sessions'), 'svxstatus_ctl_alive');
    $s[hash('sha256', $token)] = array('start' => $now, 'last' => $now);
    update_option('svxstatus_ctl_sessions', array_slice($s, -10, null, true), false);
    svxstatus_ctl_log('Angemeldet');
    return svxstatus_ctl_reply(array('token' => $token) + svxstatus_ctl_state());
}

function svxstatus_ctl_alive($s)
{
    $now = time();
    return is_array($s) && $now - (int) $s['last'] < SVXSTATUS_CTL_IDLE
        && $now - (int) $s['start'] < SVXSTATUS_CTL_MAX;
}

/** Sitzung pruefen. $touch: echte Bedienung verlaengert, blosses Abfragen nicht. */
function svxstatus_ctl_session($j, $touch)
{
    $token = isset($j['token']) && is_string($j['token']) ? $j['token'] : '';
    $all = svxstatus_ctl_arr('svxstatus_ctl_sessions');
    $h = hash('sha256', $token);
    if (!svxstatus_ctl_enabled() || strlen($token) !== 64 || !isset($all[$h])
        || !svxstatus_ctl_alive($all[$h])) {
        return false;
    }
    if ($touch) {
        $all[$h]['last'] = time();
        update_option('svxstatus_ctl_sessions', $all, false);
    }
    return $h;
}

function svxstatus_ctl_logout(WP_REST_Request $req)
{
    $h = svxstatus_ctl_session(svxstatus_ctl_body($req), false);
    if ($h) {
        $all = svxstatus_ctl_arr('svxstatus_ctl_sessions');
        unset($all[$h]);
        update_option('svxstatus_ctl_sessions', $all, false);
    }
    return svxstatus_ctl_reply(array('ok' => true));
}

/* ------------------------------------------------------------ Bedienen */

/** Felder vom Pi fuer die Bedienung pruefen (aus svxstatus_clean) */
function svxstatus_ctl_clean($in)
{
    if (!is_array($in)) {
        return null;
    }
    $btn = array();
    foreach (array_slice(is_array($in['btn'] ?? null) ? $in['btn'] : array(), 0, 8) as $b) {
        if (is_array($b) && isset($b['nr'], $b['label']) && is_int($b['nr']) && is_string($b['label'])) {
            $btn[] = array('nr' => $b['nr'], 'label' => mb_substr(sanitize_text_field($b['label']), 0, 20));
        }
    }
    $allow = is_array($in['allow'] ?? null) ? $in['allow'] : array();
    $say = array();
    foreach (array_slice(is_array($in['say'] ?? null) ? $in['say'] : array(), 0, 10) as $x) {
        if (is_array($x) && isset($x['id'], $x['text'], $x['plan']) && is_string($x['id'])
            && preg_match('/^[0-9a-f]{16}$/', $x['id']) && is_string($x['text']) && is_string($x['plan'])) {
            $say[] = array('id' => $x['id'], 'text' => mb_substr(sanitize_text_field($x['text']), 0, 80),
                'plan' => mb_substr(sanitize_text_field($x['plan']), 0, 120));
        }
    }
    return array(
        'say' => $say,
        'tx' => !empty($in['tx']),
        'dtmf_lock' => !empty($in['dtmf_lock']),
        // null = kein Papagei oder Zustand unbekannt, dann gibt es keinen Knopf
        'parrot' => is_bool($in['parrot'] ?? null) ? $in['parrot'] : null,
        'parrot_label' => is_string($in['parrot_label'] ?? null)
            ? mb_substr(sanitize_text_field($in['parrot_label']), 0, 20) : '',
        'allow' => array_values(array_intersect(array('tg', 'dtmf', 'txoff', 'txon', 'ansage'), $allow)),
        'btn' => $btn,
    );
}

function svxstatus_ctl_state()
{
    $d = get_option('svxstatus_data', null);
    $now = time();
    return array(
        'ctl' => is_array($d) && isset($d['ctl']) ? $d['ctl'] : null,
        'tg' => is_array($d) && isset($d['tg']['nr']) ? $d['tg']['nr'] : 0,
        'fresh' => $now - (int) get_option('svxstatus_received', 0) <= SVXSTATUS_OFFLINE_AFTER,
        'pi' => $now - (int) get_option('svxstatus_ctl_seen', 0) <= 45,
        'results' => svxstatus_ctl_arr('svxstatus_ctl_results'),
    );
}

/** Textansage pruefen: array(text, times, until, ident) oder Fehlertext */
function svxstatus_ctl_say($v)
{
    if (!is_array($v) || !is_string($v['text'] ?? null) || !is_string($v['times'] ?? null)
        || !is_string($v['until'] ?? null) || !is_bool($v['ident'] ?? false)) {
        return 'Unbekannter Befehl.';
    }
    $text = trim(sanitize_textarea_field($v['text']));
    $times = trim($v['times']);
    $until = trim($v['until']);
    $ident = $v['ident'] ?? false;
    if ($text === '') {
        return 'Bitte einen Text eingeben.';
    }
    if (mb_strlen($text) > SVXSTATUS_CTL_SAY_MAX) {
        return 'Der Text ist zu lang (höchstens ' . SVXSTATUS_CTL_SAY_MAX . ' Zeichen).';
    }
    if (!preg_match('/^[0-9:.,; ]{0,60}$/', $times)) {
        return 'Uhrzeiten bitte so eingeben: 12:00, 18:30';
    }
    if ($ident && $times !== '') {
        return 'Entweder Uhrzeiten oder die Stundenkennung, nicht beides.';
    }
    if ($until !== '' && !preg_match('/^\d{1,2}\.\d{1,2}\.\d{4}$/', $until)) {
        return 'Datum bitte so eingeben: 16.12.2026';
    }
    return array('text' => $text, 'times' => $times, 'until' => $until, 'ident' => $ident);
}

function svxstatus_ctl_control(WP_REST_Request $req)
{
    $j = svxstatus_ctl_body($req);
    $cmd = isset($j['a']);
    if (!svxstatus_ctl_session($j, $cmd)) {
        return svxstatus_ctl_error('session', 'Bitte neu anmelden.', 401);
    }
    $out = svxstatus_ctl_state();
    if (!$cmd) {
        return svxstatus_ctl_reply($out);
    }
    $a = $j['a'];
    $v = $j['v'] ?? null;
    $c = $out['ctl'];
    if (!$c || !$out['fresh'] || !$out['pi']) {
        return svxstatus_ctl_error('offline', 'Das Relais ist zur Zeit nicht erreichbar.', 503);
    }
    $nrs = array_column($c['btn'], 'label', 'nr');
    if ($a === 'tg' && is_int($v) && isset($nrs[$v])) {
        $need = 'tg';
        $text = 'Sprechgruppe ' . $nrs[$v];
    } elseif ($a === 'parrot' && ($v === 0 || $v === 1) && is_bool($c['parrot'] ?? null)) {
        $need = 'tg';
        $text = 'Papagei ' . ($v ? 'ein' : 'aus');
    } elseif ($a === 'dtmf_lock' && ($v === 0 || $v === 1)) {
        $need = 'dtmf';
        $text = $v ? 'DTMF sperren' : 'DTMF freigeben';
    } elseif ($a === 'tx' && ($v === 0 || $v === 1)) {
        $need = $v ? 'txon' : 'txoff';
        $text = $v ? 'Sender ein' : 'Sender aus';
    } elseif ($a === 'say') {
        $need = 'ansage';
        $v = svxstatus_ctl_say($v);
        if (is_string($v)) {
            return svxstatus_ctl_error('bad', $v, 400);
        }
        $text = 'Ansage: ' . mb_substr($v['text'], 0, 80);
    } elseif ($a === 'say_del' && is_string($v) && in_array($v, array_column($c['say'] ?? array(), 'id'), true)) {
        $need = 'ansage';
        $text = 'Ansage löschen';
    } else {
        return svxstatus_ctl_error('bad', 'Unbekannter Befehl.', 400);
    }
    if (!in_array($need, $c['allow'], true)) {
        return svxstatus_ctl_error('deny', 'Am Relais nicht freigegeben.', 403);
    }
    $now = time();
    $q = array_filter(svxstatus_ctl_arr('svxstatus_ctl_queue'), function ($x) use ($now, $a) {
        // ein neuer Befehl derselben Art ersetzt den wartenden
        return $now - $x['t'] <= SVXSTATUS_CTL_CMD_TTL && $x['a'] !== $a;
    });
    $id = bin2hex(random_bytes(8));
    $q[] = array('id' => $id, 'a' => $a, 'v' => $v, 't' => $now);
    update_option('svxstatus_ctl_queue', array_values($q), false);
    svxstatus_ctl_log('Befehl: ' . $text);
    $out['id'] = $id;
    return svxstatus_ctl_reply($out);
}

/** Der Pi holt wartende Befehle ab und meldet Ergebnisse */
function svxstatus_ctl_command(WP_REST_Request $req)
{
    $now = time();
    $j = svxstatus_ctl_body($req);
    update_option('svxstatus_ctl_seen', $now, false);
    if (!empty($j['done']) && is_array($j['done'])) {
        $res = svxstatus_ctl_arr('svxstatus_ctl_results');
        foreach (array_slice($j['done'], 0, 10) as $d) {
            if (is_array($d) && isset($d['id']) && is_string($d['id']) && preg_match('/^[0-9a-f]{16}$/', $d['id'])) {
                $msg = isset($d['msg']) && is_string($d['msg']) ? mb_substr(sanitize_text_field($d['msg']), 0, 120) : '';
                $res[] = array('id' => $d['id'], 'ok' => !empty($d['ok']), 'msg' => $msg);
                if (empty($d['ok'])) {
                    svxstatus_ctl_log('Vom Relais abgelehnt: ' . $msg);
                }
            }
        }
        update_option('svxstatus_ctl_results', array_slice($res, -10), false);
    }
    $cmds = array();
    $q = svxstatus_ctl_arr('svxstatus_ctl_queue');
    if ($q) {
        update_option('svxstatus_ctl_queue', array(), false);
        foreach ($q as $x) {
            if (svxstatus_ctl_enabled() && $now - $x['t'] <= SVXSTATUS_CTL_CMD_TTL) {
                $cmds[] = array('id' => $x['id'], 'a' => $x['a'], 'v' => $x['v'], 'age' => $now - $x['t']);
            }
        }
    }
    $active = svxstatus_ctl_enabled()
        && (bool) array_filter(svxstatus_ctl_arr('svxstatus_ctl_sessions'), 'svxstatus_ctl_alive');
    return svxstatus_ctl_reply(array('cmds' => $cmds, 'active' => $active));
}

add_action('rest_api_init', function () {
    foreach (array('login', 'control', 'logout') as $r) {
        register_rest_route('svxstatus/v1', '/' . $r, array(
            'methods' => 'POST',
            'callback' => 'svxstatus_ctl_' . $r,
            'permission_callback' => '__return_true',   // prueft Passwort bzw. Sitzung selbst
        ));
    }
    register_rest_route('svxstatus/v1', '/command', array(
        'methods' => 'POST',
        'callback' => 'svxstatus_ctl_command',
        'permission_callback' => 'svxstatus_check_key',
    ));
});

/* ------------------------------------------------------------ Anzeige */

/** Platzhalter unter der Statusanzeige, leer solange kein Passwort gesetzt ist */
function svxstatus_ctl_html()
{
    if (!svxstatus_ctl_enabled()) {
        return '';
    }
    return '<div class="svxstatus-ctl" data-api="' . esc_url(rest_url('svxstatus/v1/')) . '"></div>';
}

/* ------------------------------------------------------------ Einstellungen */

function svxstatus_ctl_admin_save()
{
    if (!isset($_POST['svxstatus_ctl_action']) || !check_admin_referer('svxstatus_ctl')) {
        return;
    }
    if ($_POST['svxstatus_ctl_action'] === 'off') {
        delete_option('svxstatus_ctl_pass');
        $msg = 'Die Bedienung über die Webseite ist abgeschaltet.';
    } else {
        $p = isset($_POST['svxstatus_ctl_pw']) ? (string) wp_unslash($_POST['svxstatus_ctl_pw']) : '';
        $p2 = isset($_POST['svxstatus_ctl_pw2']) ? (string) wp_unslash($_POST['svxstatus_ctl_pw2']) : '';
        $err = '';
        if ($p !== $p2) {
            $err = 'Die beiden Passwörter sind nicht gleich. Nichts geändert.';
        } elseif (mb_strlen($p) < SVXSTATUS_CTL_MIN_PASS || strlen($p) > 200 || trim($p) !== $p) {
            $err = 'Das Passwort braucht mindestens ' . SVXSTATUS_CTL_MIN_PASS
                . ' Zeichen, ohne Leerzeichen am Anfang oder Ende. Nichts geändert.';
        }
        if ($err !== '') {
            echo '<div class="notice notice-error"><p>' . esc_html($err) . '</p></div>';
            return;
        }
        update_option('svxstatus_ctl_pass', wp_hash_password($p), false);
        $msg = 'Bedien-Passwort gespeichert.';
    }
    // Alle angemeldeten Geraete abmelden, wartende Befehle verwerfen
    delete_option('svxstatus_ctl_sessions');
    delete_option('svxstatus_ctl_queue');
    svxstatus_ctl_log($msg);
    echo '<div class="notice notice-success"><p>' . esc_html($msg) . ' Alle Geräte sind abgemeldet.</p></div>';
}

function svxstatus_ctl_admin()
{
    $on = svxstatus_ctl_enabled();
    $d = get_option('svxstatus_data');
    $pi = is_array($d) && !empty($d['ctl']['allow']);
    ?>
        <h2>Bedienung über die Webseite</h2>
        <p>Papagei, Sprechgruppe wählen, DTMF über Funk sperren, Sender aus- und einschalten, Textansagen – nach Anmeldung mit diesem
            Passwort, auf der Statusseite und in der App.</p>
        <p><strong>Passwort:</strong> <?php echo $on ? 'gesetzt, Bedienung ist an' : 'nicht gesetzt, Bedienung ist aus'; ?><br>
            <strong>Pi:</strong> <?php echo $pi ? 'erlaubt die Bedienung' : 'erlaubt die Bedienung nicht (CONTROL=1 in /etc/svxlink/relais-web.conf)'; ?></p>
        <form method="post" autocomplete="off">
            <?php wp_nonce_field('svxstatus_ctl'); ?>
            <p><label>Neues Passwort (mindestens <?php echo (int) SVXSTATUS_CTL_MIN_PASS; ?> Zeichen)<br>
                <input type="password" name="svxstatus_ctl_pw" class="regular-text" autocomplete="new-password"></label></p>
            <p><label>Wiederholen<br>
                <input type="password" name="svxstatus_ctl_pw2" class="regular-text" autocomplete="new-password"></label></p>
            <p><button class="button button-primary" name="svxstatus_ctl_action" value="set">Passwort speichern</button>
            <?php if ($on) : ?>
                <button class="button" name="svxstatus_ctl_action" value="off">Bedienung abschalten</button>
            <?php endif; ?></p>
        </form>
        <?php $log = svxstatus_ctl_arr('svxstatus_ctl_log'); ?>
        <?php if ($log) : ?>
        <h3>Letzte Vorgänge</h3>
        <ul>
            <?php foreach ($log as $l) : ?>
            <li><?php echo esc_html(wp_date('d.m.Y H:i:s', (int) $l['t']) . '  ' . $l['x']); ?></li>
            <?php endforeach; ?>
        </ul>
        <?php endif; ?>
    <?php
}
