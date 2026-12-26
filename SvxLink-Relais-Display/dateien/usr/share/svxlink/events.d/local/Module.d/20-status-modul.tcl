###############################################################################
#
# Status: laufendes SvxLink-Modul (DF2TH, 1.0)
#
# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de>
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Jedes Modul (Papagei, Fernschaltung, Hilfe ...) meldet damit selbst, wenn es
# ein- oder ausgeschaltet wird - egal ob per Funk, Knopf oder Zeitablauf.
# Statusablage:  module = Name des laufenden Moduls, z. B. "Parrot", sonst leer
#
###############################################################################

namespace eval Module {

# Nach dem Start von SvxLink laeuft kein Modul
::svxStatus module ""

override proc activating_module {} {
  variable module_name
  ::svxStatus module $module_name
  $SUPER
}

override proc deactivating_module {} {
  ::svxStatus module ""
  $SUPER
}

# Ende namespace
}
