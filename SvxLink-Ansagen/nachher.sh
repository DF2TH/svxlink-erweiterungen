# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later

# Pruefungen nach der Installation: Ansagen (wird von installieren.sh geladen)

SND=/usr/share/svxlink/sounds/de_DE/Default
for f in uhr ein_uhr 59; do
  [[ -e "$SND/$f.wav" ]] || { HINWEISE+=("$SND/$f.wav fehlt - ist das deutsche Sprachpaket installiert (DEFAULT_LANG=de_DE)?"); break; }
done
HINWEISE+=("Namen fuer Sprechgruppen: tg-ansage <Reflektor-Logik> <TG> \"<Name>\" (braucht Piper) oder eigene WAVs, siehe Anleitung.")
HINWEISE+=("Danach: sudo systemctl restart svxlink")
