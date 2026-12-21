/*! Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de>
 * SPDX-License-Identifier: GPL-2.0-or-later */
/* SvxLink Relais-Status (DF2TH): holt den Zustand per REST und zeichnet die Anzeige */
(function () {
  'use strict';

  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined && text !== null) e.textContent = String(text);
    return e;
  }

  function pad(n) { return (n < 10 ? '0' : '') + n; }

  function hhmm(ts) {
    var d = new Date(ts * 1000);
    return pad(d.getHours()) + ':' + pad(d.getMinutes());
  }

  function ddmm(ts) {
    var d = new Date(ts * 1000);
    return pad(d.getDate()) + '.' + pad(d.getMonth() + 1) + '.';
  }

  function age(ts, now) {
    if (!ts) return '';
    var s = Math.max(0, Math.round(now - ts));
    if (s < 60) return 'seit ' + s + ' s';
    if (s < 3600) return 'seit ' + Math.floor(s / 60) + ' min';
    return 'seit ' + hhmm(ts) + ' Uhr';
  }

  // S-Meter: Skala in dB ueber S0, S9 = 54 dB, Ende S9+60 = 114 dB.
  // Bis S9 weiss, darueber rot; nach dem Durchgang der letzte Wert gedimmt.
  var SM_MAX = 114, SM_S9 = 54;
  var SM_MARKS = [[6, 'S1'], [18, '3'], [30, '5'], [42, '7'], [54, 'S9'],
    [64, '+10'], [74, '+20'], [94, '+40'], [114, '+60']];

  function pct(db) { return (Math.max(0, Math.min(SM_MAX, db)) / SM_MAX * 100) + '%'; }

  function smeter(cur, last) {
    var v = cur || last;
    var m = el('div', 'svxstatus-panel svxstatus-smeter' + (cur ? '' : ' svxstatus-smeter-old'));
    m.appendChild(el('div', 'svxstatus-sm-val', cur ? cur.text : last ? 'zuletzt ' + last.text : 'S-Meter'));
    var scale = el('div', 'svxstatus-sm-scale');
    var bar = el('div', 'svxstatus-sm-bar');
    var red = el('div', 'svxstatus-sm-zone');
    red.style.left = pct(SM_S9);
    bar.appendChild(red);
    if (v && v.db > 0) {
      var w = el('div', 'svxstatus-sm-white');
      w.style.width = pct(Math.min(v.db, SM_S9));
      bar.appendChild(w);
      if (v.db > SM_S9) {
        var r = el('div', 'svxstatus-sm-red');
        r.style.left = pct(SM_S9);
        r.style.width = 'calc(' + pct(v.db) + ' - ' + pct(SM_S9) + ')';
        bar.appendChild(r);
      }
      bar.title = (cur ? '' : 'zuletzt ') + v.text;
    }
    scale.appendChild(bar);
    var ticks = el('div', 'svxstatus-sm-ticks');
    SM_MARKS.forEach(function (mk) {
      var cls = (mk[0] > SM_S9 ? 'svxstatus-sm-over' : '') + (/^(3|7|\+10)$/.test(mk[1]) ? ' svxstatus-sm-minor' : '');
      var t = el('span', cls, mk[1]);
      t.style.left = pct(mk[0]);
      ticks.appendChild(t);
    });
    scale.appendChild(ticks);
    m.appendChild(scale);
    return m;
  }

  function tile(title, state, sub, on, cls) {
    var t = el('div', 'svxstatus-tile' + (on ? ' svxstatus-on svxstatus-' + cls : ''));
    t.appendChild(el('div', 'svxstatus-tile-title', title));
    t.appendChild(el('div', 'svxstatus-tile-state', state));
    t.appendChild(el('div', 'svxstatus-tile-sub', sub || ' '));
    return t;
  }

  function render(box, res, clockOffset) {
    var now = Date.now() / 1000 + clockOffset;
    var d = res.data;
    box.textContent = '';

    if (!d) {
      box.appendChild(el('div', 'svxstatus-loading', 'Noch keine Daten vom Relais empfangen.'));
      return;
    }
    var stale = !res.received || (res.server_now - res.received) > res.offline_after;
    var st = d.station || {};

    var head = el('div', 'svxstatus-head');
    var left = el('div', 'svxstatus-head-left');
    left.appendChild(el('div', 'svxstatus-call', st.call || 'Relais'));
    var info = el('div', 'svxstatus-head-info');
    info.appendChild(el('div', 'svxstatus-qrg', st.qrg || ''));
    info.appendChild(el('div', 'svxstatus-loc', st.loc || ''));
    left.appendChild(info);
    head.appendChild(left);
    var clk = new Date(now * 1000);
    head.appendChild(el('div', 'svxstatus-clock',
      pad(clk.getHours()) + ':' + pad(clk.getMinutes()) + ':' + pad(clk.getSeconds())));
    box.appendChild(head);

    if (stale) {
      var since = res.received ? ' (letzte Meldung ' + ddmm(res.received) + ' ' + hhmm(res.received) + ' Uhr)' : '';
      box.appendChild(el('div', 'svxstatus-alert', 'Keine aktuelle Verbindung zum Relais' + since));
    } else if (d.sys && d.sys.svx_ok === false) {
      box.appendChild(el('div', 'svxstatus-alert', 'SvxLink läuft zur Zeit nicht'));
    }

    var tiles = el('div', 'svxstatus-tiles');
    var r = d.rpt || {}, tx = d.tx || {}, sq = d.sql || {};
    tiles.appendChild(tile('RELAIS', r.on ? 'AUF' : 'ZU',
      r.on ? ((r.reason || '') + '  ' + age(r.since, now)).trim() : (r.reason || ''), r.on, 'green'));
    tiles.appendChild(tx.off ? tile('SENDER', 'ABGESCHALTET', '', true, 'dark') :
      tile('SENDER', tx.on ? 'SENDET' : 'bereit', tx.on ? age(tx.since, now) : '', tx.on, 'red'));
    tiles.appendChild(tile('EMPFANG', sq.on ? 'SIGNAL' : 'frei',
      sq.on && st.rx ? 'Eingabe ' + st.rx : '', sq.on, 'amber'));
    box.appendChild(tiles);
    if (sq.smeter !== false) box.appendChild(smeter(sq.on ? sq.s : null, sq.on ? null : sq.last_s));

    var refl = el('div', 'svxstatus-panel svxstatus-refl');
    var rl = el('div', 'svxstatus-refl-left');
    var conn = el('div', 'svxstatus-conn' + (d.refl && d.refl.on ? '' : ' svxstatus-off'));
    conn.appendChild(el('span', 'svxstatus-dot'));
    conn.appendChild(el('span', '', (st.refl || 'Reflektor') + ' ' +
      (d.refl && d.refl.on ? 'verbunden' : 'GETRENNT')));
    rl.appendChild(conn);
    rl.appendChild(el('div', 'svxstatus-tg', (d.tg && d.tg.text) || '–'));
    refl.appendChild(rl);

    var rr = el('div', 'svxstatus-refl-right');
    if (d.talker && d.talker.call) {
      rr.className += ' svxstatus-talking';
      rr.appendChild(el('div', 'svxstatus-small', 'Aktiv (TG ' + d.talker.tg + ')'));
      rr.appendChild(el('div', 'svxstatus-big', d.talker.call));
    } else {
      rr.appendChild(el('div', 'svxstatus-small svxstatus-dim', 'Zuletzt gehört'));
      if (d.last && d.last.call) {
        rr.appendChild(el('div', 'svxstatus-big', d.last.call));
        rr.appendChild(el('div', 'svxstatus-small svxstatus-dim',
          'TG ' + d.last.tg + ' · ' + hhmm(d.last.t) + ' Uhr'));
      } else {
        rr.appendChild(el('div', 'svxstatus-big svxstatus-dim', '–'));
      }
    }
    refl.appendChild(rr);
    box.appendChild(refl);

    var m = d.mowas;
    var recent = m && m.t && (now - m.t) < 3600;
    var mw = el('div', 'svxstatus-panel svxstatus-mowas' + (recent ? ' svxstatus-mowas-new' : ''));
    if (m && m.t) {
      mw.textContent = 'MoWaS  ' + ddmm(m.t) + ' ' + hhmm(m.t) + ' Uhr' +
        (m.title ? '  –  ' + m.title : '');
    } else {
      mw.textContent = 'MoWaS  keine Aussendung seit dem Start';
    }
    box.appendChild(mw);

    if (d.sys && d.sys.text) {
      box.appendChild(el('div', 'svxstatus-foot', d.sys.text));
    }
  }

  function start(box) {
    var url = box.getAttribute('data-url');
    var refresh = Math.max(2, parseInt(box.getAttribute('data-refresh'), 10) || 5) * 1000;
    var last = null, offset = 0;

    function load() {
      var sep = url.indexOf('?') < 0 ? '?' : '&';
      fetch(url + sep + '_=' + Date.now(), { cache: 'no-store', credentials: 'omit' })
        .then(function (r) { if (!r.ok) throw new Error(r.status); return r.json(); })
        .then(function (res) {
          offset = res.server_now - Date.now() / 1000;
          last = res;
          render(box, last, offset);
        })
        .catch(function () {
          if (!last) {
            box.textContent = '';
            box.appendChild(el('div', 'svxstatus-loading', 'Relais-Status zur Zeit nicht abrufbar.'));
          }
        });
    }

    load();
    setInterval(function () { if (!document.hidden) load(); }, refresh);
    // Uhr und "seit ..." jede Sekunde weiterzaehlen, ohne neu zu laden
    setInterval(function () { if (last && !document.hidden) render(box, last, offset); }, 1000);
  }

  function init() {
    var boxes = document.querySelectorAll('.svxlink-status[data-url]');
    for (var i = 0; i < boxes.length; i++) start(boxes[i]);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init);
  } else {
    init();
  }
})();
