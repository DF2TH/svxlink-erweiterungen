###############################################################################
#
# Morsekennung nur mit dem Rufzeichen, ohne "/R" (Hillen-EDV, 1.0)
#
# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later
#
# SvxLink haengt bei Relais-Logiken "/R" an die CW-Kennung an. Hier wird nur
# CALLSIGN aus svxlink.conf gemorst, bei kurzer und langer Kennung.
#
###############################################################################

namespace eval Logic {

override proc send_short_cw_ident {hour minute} {
  printInfo "Playing short CW ID"
  CW::play ${::mycall}
}

override proc send_long_cw_ident {hour minute} {
  printInfo "Playing long CW ID"
  CW::play ${::mycall}
}

}
