###############################################################################
#
# Statusablage: Relais auf/zu melden (Hillen-EDV, 1.0)
#
# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later
#
###############################################################################

namespace eval ${::logic_name} {

# Nach dem Start von SvxLink ist das Relais zu
::svxStatus rpt 0
::svxStatus tx 0
::svxStatus sql 0

override proc repeater_up {reason} {
  ::svxStatus rpt_reason $reason
  ::svxStatus rpt 1
  $SUPER $reason
}

override proc repeater_down {reason} {
  ::svxStatus rpt_reason $reason
  ::svxStatus rpt 0
  $SUPER $reason
}

}
