#!/bin/bash
#
# Installation einer SvxLink-Erweiterung (Hillen-EDV)
#
# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Aufruf im entpackten Paketordner:   sudo bash installieren.sh
#
# - kopiert alles aus dateien/ an dieselbe Stelle im System
# - vorhandene Konfigurationsdateien (/etc/...) werden NIE ueberschrieben;
#   die neue Fassung landet dann daneben als <datei>.neu
# - andere vorhandene Dateien, die sich unterscheiden, werden vorher als
#   <datei>.vor-<datum> gesichert
# - eine schon vorhandene eigene events.d/local/<Name>.tcl wird in den
#   Ordner events.d/local/<Name>.d/ uebernommen, damit sie weiter geladen wird
#
set -u

DIR=$(cd "$(dirname "$0")" && pwd)
SRC="$DIR/dateien"
STAMP=$(date +%Y%m%d-%H%M%S)
SVXUSER=${SVXUSER:-svxlink}
ROOT=${ROOT:-}            # nur fuer Tests: anderes Wurzelverzeichnis
LADER_MARKE="Lader fuer SvxLink-Erweiterungen (Hillen-EDV)"
HINWEISE=()
GEAENDERT=0

[[ $EUID -eq 0 || -n $ROOT ]] || { echo "Bitte mit sudo starten: sudo bash $0"; exit 1; }
[[ -d "$SRC" ]] || { echo "Ordner $SRC fehlt"; exit 1; }
[[ -f "$DIR/paket.txt" ]] && sed -n '1p' "$DIR/paket.txt"
id "$SVXUSER" >/dev/null 2>&1 || { echo "Benutzer $SVXUSER fehlt (SVXUSER=... setzen)"; exit 1; }
[[ -d $ROOT/usr/share/svxlink ]] || { echo "SvxLink ist nicht installiert (/usr/share/svxlink fehlt)"; exit 1; }

sichern() {   # vorhandene, abweichende Datei sichern
  local ziel=$1 neu=$2
  if [[ -e "$ziel" ]] && ! cmp -s "$ziel" "$neu"; then
    cp -a "$ziel" "$ziel.vor-$STAMP"
    echo "  gesichert: $ziel.vor-$STAMP"
  fi
}

while IFS= read -r -d '' f; do
  rel=${f#"$SRC"/}
  ziel="$ROOT/$rel"
  mkdir -p "$(dirname "$ziel")"
  case "$rel" in
    etc/systemd/*)
      sichern "$ziel" "$f"; install -m 644 -o root -g root "$f" "$ziel"
      GEAENDERT=1 ;;
    etc/udev/*)
      sichern "$ziel" "$f"; install -m 644 -o root -g root "$f" "$ziel" ;;
    etc/*)
      # Konfiguration: nie ueberschreiben, Zugriff nur root und SvxLink
      if [[ -e "$ziel" ]]; then
        if ! cmp -s "$ziel" "$f"; then
          install -m 640 -o root -g "$SVXUSER" "$f" "$ziel.neu"
          HINWEISE+=("$ziel ist schon vorhanden und wurde NICHT geaendert. Neue Vorlage: $ziel.neu")
        fi
        continue
      fi
      install -m 640 -o root -g "$SVXUSER" "$f" "$ziel" ;;
    usr/share/svxlink/events.d/local/*/*)
      # Erweiterung in einem .d-Ordner (vor dem Lader-Fall pruefen!)
      sichern "$ziel" "$f"; install -m 644 -o root -g root "$f" "$ziel" ;;
    usr/share/svxlink/events.d/local/*.tcl)
      # Lader: eine vorhandene eigene Datei in den .d-Ordner uebernehmen
      if [[ -e "$ziel" ]] && ! grep -q "$LADER_MARKE" "$ziel"; then
        d="${ziel%.tcl}.d"
        mkdir -p "$d"
        mv "$ziel" "$d/00-vorher-$STAMP.tcl"
        HINWEISE+=("Die bisherige $ziel liegt jetzt in $d/00-vorher-$STAMP.tcl und wird weiter geladen. Bitte pruefen, ob sie Teile enthaelt, die dieses Paket jetzt mitbringt.")
      fi
      install -m 644 -o root -g root "$f" "$ziel" ;;
    usr/local/bin/*)
      sichern "$ziel" "$f"; install -m 755 -o root -g root "$f" "$ziel" ;;
    *)
      sichern "$ziel" "$f"; install -m 644 -o root -g root "$f" "$ziel" ;;
  esac
  echo "  $ziel"
done < <(find "$SRC" -type f -print0 | sort -z)

(( GEAENDERT )) && [[ -z $ROOT ]] && systemctl daemon-reload

# Paketeigene Pruefungen und Hinweise
[[ -f "$DIR/nachher.sh" && -z $ROOT ]] && source "$DIR/nachher.sh"

echo
if (( ${#HINWEISE[@]} )); then
  echo "Bitte beachten:"
  for h in "${HINWEISE[@]}"; do echo " - $h"; done
  echo
fi
echo "Fertig. Weiter mit den Schritten in der Anleitung (PDF)."
