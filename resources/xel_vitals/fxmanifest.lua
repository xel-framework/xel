-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The player's own health, for the bar XEL can draw of it (/ui). The platform lets only a script of this kind read it: this
-- one tells xel_core when it changes, and takes some of it when they starve (`needs` in xel_core's config).
fx_version 'cerulean'
description 'XEL vitals: the health for the HUD'
version '1.1.1'
client_script 'client.lua'
