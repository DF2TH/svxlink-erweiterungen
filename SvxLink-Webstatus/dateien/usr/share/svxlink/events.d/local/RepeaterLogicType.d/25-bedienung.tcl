###############################################################################
#
# Bedienung: Anfangszustand von Sender und DTMF-Sperre melden (Hillen-EDV, 1.0)
#
# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later
#
###############################################################################

namespace eval ${::logic_name} {

# Beides steht in svxlink.d/Sender.conf, wenn es geschaltet wurde
::svxStatus online [getConfigValue ${::logic_name} ONLINE 1]
::svxStatus dtmf_lock [getConfigValue ${::logic_name} DTMF_RX_LOCK 0]

}
