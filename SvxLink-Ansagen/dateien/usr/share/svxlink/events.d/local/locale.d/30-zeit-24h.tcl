###############################################################################
#
# Zeitansage im 24-Stunden-Format auf Deutsch (Hillen-EDV, 1.0)
#
# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Ersetzt playTime aus events.d/locale.tcl. Diese Datei wird ueber
# events.d/local/locale.tcl nach dem Original geladen und bei
# SvxLink-Updates nicht ueberschrieben.
#
# Beispiele:
#   15:00  -> "fuenfzehn Uhr"
#   15:30  -> "fuenfzehn Uhr dreissig"
#    9:05  -> "neun Uhr fuenf"
#    1:00  -> "ein Uhr"
#    0:15  -> "null Uhr fuenfzehn"
#
# Benutzte Sounddateien (Teil des deutschen Sprachpakets):
#   0.wav ... 59.wav, uhr.wav, ein_uhr.wav
#
###############################################################################

proc playTime {hour minute} {
  # Leerzeichen und fuehrende Nullen entfernen, Bereich pruefen
  if {[scan $hour "%d" hour] != 1 || $hour < 0 || $hour > 23} {
    error "playTime: Non digit hour or value out of range: $hour"
  }
  if {[scan $minute "%d" minute] != 1 || $minute < 0 || $minute > 59} {
    error "playTime: Non digit minute or value out of range: $minute"
  }

  # Stunde + "Uhr" ("ein Uhr" statt "eins Uhr")
  if {$hour == 1} {
    playMsg "Default" "ein_uhr"
  } else {
    playMsg "Default" $hour
    playMsg "Default" "uhr"
  }

  # Minuten nur ansagen, wenn nicht volle Stunde
  if {$minute != 0} {
    playMsg "Default" $minute
  }

  playSilence 100
}


#
# This file has not been truncated
#
