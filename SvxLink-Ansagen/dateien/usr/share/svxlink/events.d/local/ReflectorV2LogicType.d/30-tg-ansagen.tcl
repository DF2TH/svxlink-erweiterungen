###############################################################################
#
# Sprechgruppen mit Namen ansagen (DF2TH, 1.0)
#
# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de>
# SPDX-License-Identifier: GPL-2.0-or-later
#
# SvxLink 26.05 sucht fuer eine TG-Ansage nur Core/talk_group-<tg>.wav und
# buchstabiert sonst die Nummer. Hier wird zuerst
#     sounds/<sprache>/<Name der Reflektor-Logik>/tg_<tg>.wav
# gespielt, z. B. sounds/de_DE/NordWestLink/tg_26.wav ("Nordwest"), und fuer
# die lokale Sprechgruppe (LOCAL_TG der Logik) tg_0.wav.
# Fehlt die Datei, sagt SvxLink wie bisher die Nummer an.
#
# Anderer Ordner: in der Reflektor-Logik  TG_SOUND_DIR=<Ordnername>
#
# Verfahren und Ansagedateien stammen aus NordWestLink.tcl der
# NordWestLink-Community, insbesondere Chris, DF5KX, und Nils, DO6NP.
# Hier nur auf SvxLink 26.05 uebertragen. Danke!
#
###############################################################################

namespace eval ${::logic_name} {

variable local_tg [getConfigValue ${::logic_name} LOCAL_TG 0]
variable tg_sound_dir [getConfigValue ${::logic_name} TG_SOUND_DIR ${::logic_name}]

override proc say_talkgroup {tg} {
  variable local_tg
  variable tg_sound_dir
  if {$local_tg != 0 && $tg == $local_tg && \
      [::playMsg $tg_sound_dir "tg_0" 0]} {
    return
  }
  if {[::playMsg $tg_sound_dir "tg_$tg" 0]} {
    return
  }
  $SUPER $tg
}

}
