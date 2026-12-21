# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later

# Pruefungen nach der Installation: MoWaS (wird von installieren.sh geladen)

fehlt=()
for p in jq wget sox inotifywait python3; do
  command -v $p >/dev/null 2>&1 || fehlt+=("$p")
done
if (( ${#fehlt[@]} )); then
  HINWEISE+=("Es fehlen Programme (${fehlt[*]}). Installieren mit: sudo apt install jq wget sox libsox-fmt-mp3 inotify-tools python3")
fi
if [[ ! -x /opt/piper/piper ]]; then
  HINWEISE+=("Piper ist noch nicht installiert. Im Paketordner ausfuehren: sudo bash install-piper.sh")
fi
CONF_SVX=/etc/svxlink/svxlink.conf
if ! grep -Eq '^[[:space:]]*DTMF_CTRL_PTY=' "$CONF_SVX" 2>/dev/null; then
  HINWEISE+=("In $CONF_SVX bei der Relais-Logik DTMF_CTRL_PTY=/dev/shm/svxDtmfCtrl eintragen (siehe Anleitung).")
fi
if ! grep -Eq '^[[:space:]]*OPEN_ON_DTMF=' "$CONF_SVX" 2>/dev/null; then
  HINWEISE+=("In $CONF_SVX bei der Relais-Logik OPEN_ON_DTMF=6 eintragen, sonst wird das Relais fuer die Meldung nicht geoeffnet.")
fi
mkdir -p /tmp/mowas && chown "$SVXUSER:$SVXUSER" /tmp/mowas && chmod 775 /tmp/mowas
systemctl enable mowas.service >/dev/null 2>&1 \
  && HINWEISE+=("Dienst mowas eingerichtet. Start nach dem SvxLink-Neustart: sudo systemctl restart svxlink; sudo systemctl start mowas")
