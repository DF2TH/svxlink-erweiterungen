# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later

# Pruefungen nach der Installation: Fernschaltung (wird von installieren.sh geladen)

if ! command -v pinctrl >/dev/null 2>&1; then
  HINWEISE+=("pinctrl fehlt. Es gehoert zu Raspberry Pi OS ab Bookworm (Paket raspi-utils). Ohne pinctrl kann nicht geschaltet werden.")
fi
if getent group gpio >/dev/null && ! id -nG "$SVXUSER" | grep -qw gpio; then
  usermod -aG gpio "$SVXUSER"
  HINWEISE+=("Benutzer $SVXUSER wurde in die Gruppe gpio aufgenommen (noetig fuer pinctrl).")
fi
if ! grep -Eq '^[[:space:]]*MODULES=.*ModuleRemoteRelay' /etc/svxlink/svxlink.conf 2>/dev/null; then
  HINWEISE+=("In /etc/svxlink/svxlink.conf bei der Relais-Logik ModuleRemoteRelay in die Zeile MODULES= aufnehmen (siehe Anleitung).")
fi
if grep -Eq '^ACCESS_PIN=[[:space:]]*$' /etc/svxlink/svxlink.d/ModuleRemoteRelay.conf 2>/dev/null; then
  HINWEISE+=("In /etc/svxlink/svxlink.d/ModuleRemoteRelay.conf ist noch keine PIN gesetzt (ACCESS_PIN=). Ohne PIN kann jeder schalten!")
fi
HINWEISE+=("Danach SvxLink neu starten: sudo systemctl restart svxlink")
