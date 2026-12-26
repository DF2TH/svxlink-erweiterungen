/*! Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de>
 * SPDX-License-Identifier: GPL-2.0-or-later */
/* SvxLink Relais-Status (DF2TH): Bedienung nach Anmeldung mit Passwort */
(function () {
  'use strict';

  var KEY = 'svxstatus-ctl-token';
  var POLL = 3000;         // ms zwischen zwei Abfragen, solange angemeldet
  var WAIT = 40;           // s bis zur Meldung "keine Bestaetigung"
  var WAIT_PARROT = 90;    // der Papagei spielt erst zu Ende, bevor er ausgeht

  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text) e.textContent = text;
    return e;
  }

  function start(box) {
    var api = box.getAttribute('data-api');
    var token = null, state = null, open = false, last = '';
    var wait = null;       // {id, a, v, t} - Befehl unterwegs
    var msg = '', bad = false;
    // Anzeige und Ansage-Formular getrennt: das Formular wird nie neu gezeichnet,
    // sonst ginge beim Tippen der Text verloren
    var main = el('div'), say_ = null;
    box.appendChild(main);
    try { token = sessionStorage.getItem(KEY); } catch (e) { /* privat */ }

    function keep(t) {
      token = t;
      try {
        if (t) sessionStorage.setItem(KEY, t); else sessionStorage.removeItem(KEY);
      } catch (e) { /* privat */ }
    }

    function say(text, isBad) { msg = text || ''; bad = !!isBad; }

    function call(path, body) {
      return fetch(api + path, {
        method: 'POST', cache: 'no-store', credentials: 'omit',
        headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body)
      }).catch(function () {
        throw new Error('Keine Verbindung zur Webseite.');
      }).then(function (r) {
        return r.json().catch(function () { return {}; }).then(function (j) {
          if (r.ok) return j;
          var e = new Error(j.message || 'Fehler ' + r.status);
          e.status = r.status;
          throw e;
        });
      });
    }

    function failed(e) {
      if (e.status === 401) { keep(null); state = null; wait = null; open = true; }
      say(e.message, true);
      last = '';           // auch bei gleichem Text neu zeichnen
      draw();
    }

    function matches() {
      if (!state || !state.ctl) return false;
      if (wait.a === 'say' || wait.a === 'say_del') return true;
      if (wait.a === 'tg') return state.tg === wait.v;
      if (wait.a === 'parrot') return state.ctl.parrot === (wait.v === 1);
      return (wait.a === 'tx' ? state.ctl.tx : state.ctl.dtmf_lock) === (wait.v === 1);
    }

    function update(s) {
      state = s;
      if (!wait) {
        if (msg === 'Keine Verbindung zur Webseite.') say('');
        return;
      }
      var res = (s.results || []).filter(function (r) { return r.id === wait.id; })[0];
      if (res && !res.ok) {
        say(res.msg || 'Nicht ausgeführt.', true); wait = null;
      } else if (res && matches()) {
        say(res.msg || 'Ausgeführt.');
        if (wait.done) wait.done();
        wait = null;
      } else if (Date.now() / 1000 - wait.t > (wait.a === 'parrot' ? WAIT_PARROT : WAIT)) {
        say(res ? 'Übergeben, aber noch nicht bestätigt. Bitte die Anzeige prüfen.'
                : 'Keine Bestätigung vom Relais.', true);
        wait = null;
      }
    }

    function poll() {
      if (!token || document.hidden) return;
      var mine = token;
      call('control', { token: mine }).then(function (s) {
        if (token === mine) { update(s); draw(); }
      }).catch(function (e) { if (token === mine) failed(e); });
    }

    function run(a, v, question, done) {
      if (wait || !token) return;
      if (question && !window.confirm(question)) return;
      wait = { id: '', a: a, v: v, t: Date.now() / 1000, done: done };
      say('Wird ausgeführt …');
      draw();
      call('control', { token: token, a: a, v: v }).then(function (s) {
        if (wait) wait.id = s.id;
        update(s);
        draw();
      }).catch(function (e) { wait = null; failed(e); });
    }

    function button(label, sub, cls, off, fn) {
      var b = el('button', 'svxstatus-ctl-btn ' + (cls || ''));
      b.type = 'button';
      b.disabled = !!off;
      b.appendChild(el('span', 'svxstatus-ctl-l', label));
      b.appendChild(el('span', 'svxstatus-ctl-s', sub));
      b.addEventListener('click', fn);
      return b;
    }

    function note(text, isBad) {
      var n = el('div', 'svxstatus-ctl-msg' + (isBad ? ' svxstatus-ctl-bad' : ''), text);
      n.setAttribute('role', 'status');
      return n;
    }

    function field(label, inp) {
      var l = el('label', '', label);
      l.appendChild(inp);
      return l;
    }

    function buildSay() {
      var wrap = el('details', 'svxstatus-ctl-say');
      wrap.appendChild(el('summary', '', 'Textansage senden'));
      var f = el('form');
      var text = el('textarea');
      text.rows = 5; text.maxLength = 800; text.required = true;
      f.appendChild(field('Text (das Rufzeichen wird automatisch vorangestellt)', text));
      var cnt = el('div', 'svxstatus-ctl-s');
      var count = function () { cnt.textContent = text.value.length + ' von 800 Zeichen'; };
      text.addEventListener('input', count);
      f.appendChild(cnt);
      var file = el('input');
      file.type = 'file'; file.accept = '.txt,text/plain';
      file.addEventListener('change', function () {
        var x = file.files[0];
        if (!x) return;
        x.arrayBuffer().then(function (b) {
          var t;
          try { t = new TextDecoder('utf-8', { fatal: true }).decode(b); }
          catch (e) { t = new TextDecoder('windows-1252').decode(b); }
          text.value = t.trim().slice(0, 800);
          count();
          file.value = '';
        });
      });
      f.appendChild(field('oder aus einer Textdatei laden', file));
      var ident = el('input');
      ident.type = 'checkbox';
      var il = el('label', 'svxstatus-ctl-check');
      il.appendChild(ident);
      il.appendChild(el('span', '', 'Jede Stunde mit der langen Kennung mitsenden'));
      f.appendChild(il);
      var row = el('div', 'svxstatus-ctl-row');
      var times = el('input');
      times.type = 'text'; times.placeholder = 'z. B. 12:00, 18:30'; times.maxLength = 60;
      var tl = field('Täglich um (leer = einmal, sobald das Relais frei ist)', times);
      row.appendChild(tl);
      var until = el('input');
      until.type = 'date';
      var ul = field('Letzter Tag', until);
      row.appendChild(ul);
      var mode = function () {
        tl.hidden = ident.checked;
        ul.firstChild.nodeValue = ident.checked
          ? 'Letzter Tag (leer = bis du sie löschst)' : 'Letzter Tag (leer = 14 Tage)';
      };
      ident.addEventListener('change', mode);
      mode();
      f.appendChild(row);
      var ok = el('button', 'svxstatus-ctl-ok', 'Ansage übergeben');
      ok.type = 'submit';
      f.appendChild(ok);
      f.addEventListener('submit', function (ev) {
        ev.preventDefault();
        if (until.value && !ident.checked && !times.value.trim()) {
          say('Zum letzten Tag gehört auch mindestens eine Uhrzeit.', true);
          draw();
          return;
        }
        var d = until.value.split('-');
        run('say', { text: text.value, times: ident.checked ? '' : times.value, ident: ident.checked,
          until: d.length === 3 ? d[2] + '.' + d[1] + '.' + d[0] : '' },
          ident.checked ? 'Diese Ansage jede Stunde mit der langen Kennung senden?'
            : 'Diese Ansage über das Relais senden?', function () {
            ident.checked = false; mode();
            text.value = times.value = until.value = '';
            count();
          });
      });
      count();
      wrap.appendChild(f);
      var list = el('div', 'svxstatus-ctl-list');
      wrap.appendChild(list);
      return { wrap: wrap, ok: ok, list: list };
    }

    function drawSay() {
      var c = token && state && state.ctl;
      var show = c && c.allow.indexOf('ansage') >= 0;
      if (!show) {
        // nach dem Abmelden auch den Entwurf entfernen
        if (say_ && !token) { box.removeChild(say_.wrap); say_ = null; }
        return;
      }
      if (!say_) { say_ = buildSay(); box.appendChild(say_.wrap); }
      var dis = !state.fresh || !state.pi || !!wait;
      say_.ok.disabled = dis;
      say_.list.textContent = '';
      (c.say || []).forEach(function (x) {
        var r = el('div', 'svxstatus-ctl-item');
        var t = el('div');
        t.appendChild(el('div', '', x.text + (x.text.length >= 80 ? ' …' : '')));
        t.appendChild(el('div', 'svxstatus-ctl-s', x.plan));
        r.appendChild(t);
        var b = el('button', 'svxstatus-ctl-x', 'Löschen');
        b.type = 'button';
        b.disabled = dis;
        b.addEventListener('click', function () { run('say_del', x.id, 'Diese Ansage löschen?'); });
        r.appendChild(b);
        say_.list.appendChild(r);
      });
    }

    function drawLogin() {
      if (!open) {
        var b = el('button', 'svxstatus-ctl-open', 'Bedienen');
        b.type = 'button';
        b.addEventListener('click', function () { open = true; say(''); draw(); });
        main.appendChild(b);
        return;
      }
      var f = el('form', 'svxstatus-ctl-login');
      var lab = el('label', '', 'Bedien-Passwort');
      var inp = el('input');
      inp.type = 'password';
      inp.autocomplete = 'current-password';
      inp.required = true;
      lab.appendChild(inp);
      f.appendChild(lab);
      var ok = el('button', 'svxstatus-ctl-ok', 'Anmelden');
      ok.type = 'submit';
      f.appendChild(ok);
      var x = el('button', 'svxstatus-ctl-x', 'Abbrechen');
      x.type = 'button';
      x.addEventListener('click', function () { open = false; say(''); draw(); });
      f.appendChild(x);
      f.addEventListener('submit', function (ev) {
        ev.preventDefault();
        ok.disabled = true;
        call('login', { password: inp.value }).then(function (s) {
          keep(s.token);
          delete s.token;
          say('');
          update(s);
          draw();
        }).catch(failed);
      });
      main.appendChild(f);
      main.appendChild(note(msg, bad));
      inp.focus();
    }

    function drawPanel() {
      var head = el('div', 'svxstatus-ctl-head');
      head.appendChild(el('strong', '', 'Bedienung'));
      var out = el('button', 'svxstatus-ctl-x', 'Abmelden');
      out.type = 'button';
      out.addEventListener('click', function () {
        call('logout', { token: token }).catch(function () {});
        keep(null); state = null; wait = null; open = false; say(''); draw();
      });
      head.appendChild(out);
      main.appendChild(head);

      if (!state) {
        main.appendChild(note(msg || 'Verbindung wird aufgebaut …', bad));
        return;
      }
      var c = state.ctl;
      if (!c) {
        main.appendChild(note('Am Relais ist die Bedienung über die Webseite nicht freigegeben.', true));
        return;
      }
      var up = state.fresh && state.pi;
      var dis = !up || !!wait;
      var has = function (w) { return c.allow.indexOf(w) >= 0; };
      var grid = el('div', 'svxstatus-ctl-grid');
      if (has('tg') && typeof c.parrot === 'boolean') grid.appendChild(button(
        c.parrot_label || 'Papagei', c.parrot ? 'ausschalten' : 'Sprechprobe',
        c.parrot ? 'svxstatus-ctl-go' : '', dis || !c.tx,
        function () { run('parrot', c.parrot ? 0 : 1); }));
      if (has('tg')) c.btn.forEach(function (b) {
        var act = state.tg === b.nr;
        grid.appendChild(button(b.label, act ? 'gewählt' : 'wählen',
          act ? 'svxstatus-ctl-act' : '', dis || !c.tx, function () { run('tg', b.nr); }));
      });
      if (has('dtmf')) grid.appendChild(button(
        c.dtmf_lock ? 'DTMF gesperrt' : 'DTMF frei',
        c.dtmf_lock ? 'wieder freigeben' : 'über Funk sperren',
        c.dtmf_lock ? 'svxstatus-ctl-warn' : '', dis,
        function () { run('dtmf_lock', c.dtmf_lock ? 0 : 1); }));
      if (has(c.tx ? 'txoff' : 'txon')) grid.appendChild(button(
        c.tx ? 'Sender aus' : 'Sender ein',
        c.tx ? 'abschalten' : 'wieder einschalten',
        c.tx ? 'svxstatus-ctl-danger' : 'svxstatus-ctl-go', dis,
        function () {
          run('tx', c.tx ? 0 : 1, c.tx ?
            'Sender abschalten? Das Relais sendet dann nicht mehr, auch keine Kennung und keine MoWaS-Warnungen.' :
            'Sender einschalten? Arbeitet wirklich niemand an Antenne oder Kabel?');
        }));
      main.appendChild(grid);
      main.appendChild(up ? note(msg, bad) : note(state.fresh ?
        'Warte auf das Relais …' : 'Das Relais ist zur Zeit nicht erreichbar.', true));
    }

    function draw() {
      // Nur bei Aenderung neu zeichnen, sonst ginge ein Klick oder der Fokus verloren
      var sig = JSON.stringify([!!token, open, state, wait, msg, bad]);
      if (sig === last) return;
      last = sig;
      main.textContent = '';
      if (token) drawPanel(); else drawLogin();
      drawSay();
    }

    draw();
    poll();
    setInterval(poll, POLL);
    document.addEventListener('visibilitychange', poll);
  }

  function init() {
    var b = document.querySelectorAll('.svxstatus-ctl[data-api]');
    for (var i = 0; i < b.length; i++) start(b[i]);
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init);
  else init();
})();
