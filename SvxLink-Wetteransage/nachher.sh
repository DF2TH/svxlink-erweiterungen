# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later

# Pruefungen nach der Installation: Wetteransage (wird von installieren.sh geladen)

command -v sox >/dev/null 2>&1 || HINWEISE+=("Es fehlt sox. Installieren mit: sudo apt install sox")
if ! python3 -c "import PIL" 2>/dev/null; then
  HINWEISE+=("Es fehlt python3-pil. Installieren mit: sudo apt install python3-pil fonts-dejavu-core")
fi
if [[ ! -x /opt/piper/piper ]]; then
  HINWEISE+=("Piper ist noch nicht installiert. Im Paketordner ausfuehren: sudo bash install-piper.sh")
fi
if grep -q '^CALLSIGN=DB0XYZ' /etc/svxlink/relais-display.conf 2>/dev/null; then
  HINWEISE+=("In /etc/svxlink/relais-display.conf das Rufzeichen eintragen (es wird angesagt).")
fi
if ! grep -Eq '^[[:space:]]*COMMAND_PTY=' /etc/svxlink/svxlink.conf 2>/dev/null; then
  HINWEISE+=("In /etc/svxlink/svxlink.conf bei der Relais-Logik COMMAND_PTY=/dev/shm/svxRepeaterCtrl eintragen (siehe Anleitung).")
fi
if ! grep -Eq '^[[:space:]]*WETTER_LAT=[0-9-]' /etc/svxlink/relais-ansage.conf 2>/dev/null; then
  HINWEISE+=("In /etc/svxlink/relais-ansage.conf WETTER=1, WETTER_ORT, WETTER_LAT und WETTER_LON eintragen (siehe Anleitung).")
fi
if ! grep -Eq '^[[:space:]]*LONG_IDENT_INTERVAL=60' /etc/svxlink/svxlink.conf 2>/dev/null; then
  HINWEISE+=("Das Wetter kommt mit der langen Kennung: in der Relais-Logik LONG_IDENT_INTERVAL=60 pruefen.")
fi
install -d -o "$SVXUSER" -g "$SVXUSER" -m 2775 /srv/ansagen
systemctl enable relais-ansage.service >/dev/null 2>&1
HINWEISE+=("Danach: sudo systemctl restart svxlink; sudo systemctl restart relais-ansage")
