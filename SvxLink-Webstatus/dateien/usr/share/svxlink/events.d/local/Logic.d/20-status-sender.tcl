###############################################################################
#
# Statusablage: Sender, Rauschsperre und Signalstaerke melden (Hillen-EDV, 1.1)
#
# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later
#
###############################################################################

namespace eval Logic {

override proc transmit {is_on} {
  ::svxStatus tx $is_on
  $SUPER $is_on
}

override proc squelch_open {rx_id is_open} {
  ::svxStatus sql $is_open
  siglev_squelch $is_open
  $SUPER $rx_id $is_open
}

# Signalstaerke (SIGLEV_DET=NOISE, geeicht mit siglevdetcal) fuer Display und
# Webseite: bei offener Rauschsperre hoechstens einmal je Sekunde "siglev",
# beim Schliessen den Mittelwert des Durchgangs als "siglev_last".
# Werte nach dem Schliessen (nur noch Rauschen) werden nicht beachtet.
variable siglev_offen 0
variable siglev_summe 0
variable siglev_anzahl 0
variable siglev_zeit 0

proc siglev_squelch {is_open} {
  variable siglev_offen
  variable siglev_summe
  variable siglev_anzahl
  if {$is_open} {
    set siglev_summe 0
    set siglev_anzahl 0
  } elseif {$siglev_offen && $siglev_anzahl > 0} {
    ::svxStatus siglev_last [expr {round(double($siglev_summe) / $siglev_anzahl)}]
  }
  set siglev_offen [expr {$is_open ? 1 : 0}]
}

override proc siglev_updated {rx_id siglev} {
  variable siglev_offen
  variable siglev_summe
  variable siglev_anzahl
  variable siglev_zeit
  $SUPER $rx_id $siglev
  if {!$siglev_offen} { return }
  if {[catch {
    set w [expr {round($siglev)}]
    if {$w < 0} { set w 0 }
    if {$w > 120} { set w 120 }
    set siglev_summe [expr {$siglev_summe + $w}]
    incr siglev_anzahl
    set jetzt [clock seconds]
    if {$jetzt != $siglev_zeit} {
      set siglev_zeit $jetzt
      ::svxStatus siglev $w
    }
  } err]} {
    printWarning "Signalstaerke: $err"
  }
}

}
