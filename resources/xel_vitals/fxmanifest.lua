-- The player's own health, for the bar XEL can draw of it (/ui). FasterMP lets only a script of this kind read it: this
-- one tells xel_core when it changes, and takes some of it when they starve (`needs` in xel_core's config).
fx_version 'cerulean'
description 'XEL vitals: the health for the HUD'
version '1.0.1'
client_script 'client.lua'
