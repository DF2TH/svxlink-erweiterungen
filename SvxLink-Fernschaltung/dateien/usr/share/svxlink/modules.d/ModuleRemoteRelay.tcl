###############################################################################
#
# RemoteRelay module fuer SvxLink 26.05 - DF2TH, Version 1.0
#
# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de>
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Grundlage ist das Modul "Module-Remote-Relay" von Juan, F8ASB:
#   https://github.com/F8ASB/Module-Remote-Relay
# Fuer SvxLink 26.05 neu geschrieben und erweitert (PIN-Schutz, Impulse,
# Status). Danke an F8ASB!
#
# Schaltet 4 Relais an GPIO-Ausgaengen des Raspberry Pi. Geschaltet wird mit
# "pinctrl" (Raspberry Pi OS ab Bookworm), nicht mehr mit dem WiringPi-Befehl
# "gpio".
#
# GPIOs, Schaltpegel und Impulsdauer stehen in ModuleRemoteRelay.conf:
#   RELAY_GPIOS=20,21,22,23   BCM-Nummern von K1..K4
#   RELAY_ACTIVE_LOW=0        1 = Relaiskarte schaltet bei LOW (viele Karten)
#   PULSE_MS=100              Dauer des Impulses
#
# Aktivieren:  7#   (ID in ModuleRemoteRelay.conf)
# PIN:         Ist ACCESS_PIN in ModuleRemoteRelay.conf gesetzt, wird nach dem
#              Aktivieren zuerst die PIN verlangt:  <pin>#
#              Nach ACCESS_ATTEMPTS_ALLOWED Fehlversuchen wird das Modul
#              beendet und fuer LOCKOUT_TIME Sekunden gesperrt.
#              Ohne ACCESS_PIN arbeitet das Modul ohne PIN-Abfrage.
# Befehle:     2<relais><aktion>#
#                relais: 0 = K1, 1 = K2, 2 = K3, 3 = K4
#                aktion: 0 = AUS, 1 = EIN, 2 = Impuls (PULSE_MS)
#              Beispiele: 201# K1 ein, 200# K1 aus, 232# K4 Impuls
#              0#  Hilfe,   #  Modul verlassen
#
###############################################################################

namespace eval RemoteRelay {

# Source base functionality for a TCL module
sourceTclWithOverrides "TclModule.tcl"

# GPIO-Nummern (BCM) der Relais K1..K4, Schaltpegel, Impulsdauer in ms
variable relay_gpio {20 21 22 23}
variable active_low 0
variable pulse_ms 100
if {[info exists CFG_RELAY_GPIOS]} {
  set gpios {}
  foreach g [split $CFG_RELAY_GPIOS ", "] {
    if {$g ne ""} { lappend gpios $g }
  }
  if {[llength $gpios] == 4} {
    set relay_gpio $gpios
  } else {
    printInfo "*** WARNUNG: RELAY_GPIOS braucht genau 4 Eintraege, nehme $relay_gpio"
  }
}
if {[info exists CFG_RELAY_ACTIVE_LOW]} { set active_low $CFG_RELAY_ACTIVE_LOW }
if {[info exists CFG_PULSE_MS]} { set pulse_ms $CFG_PULSE_MS }

# PIN-Einstellungen aus ModuleRemoteRelay.conf (mit Vorgabewerten)
variable access_pin ""
variable attempts_allowed 3
variable lockout_time 600
if {[info exists CFG_ACCESS_PIN]} { set access_pin $CFG_ACCESS_PIN }
if {[info exists CFG_ACCESS_ATTEMPTS_ALLOWED]} {
  set attempts_allowed $CFG_ACCESS_ATTEMPTS_ALLOWED
}
if {[info exists CFG_LOCKOUT_TIME]} { set lockout_time $CFG_LOCKOUT_TIME }

# Zustand: "pin" = wartet auf PIN, "ready" = Befehle erlaubt,
#          "locked" = nach zu vielen Fehlversuchen gesperrt
variable state "ready"
variable failed_attempts 0
variable locked_until 0


#
# Zustand fuer das Relais-Display (Paket "Relais-Display") ablegen.
# Ohne Display schadet das nicht: es sind nur kleine Dateien im RAM.
# Die PIN selbst wird nie geschrieben.
#
proc rrStatus {key value} {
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
    printInfo "*** WARNUNG: Status $key: $err"
  }
}

rrStatus rr_state off
rrStatus rr_fail 0
rrStatus rr_locked_until 0


#
# GPIO als Ausgang setzen und auf 1 (EIN) oder 0 (AUS) schalten
#
proc setGpio {gpio value} {
  variable active_low
  if {$active_low} { set value [expr {!$value}] }
  set level [expr {$value ? "dh" : "dl"}]
  if {[catch {exec pinctrl set $gpio op $level} err]} {
    printInfo "*** FEHLER: pinctrl set $gpio op $level: $err"
    return 0
  }
  return 1
}


#
# Executed when this module is being activated
#
proc activateInit {} {
  variable access_pin
  variable state
  variable failed_attempts
  variable locked_until

  # Fehlversuche werden NICHT zurueckgesetzt: sonst gaebe es durch erneutes
  # Aktivieren beliebig viele Versuche
  if {$access_pin == ""} {
    set state "ready"
    rrStatus rr_state ready
    return
  }

  set now [clock seconds]
  if {$now < $locked_until} {
    # Gesperrt: Modul bleibt aktiv, nimmt aber nichts an (endet mit # oder Timeout)
    printInfo "Modul gesperrt, noch [expr {$locked_until - $now}] s"
    set state "locked"
    rrStatus rr_state locked
    processEvent "pin_locked"
    return
  }

  set state "pin"
  rrStatus rr_state pin
  processEvent "pin_prompt"
}


#
# Executed when this module is being deactivated.
#
proc deactivateCleanup {} {
  variable state
  variable access_pin
  set state [expr {$access_pin == "" ? "ready" : "pin"}]
  rrStatus rr_state off
}


#
# PIN-Eingabe pruefen
#
proc checkPin {cmd} {
  variable access_pin
  variable attempts_allowed
  variable lockout_time
  variable state
  variable failed_attempts
  variable locked_until

  if {$cmd == ""} {
    deactivateModule
    return
  }
  if {$cmd eq $access_pin} {
    printInfo "PIN korrekt, Relais-Befehle freigegeben"
    set state "ready"
    set failed_attempts 0
    rrStatus rr_fail 0
    rrStatus rr_state ready
    processEvent "pin_ok"
    return
  }

  incr failed_attempts
  # Die eingegebene PIN wird bewusst nicht ins Log geschrieben
  printInfo "Falsche PIN (Versuch $failed_attempts von $attempts_allowed)"
  rrStatus rr_fail $failed_attempts
  if {$failed_attempts >= $attempts_allowed} {
    set locked_until [expr {[clock seconds] + $lockout_time}]
    set failed_attempts 0
    rrStatus rr_fail 0
    rrStatus rr_locked_until $locked_until
    printInfo "Zu viele Fehlversuche, Modul fuer $lockout_time s gesperrt"
    processEvent "pin_locked"
    deactivateModule
  } else {
    processEvent "pin_wrong"
  }
}


#
# Executed when a DTMF command is received
#
proc dtmfCmdReceived {cmd} {
  variable relay_gpio
  variable pulse_ms
  variable state

  if {$state == "locked"} {
    if {$cmd == ""} { deactivateModule } else { processEvent "pin_locked" }
    return
  }
  if {$state == "pin"} {
    checkPin $cmd
    return
  }

  if {$cmd == "0"} {
    processEvent "play_help"
  } elseif {$cmd == ""} {
    deactivateModule
  } elseif {[regexp {^2([0-3])([0-2])$} $cmd -> idx action]} {
    set gpio  [lindex $relay_gpio $idx]
    set relay [expr {$idx + 1}]
    switch $action {
      0 {
        printInfo "Relais K$relay AUS (GPIO $gpio)"
        if {[setGpio $gpio 0]} {
          rrStatus rr_last "$relay off"
          processEvent "relay_state $relay off"
        }
      }
      1 {
        printInfo "Relais K$relay EIN (GPIO $gpio)"
        if {[setGpio $gpio 1]} {
          rrStatus rr_last "$relay on"
          processEvent "relay_state $relay on"
        }
      }
      2 {
        printInfo "Relais K$relay IMPULS $pulse_ms ms (GPIO $gpio)"
        if {[setGpio $gpio 1]} {
          after $pulse_ms
          setGpio $gpio 0
          rrStatus rr_last "$relay pulse"
          processEvent "relay_state $relay pulse"
        }
      }
    }
  } else {
    processEvent "unknown_command $cmd"
  }
}


#
# Executed when a DTMF command is received in idle mode. That is, a command is
# received when this module has not been activated first.
#
proc dtmfCmdReceivedWhenIdle {cmd} {
  processEvent "unknown_command $cmd"
}


# end of namespace
}


#
# This file has not been truncated
#
