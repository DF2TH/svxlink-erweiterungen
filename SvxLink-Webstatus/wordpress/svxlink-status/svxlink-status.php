<?php
/**
 * Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de>
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * Plugin Name: SvxLink Relais-Status
 * Description: Zeigt den Live-Status eines SvxLink-Relais auf der Webseite. Der Raspberry Pi am Relais sendet seinen Zustand an diese Seite; der Shortcode [relais_status] zeigt ihn an. Unter /relais-app/ gibt es die Anzeige als App fürs Handy.
 * Version: 1.5.0
 * Requires at least: 5.6
 * Requires PHP: 7.4
 * Author: Thomas Hillen, DF2TH
 * License: GPL-2.0-or-later
 * Text Domain: svxlink-status
 */

if (!defined('ABSPATH')) {
    exit;
}

define('SVXSTATUS_VERSION', '1.5.0');
define('SVXSTATUS_FILE', __FILE__);
define('SVXSTATUS_OFFLINE_AFTER', 180); // s ohne Meldung vom Pi = "keine Verbindung"

require_once __DIR__ . '/app.php';
require_once __DIR__ . '/control.php';

/* ------------------------------------------------------------ Schluessel */

register_activation_hook(__FILE__, 'svxstatus_activate');

function svxstatus_activate()
{
    if (!get_option('svxstatus_key')) {
        add_option('svxstatus_key', wp_generate_password(40, false, false), '', false);
    }
}

function svxstatus_key()
{
    $key = get_option('svxstatus_key');
    if (!$key) {
        svxstatus_activate();
        $key = get_option('svxstatus_key');
    }
    return (string) $key;
}

/* ------------------------------------------------------------ Daten pruefen */

/**
 * Nur bekannte Felder mit passendem Typ uebernehmen. Alles andere wird
 * verworfen, Texte werden gekuerzt und von HTML befreit.
 */
function svxstatus_clean($in)
{
    $str = function ($v, $max = 120) {
        if (!is_scalar($v)) {
            return '';
        }
        return mb_substr(sanitize_text_field((string) $v), 0, $max);
    };
    $num = function ($v) {
        return is_numeric($v) ? 0 + $v : 0;
    };
    $bool = function ($v) {
        return !empty($v) && $v !== '0';
    };
    $arr = function ($v) {
        return is_array($v) ? $v : array();
    };
    // Signalstaerke (SIGLEV) oder null (kein Wert)
    $siglev = function ($v) {
        return is_numeric($v) ? max(0, min(150, (int) round($v))) : null;
    };
    // S-Meter: dB ueber S0 (0-114, S9 = 54) und Anzeige wie "S9+10"
    $smeter = function ($v) use ($str) {
        if (!is_array($v) || !isset($v['db']) || !is_numeric($v['db'])) {
            return null;
        }
        $t = $str($v['text'] ?? '', 10);
        return array('db' => max(0, min(114, round($v['db'], 1))),
            'text' => preg_match('/^S\d(\+\d{1,2})?$/', $t) ? $t : '');
    };

    $st = $arr($in['station'] ?? null);
    $rpt = $arr($in['rpt'] ?? null);
    $tx = $arr($in['tx'] ?? null);
    $sql = $arr($in['sql'] ?? null);
    $refl = $arr($in['refl'] ?? null);
    $tg = $arr($in['tg'] ?? null);
    $sys = $arr($in['sys'] ?? null);

    $out = array(
        'now' => $num($in['now'] ?? 0),
        'station' => array(
            'call' => $str($st['call'] ?? '', 20),
            'qrg' => $str($st['qrg'] ?? ''),
            'loc' => $str($st['loc'] ?? ''),
            'refl' => $str($st['refl'] ?? '', 40),
            'rx' => $str($st['rx'] ?? '', 40),
        ),
        'rpt' => array(
            'on' => $bool($rpt['on'] ?? false),
            'reason' => $str($rpt['reason'] ?? '', 60),
            'since' => $num($rpt['since'] ?? 0),
        ),
        'tx' => array('on' => $bool($tx['on'] ?? false), 'since' => $num($tx['since'] ?? 0),
            'off' => $bool($tx['off'] ?? false)),
        'sql' => array('on' => $bool($sql['on'] ?? false), 'since' => $num($sql['since'] ?? 0),
            'siglev' => $siglev($sql['siglev'] ?? null), 'last' => $siglev($sql['last'] ?? null),
            'last_t' => $num($sql['last_t'] ?? 0),
            's' => $smeter($sql['s'] ?? null), 'last_s' => $smeter($sql['last_s'] ?? null),
            'smeter' => $bool($sql['smeter'] ?? true)),
        'refl' => array('on' => $bool($refl['on'] ?? false)),
        'tg' => array('nr' => $num($tg['nr'] ?? 0), 'text' => $str($tg['text'] ?? '', 60)),
        'talker' => null,
        'last' => null,
        'mowas' => null,
        'sys' => array('text' => $str($sys['text'] ?? '', 200), 'svx_ok' => $bool($sys['svx_ok'] ?? true)),
    );
    if (!empty($in['talker']) && is_array($in['talker'])) {
        $out['talker'] = array(
            'call' => $str($in['talker']['call'] ?? '', 20),
            'tg' => $num($in['talker']['tg'] ?? 0),
        );
    }
    if (!empty($in['last']) && is_array($in['last'])) {
        $out['last'] = array(
            'call' => $str($in['last']['call'] ?? '', 20),
            'tg' => $num($in['last']['tg'] ?? 0),
            't' => $num($in['last']['t'] ?? 0),
        );
    }
    if (!empty($in['mowas']) && is_array($in['mowas'])) {
        $out['mowas'] = array(
            't' => $num($in['mowas']['t'] ?? 0),
            'title' => $str($in['mowas']['title'] ?? '', 200),
        );
    }
    $ctl = svxstatus_ctl_clean($in['ctl'] ?? null);
    if ($ctl) {
        $out['ctl'] = $ctl;
    }
    return $out;
}

/* ------------------------------------------------------------ REST-API */

add_action('rest_api_init', function () {
    register_rest_route('svxstatus/v1', '/status', array(
        array(
            'methods' => 'POST',
            'callback' => 'svxstatus_receive',
            'permission_callback' => 'svxstatus_check_key',
        ),
        array(
            'methods' => 'GET',
            'callback' => 'svxstatus_send',
            'permission_callback' => '__return_true',
        ),
    ));
});

function svxstatus_check_key(WP_REST_Request $req)
{
    $given = (string) $req->get_header('x-relais-key');
    if ($given === '') {
        $json = $req->get_json_params();
        $given = is_array($json) && isset($json['key']) ? (string) $json['key'] : '';
    }
    if ($given !== '' && hash_equals(svxstatus_key(), $given)) {
        return true;
    }
    return new WP_Error('svxstatus_forbidden', 'Falscher Schluessel', array('status' => 403));
}

function svxstatus_receive(WP_REST_Request $req)
{
    if (strlen($req->get_body()) > 8192) {
        return new WP_Error('svxstatus_too_big', 'Zu gross', array('status' => 413));
    }
    $json = $req->get_json_params();
    if (!is_array($json)) {
        return new WP_Error('svxstatus_bad_json', 'Kein JSON', array('status' => 400));
    }
    update_option('svxstatus_data', svxstatus_clean($json), false);
    update_option('svxstatus_received', time(), false);
    return rest_ensure_response(array('ok' => true, 'server_now' => time()));
}

function svxstatus_send()
{
    $data = get_option('svxstatus_data', null);
    if (is_array($data)) {
        unset($data['ctl']);   // nur fuer angemeldete Bediener (control.php)
    }
    $resp = rest_ensure_response(array(
        'data' => $data,
        'received' => (int) get_option('svxstatus_received', 0),
        'server_now' => time(),
        'offline_after' => SVXSTATUS_OFFLINE_AFTER,
    ));
    $resp->header('Cache-Control', 'no-store, no-cache, must-revalidate, max-age=0');
    return $resp;
}

/* ------------------------------------------------------------ Shortcode */

add_action('init', function () {
    $url = plugin_dir_url(__FILE__);
    wp_register_style('svxlink-status', $url . 'assets/status.css', array(), SVXSTATUS_VERSION);
    wp_register_script('svxlink-status', $url . 'assets/status.js', array(), SVXSTATUS_VERSION, true);
    wp_register_script('svxstatus-control', $url . 'assets/control.js', array(), SVXSTATUS_VERSION, true);
    add_shortcode('relais_status', 'svxstatus_shortcode');
});

function svxstatus_shortcode($atts)
{
    $atts = shortcode_atts(array('refresh' => 5, 'app' => 1, 'control' => 1), $atts, 'relais_status');
    $refresh = max(2, min(60, (int) $atts['refresh']));
    wp_enqueue_style('svxlink-status');
    wp_enqueue_script('svxlink-status');
    $url = esc_url(rest_url('svxstatus/v1/status'));
    $ctl = $atts['control'] && $atts['control'] !== '0' ? svxstatus_ctl_html() : '';
    if ($ctl !== '') {
        wp_enqueue_script('svxstatus-control');
    }
    return '<div class="svxlink-status" data-url="' . $url . '" data-refresh="' . $refresh . '">'
        . '<div class="svxstatus-loading">Relais-Status wird geladen &hellip;</div>'
        . '<noscript>Für die Statusanzeige wird JavaScript benötigt.</noscript></div>'
        . $ctl
        . ($atts['app'] && $atts['app'] !== '0'
            ? '<p class="svxstatus-applink"><a href="' . esc_url(svxstatus_app_url()) . '">'
              . 'Diese Anzeige als App aufs Handy &rarr;</a></p>'
            : '');
}

/* ------------------------------------------------------------ Einstellungen */

add_action('admin_menu', function () {
    add_options_page('Relais-Status', 'Relais-Status', 'manage_options', 'svxlink-status', 'svxstatus_admin');
});

function svxstatus_admin()
{
    if (!current_user_can('manage_options')) {
        return;
    }
    if (isset($_POST['svxstatus_new_key']) && check_admin_referer('svxstatus_new_key')) {
        update_option('svxstatus_key', wp_generate_password(40, false, false), false);
        echo '<div class="notice notice-warning"><p>Neuer Schlüssel erzeugt. Bitte auch auf dem Pi in /etc/svxlink/relais-web.conf eintragen.</p></div>';
    }
    svxstatus_ctl_admin_save();
    $received = (int) get_option('svxstatus_received', 0);
    ?>
    <div class="wrap">
        <h1>SvxLink Relais-Status</h1>
        <table class="form-table" role="presentation">
            <tr><th>Anzeige</th>
                <td>Diesen Shortcode auf eine Seite setzen: <code>[relais_status]</code></td></tr>
            <tr><th>App fürs Handy</th>
                <td><a href="<?php echo esc_url(svxstatus_app_url()); ?>" target="_blank"><?php echo esc_html(svxstatus_app_url()); ?></a>
                    <p class="description">Auf dem Handy öffnen. Android: „App installieren“ bzw. „Zum Startbildschirm hinzufügen“,
                    iPhone: Teilen &rarr; „Zum Home-Bildschirm“. Unter dem Shortcode erscheint ein Link dorthin
                    (ausblenden mit <code>[relais_status app="0"]</code>).</p>
                    <?php if (!svxstatus_app_pretty()) : ?>
                    <p class="description"><strong>Hinweis:</strong> Unter Einstellungen &rarr; Permalinks ist „Einfach“ gewählt.
                    Die App funktioniert, aber ohne Offline-Seite. Mit einer anderen Einstellung (z. B. „Beitragsname“)
                    gibt es die kürzere Adresse /<?php echo esc_html(SVXSTATUS_APP_SLUG); ?>/.</p>
                    <?php endif; ?></td></tr>
            <tr><th>Adresse für den Pi</th>
                <td><code><?php echo esc_html(rest_url('svxstatus/v1/status')); ?></code></td></tr>
            <tr><th>Schlüssel für den Pi</th>
                <td><code><?php echo esc_html(svxstatus_key()); ?></code>
                    <p class="description">Gehört in /etc/svxlink/relais-web.conf (KEY=…). Nicht weitergeben.</p></td></tr>
            <tr><th>Letzte Meldung vom Pi</th>
                <td><?php echo $received
                    ? esc_html(wp_date('d.m.Y H:i:s', $received)) . ' (vor ' . esc_html(human_time_diff($received)) . ')'
                    : 'noch keine'; ?></td></tr>
        </table>
        <form method="post">
            <?php wp_nonce_field('svxstatus_new_key'); ?>
            <p><button class="button" name="svxstatus_new_key" value="1"
                onclick="return confirm('Neuen Schlüssel erzeugen? Der Pi kann dann erst wieder senden, wenn der neue Schlüssel dort eingetragen ist.');">
                Neuen Schlüssel erzeugen</button></p>
        </form>
        <?php svxstatus_ctl_admin(); ?>
    </div>
    <?php
}

add_filter('plugin_action_links_' . plugin_basename(__FILE__), function ($links) {
    array_unshift($links, '<a href="' . esc_url(admin_url('options-general.php?page=svxlink-status')) . '">Einstellungen</a>');
    return $links;
});
