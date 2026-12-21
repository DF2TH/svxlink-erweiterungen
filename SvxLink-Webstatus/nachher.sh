# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later

# Pruefungen nach der Installation: Webstatus (wird von installieren.sh geladen)

if ! python3 -c "import PIL" 2>/dev/null; then
  HINWEISE+=("Es fehlt python3-pil. Installieren mit: sudo apt install python3-pil fonts-dejavu-core")
fi
if grep -Eq '^KEY=[[:space:]]*$' /etc/svxlink/relais-web.conf 2>/dev/null; then
  HINWEISE+=("In /etc/svxlink/relais-web.conf URL und KEY aus WordPress eintragen, dann testen: sudo -u $SVXUSER relais-web --once")
fi
if grep -q '^CALLSIGN=DB0XYZ' /etc/svxlink/relais-display.conf 2>/dev/null; then
  HINWEISE+=("In /etc/svxlink/relais-display.conf Rufzeichen, QRG und Standort eintragen (erscheinen auf der Webseite).")
fi
# Merkdatei fuer "Sender aus" und "DTMF gesperrt" (schreiben Display und Webseite)
if [[ ! -e /etc/svxlink/svxlink.d/Sender.conf ]]; then
  mkdir -p /etc/svxlink/svxlink.d
  install -o "$SVXUSER" -g root -m 644 /dev/null /etc/svxlink/svxlink.d/Sender.conf
fi
if ! grep -Eq '^[[:space:]]*COMMAND_PTY=' /etc/svxlink/svxlink.conf 2>/dev/null; then
  HINWEISE+=("Fuer die Bedienung in /etc/svxlink/svxlink.conf bei der Relais-Logik COMMAND_PTY=/dev/shm/svxRepeaterCtrl eintragen (siehe Anleitung).")
fi
if [[ -f /usr/local/bin/json-processor ]] && ! grep -q dtmf_erlaubt /usr/local/bin/json-processor; then
  HINWEISE+=("WICHTIG: Paket SvxLink-MoWaS auf Version 1.1 aktualisieren, sonst blockiert die DTMF-Sperre auch Warnmeldungen.")
fi
systemctl enable relais-web.service >/dev/null 2>&1
HINWEISE+=("Danach: sudo systemctl restart svxlink; sudo systemctl restart relais-web")
