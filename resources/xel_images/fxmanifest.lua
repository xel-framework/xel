-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Your own pictures of items: put them in images/. Nothing to change in this file. See README.md.
-- A resource of this kind may name its files with a pattern, and read them on the server. With a page, the platform sends
-- pictures along with the rest, once, kept in the player's game: that is all the page is for, it is never opened.
fx_version 'cerulean'
description 'XEL images: your own pictures of items'
version '1.2.1'
ui_page 'page.html'
files { 'images/*' }
client_script 'client.lua'
server_script 'server.lua'
