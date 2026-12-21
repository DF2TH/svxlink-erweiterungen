###############################################################################
#
# Textansagen senden (relais-ansage), auch nach der langen Kennung (Hillen-EDV, 1.0)
#
# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later
#
###############################################################################

namespace eval Logic {

# Textansage senden (relais-ansage, ueber COMMAND_PTY)
proc ansage_senden {id} {
  if {![regexp {^[0-9a-f]{16}$} $id]} { return }
  set wav "/srv/ansagen/.wav/$id.wav"
  if {[info exists ::ansagen_dir]} { set wav "$::ansagen_dir/$id.wav" }
  if {![file readable $wav]} {
    printWarning "Ansage: $wav nicht lesbar"
    return
  }
  printInfo "Ansage: Sende $wav"
  ::svxStatus ansage $id
  playSilence 500
  playFile $wav
  playSilence 500
}

# Textansagen mit "Stundenkennung: ja" an die lange Kennung
# anhaengen. Die Liste pflegt der Dienst relais-ansage. Laeuft gerade ein
# Gespraech oder eine MoWaS-Meldung, kommt nur die Kennung.
proc ansage_status {key} {
  set dir /dev/shm/svxstatus
  if {[info exists ::svxstatus_dir]} { set dir $::svxstatus_dir }
  if {[catch {
    set fh [open "$dir/$key" r]
    set val [string trim [read $fh]]
    close $fh
    set age [expr {[clock seconds] - [file mtime "$dir/$key"]}]
  }]} { return [list "" 999999] }
  return [list $val $age]
}

proc ansage_grund_gegen {} {
  if {[lindex [ansage_status rpt] 0] eq "1" || [lindex [ansage_status sql] 0] eq "1"
      || [lindex [ansage_status talker] 0] ne ""} {
    return "Relais ist belegt"
  }
  lassign [ansage_status mowas] stamp age
  if {$stamp ne "" && $age < 600} { return "MoWaS-Meldung hat Vorrang" }
  return ""
}

proc ansagen_zur_kennung {} {
  set liste /dev/shm/relais-ansage-kennung
  set dir /srv/ansagen/.wav
  if {[info exists ::ansagen_liste]} { set liste $::ansagen_liste }
  if {[info exists ::ansagen_dir]} { set dir $::ansagen_dir }
  if {![file readable $liste]} { return }
  # Nicht mehr gepflegte Liste (Dienst gestoppt) nicht beachten
  if {[clock seconds] - [file mtime $liste] > 300} { return }
  set fh [open $liste r]
  set zeilen [split [string trim [read $fh]] "\n"]
  close $fh
  set heute [clock format [clock seconds] -format "%Y%m%d"]
  set tag [clock format [clock seconds] -format "%u"]
  set grund [ansage_grund_gegen]
  foreach z $zeilen {
    if {![regexp {^([0-9a-f]{16}) ([1-7]+) (\d{8}) (\d{8})$} $z -> id tage ab bis]} { continue }
    if {[string first $tag $tage] < 0 || [string compare $heute $ab] < 0
        || [string compare $heute $bis] > 0} { continue }
    if {$grund ne ""} {
      printInfo "Ansage zur Stundenkennung entfaellt: $grund"
      return
    }
    if {![file readable "$dir/$id.wav"]} { continue }
    printInfo "Ansage zur Stundenkennung: $dir/$id.wav"
    playFile "$dir/$id.wav"
    playSilence 500
  }
}

override proc send_long_ident {hour minute} {
  $SUPER $hour $minute
  # Ein Fehler hier darf die Kennung nie stoeren
  if {[catch {ansagen_zur_kennung} err]} {
    printWarning "Ansage zur Stundenkennung: $err"
  }
}

}
