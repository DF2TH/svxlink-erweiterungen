###############################################################################
#
# Lader fuer SvxLink-Erweiterungen (Hillen-EDV)
#
# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Diese Datei liegt unter events.d/local/ und hat denselben Namen wie die
# SvxLink-Datei, die sie ergaenzt (z. B. Logic.tcl). Sie laedt alle
# Erweiterungen aus dem gleichnamigen Ordner mit ".d" (z. B. Logic.d/*.tcl)
# in alphabetischer Reihenfolge.
#
# So koennen mehrere Erweiterungen dieselbe SvxLink-Datei ergaenzen, ohne sich
# gegenseitig zu ueberschreiben. Alle Pakete liefern diese Datei mit
# identischem Inhalt aus.
#
###############################################################################

foreach __ext [lsort [glob -nocomplain -types f \
    -directory "[file rootname [info script]].d" *.tcl]] {
  printInfo "Loading $__ext"
  source $__ext
}
unset -nocomplain __ext


#
# This file has not been truncated
#
