###############################################################################
#
# MoWaS-Warnmeldungen aussenden (DF2TH, 1.0)
#
# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de>
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Grundlage: Dateien und Einstellungen des DARC e.V., Referat Notfunk
# (MoWaS-Anbindung fuer SvxLink). Hier ueberarbeitet und erweitert.
# Die Rechte an den urspruenglichen Teilen liegen beim DARC e.V. Danke!
#
# json-processor schreibt  <oeffnen>163912174<zeitstempel>#  in die DTMF-PTY
# (DTMF_CTRL_PTY). Die erste Ziffer oeffnet das Relais (OPEN_ON_DTMF). War
# das Relais schon offen, kommt sie mit an, sonst nicht - beides wird erkannt.
#
# Abgespielt wird /tmp/mowas/<zeitstempel>.wav (16 kHz, mono, 16 bit).
#
###############################################################################

namespace eval Logic {

override proc dtmf_cmd_received {cmd} {
  if {[regexp {^[0-9]?163912174(\d+)$} $cmd -> stamp]} {
    set wav "/tmp/mowas/$stamp.wav"
    if {[file readable $wav]} {
      printInfo "MoWaS: Sende $wav"
      if {[info procs ::svxStatus] ne ""} { ::svxStatus mowas $stamp }
      playSilence 500
      playFile $wav
      playSilence 500
    } else {
      printWarning "MoWaS: $wav nicht gefunden"
    }
    return 1
  }

  # Alle anderen Befehle normal weiterverarbeiten
  return [$SUPER $cmd]
}

}
