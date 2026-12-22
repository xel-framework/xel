-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What has been dropped, as real objects on the ground. No script of the platform can make an object, but a resource can
-- bring a map file, and only a resource of this kind may write one. So this one writes what lies where into one of the
-- small resources under slots/, and restarts it: every game then puts the objects there. See README.md.
fx_version 'cerulean'
description 'XEL ground: real objects for what has been dropped'
version '1.1.1'
server_scripts { 'config.lua', 'server.lua' }
