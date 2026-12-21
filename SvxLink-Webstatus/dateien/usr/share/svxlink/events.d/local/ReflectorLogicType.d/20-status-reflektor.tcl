###############################################################################
#
# Statusablage: Reflektor, Sprechgruppe und Sprecher melden (Hillen-EDV, 1.0)
#
# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Gibt es mehrere Reflektor-Logiken, in svxlink.conf unter [GLOBAL] festlegen,
# welche angezeigt wird:   STATUS_REFLECTOR=<Name der Logik>
# Ohne diese Zeile melden alle Reflektor-Logiken.
#
###############################################################################

namespace eval ${::logic_name} {

variable status_reflector [getConfigValue GLOBAL STATUS_REFLECTOR ""]

if {$status_reflector eq "" || $status_reflector eq ${::logic_name}} {

  ::svxStatus refl 0
  ::svxStatus tg 0
  ::svxStatus talker ""

  override proc reflector_connection_status_update {is_established} {
    ::svxStatus refl $is_established
    $SUPER $is_established
  }

  override proc tg_selected {new_tg old_tg} {
    ::svxStatus tg $new_tg
    $SUPER $new_tg $old_tg
  }

  override proc talker_start {tg callsign} {
    ::svxStatus talker "$tg $callsign"
    $SUPER $tg $callsign
  }

  override proc talker_stop {tg callsign} {
    ::svxStatus talker ""
    ::svxStatus talker_last "$tg $callsign"
    $SUPER $tg $callsign
  }
}

}
