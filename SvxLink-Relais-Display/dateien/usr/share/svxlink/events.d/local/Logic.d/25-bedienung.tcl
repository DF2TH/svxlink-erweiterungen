###############################################################################
#
# Bedienung ueber Display und Webseite: Sender, DTMF-Sperre (Hillen-EDV, 1.0)
#
# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later
#
###############################################################################

namespace eval Logic {

# Sender ab-/eingeschaltet (Display oder Webseite)
override proc logic_online {online} {
  ::svxStatus online $online
  $SUPER $online
}

# DTMF ueber den Empfaenger sperren (Knopf auf dem Display oder
# Webseite, Schalter: DTMF_RX_LOCK der Relais-Logik, siehe svxlink.d/Sender.conf).
#
# Auch MoWaS, Display und Webseite steuern SvxLink mit DTMF (DTMF_CTRL_PTY). Ihre
# Ziffern kommen hier genauso an wie die vom Empfaenger. Deshalb kuendigen sie
# die Folge vorher ueber COMMAND_PTY an:  EVENT dtmf_erlaubt D0#
# Bei gesperrtem DTMF kommt nur eine angekuendigte Folge durch, alles andere
# wird verworfen.
proc dtmf_erlaubt {folge} {
  if {![info exists ::svxdtmf_erlaubt]} { set ::svxdtmf_erlaubt {} }
  lappend ::svxdtmf_erlaubt [list [expr {[clock seconds] + 10}] $folge]
}

proc dtmf_ist_angekuendigt {digit} {
  if {![info exists ::svxdtmf_erlaubt]} { return 0 }
  set now [clock seconds]
  set neu {}
  set ok 0
  foreach e $::svxdtmf_erlaubt {
    lassign $e bis folge
    if {$bis < $now} { continue }
    if {!$ok && [string index $folge 0] eq $digit} {
      set ok 1
      set folge [string range $folge 1 end]
      # angefangene Folge nach vorn, damit sie zusammen bleibt
      if {$folge ne ""} { set neu [linsert $neu 0 [list $bis $folge]] }
    } else {
      lappend neu $e
    }
  }
  set ::svxdtmf_erlaubt $neu
  return $ok
}

override proc dtmf_digit_received {digit duration} {
  if {[getConfigValue ${::logic_name} DTMF_RX_LOCK 0] eq "1"} {
    # Interne Ziffern haben immer genau 100 ms
    if {$duration != 100 || ![dtmf_ist_angekuendigt $digit]} {
      ::svxStatus dtmf_blocked 1
      return 1
    }
  }
  return [$SUPER $digit $duration]
}

override proc config_updated {tag value} {
  if {$tag eq "CFG_DTMF_RX_LOCK"} {
    printInfo "DTMF ueber den Empfaenger: [expr {$value eq "1" ? "GESPERRT" : "frei"}]"
    ::svxStatus dtmf_lock $value
  }
  $SUPER $tag $value
}

}
