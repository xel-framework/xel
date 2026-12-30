-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What the console says first: the server's, and the log of each player's game.

local LINES = {
	"┌───     ┌───┌────────────┌───",
	" ┌───   ┌─── ┌───         ┌───",
	"  ┌───┌───   ┌───         ┌───",
	"   ┌──────   ┌───────     ┌───",
	"   ┌──────   ┌───         ┌───",
	"  ┌───┌───   ┌───         ┌───",
	" ┌───   ┌─── ┌───         ┌───",
	"┌───     ┌───┌────────────┌────────────",
}
local COLOURS = { 97, 97, 37, 37, 95, 95, 35, 35 } -- white, grey, pink, purple

-- `colour`: with the codes a terminal reads. A log file or a web page would show them as they are.
function Banner(version: string, colour: boolean)
	for i, line in LINES do
		print(if colour then `\27[{COLOURS[i]}m{line}\27[0m` else line)
	end
	local by = `XEL {version}, made by Xeltax`
	print(if colour then `\27[95m{by}\27[0m` else by)
end
