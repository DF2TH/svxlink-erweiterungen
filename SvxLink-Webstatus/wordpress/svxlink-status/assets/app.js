/*! Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de>
 * SPDX-License-Identifier: GPL-2.0-or-later */
/* Relais-App: Service Worker anmelden und Hinweis zum Installieren zeigen */
(function () {
  'use strict';

  var sw = document.body.getAttribute('data-sw');
  if (sw && 'serviceWorker' in navigator) {
    navigator.serviceWorker.register(sw).catch(function () {});
  }

  var standalone = (window.matchMedia && window.matchMedia('(display-mode: standalone)').matches) ||
    window.navigator.standalone === true;
  var box = document.getElementById('svxstatus-install');
  if (standalone || !box) return;

  var KEY = 'svxstatus-install-hidden';
  try { if (localStorage.getItem(KEY)) return; } catch (e) { /* privat */ }

  var txt = box.querySelector('.svxstatus-install-txt');
  var ok = box.querySelector('.svxstatus-install-ok');
  box.querySelector('.svxstatus-install-x').addEventListener('click', function () {
    box.hidden = true;
    try { localStorage.setItem(KEY, '1'); } catch (e) { /* privat */ }
  });

  var ua = navigator.userAgent;
  var ios = /iPhone|iPad|iPod/.test(ua) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  if (ios) {
    txt.textContent = 'Als App: auf „Teilen“ tippen, dann „Zum Home-Bildschirm“.';
    box.hidden = false;
    return;
  }

  // Android/Chrome, Edge: eigener Knopf, sobald der Browser die Installation anbietet
  window.addEventListener('beforeinstallprompt', function (e) {
    e.preventDefault();
    txt.textContent = 'Diese Anzeige als App auf den Startbildschirm legen?';
    ok.hidden = false;
    box.hidden = false;
    ok.onclick = function () {
      e.prompt();
      e.userChoice.then(function () { box.hidden = true; }, function () { box.hidden = true; });
    };
  });
  window.addEventListener('appinstalled', function () { box.hidden = true; });
})();
