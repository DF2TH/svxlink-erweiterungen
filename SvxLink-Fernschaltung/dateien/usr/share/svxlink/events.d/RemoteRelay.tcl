###############################################################################
#
# RemoteRelay module event handlers fuer SvxLink 26.05 - Hillen-EDV, Version 1.0
#
# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Aktivieren/Deaktivieren, Hilfe, Timeout und "unbekannter Befehl" kommen
# aus Module.tcl. Gesprochen wird RemoteRelay/name.wav.
#
###############################################################################

namespace eval RemoteRelay {

# Load Module core handlers
sourceTclWithOverrides "Module.tcl"
mixin Module


#
# Ansage nach dem Schalten eines Relais
#   relay - 1..4 (K1..K4)
#   state - on, off oder pulse
#
proc relay_state {relay state} {
  playMsg "relay${relay}${state}"
  playSilence 200
}


#
# PIN-Abfrage
#
proc pin_prompt {} {
  playSilence 200
  playMsg "pin_prompt"
  playSilence 200
}

proc pin_ok {} {
  playMsg "pin_ok"
  playSilence 200
}

proc pin_wrong {} {
  playMsg "pin_wrong"
  playSilence 200
}

proc pin_locked {} {
  playMsg "pin_locked"
  playSilence 200
}


# end of namespace
}


#
# This file has not been truncated
#
