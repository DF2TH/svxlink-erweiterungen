###############################################################################
#
# Statusablage: Sender und Rauschsperre melden (Hillen-EDV, 1.0)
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
  $SUPER $rx_id $is_open
}

}
