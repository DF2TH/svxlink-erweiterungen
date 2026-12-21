###############################################################################
#
# Statusablage fuer Relais-Display, Webstatus und MoWaS (Hillen-EDV, 1.0)
#
# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Stellt ::svxStatus <schluessel> <wert> bereit. Jeder Wert landet als eigene
# kleine Datei in /dev/shm/svxstatus (RAM, schont die SD-Karte). Die
# Aenderungszeit der Datei ist der Zeitpunkt des Ereignisses.
# Fehler beim Schreiben werden abgefangen - die Anzeige darf SvxLink nie
# stoeren.
#
###############################################################################

if {[info procs ::svxStatus] eq ""} {
  proc ::svxStatus {key value} {
    set dir /dev/shm/svxstatus
    if {[info exists ::svxstatus_dir]} { set dir $::svxstatus_dir }
    if {[catch {
      file mkdir $dir
      set tmp "$dir/.$key.tmp"
      set fh [open $tmp w]
      puts -nonewline $fh $value
      close $fh
      file rename -force $tmp "$dir/$key"
    } err]} {
      printWarning "svxStatus $key: $err"
    }
  }
}
