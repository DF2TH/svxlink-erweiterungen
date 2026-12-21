# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later

# Pruefungen nach der Installation: Relais-Display (wird von installieren.sh geladen)

if ! python3 -c "import PIL, numpy" 2>/dev/null || [[ ! -d /usr/share/fonts/truetype/dejavu ]]; then
  HINWEISE+=("Es fehlen Pakete. Installieren mit: sudo apt install python3-pil python3-numpy fonts-dejavu-core")
fi
[[ -e /dev/fb0 ]] || HINWEISE+=("/dev/fb0 fehlt - ist ein Display angeschlossen und eingerichtet? Siehe Anleitung.")
for g in video tty input; do
  id -nG "$SVXUSER" | grep -qw $g || usermod -aG $g "$SVXUSER"
done
udevadm control --reload-rules 2>/dev/null && udevadm trigger -s backlight 2>/dev/null
if grep -q '^CALLSIGN=DB0XYZ' /etc/svxlink/relais-display.conf 2>/dev/null; then
  HINWEISE+=("In /etc/svxlink/relais-display.conf Rufzeichen, QRG und Standort eintragen.")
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
systemctl enable relais-display.service >/dev/null 2>&1
HINWEISE+=("Danach: sudo systemctl restart svxlink; sudo systemctl restart relais-display")
