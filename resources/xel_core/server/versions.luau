-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Says in the console when a newer XEL is out, or when a resource was left behind by an update. The list of the last
-- release is a file on GitHub, read when the server starts and twice a day: a plain request, nothing about the server is
-- sent. The platform lets a script out only to the hosts server.toml names. `Config.updates = false`: never asked.

local LIST = "https://raw.githubusercontent.com/xel-framework/xel/main/versions.json"
local PAGE = "https://github.com/xel-framework/xel/releases"

local installed = {} -- resource -> its version, as its copy of the SDK says it
local found = nil -- what there is to say, for /xel
local said, hinted = nil, false

-- "1.12.3" -> {1, 12, 3}. Nil for anything else: what comes from the web is only ever read as numbers.
local function parts(text: any)
	local a, b, c = (type(text) == "string" and #text <= 20 and text or ""):match("^(%d+)%.(%d+)%.(%d+)$")
	return a and { tonumber(a), tonumber(b), tonumber(c) }
end

local function older(mine: any, latest: any): boolean
	local a, b = parts(mine), parts(latest)
	if not a or not b then
		return false
	end
	for i = 1, 3 do
		if a[i] ~= b[i] then
			return a[i] < b[i]
		end
	end
	return false
end

-- What to tell of this list: lines for the console. None when all is up to date.
local function compare(list): { string }
	local out, behind = {}, {}
	if type(list) ~= "table" then
		return out
	end
	if older(Core.version, list.xel) then
		table.insert(out, `XEL {list.xel} is out, this server has {Core.version}. Download it: {PAGE}`)
	end
	-- With a newer XEL out, all of them are behind: one line is enough.
	for name, latest in #out == 0 and type(list.resources) == "table" and list.resources or {} do
		if older(installed[name], latest) then
			table.insert(behind, `{name} {installed[name]} -> {latest}`)
		end
	end
	table.sort(behind)
	if #behind > 0 then
		local more = #behind > 8 and `, and {#behind - 8} more` or ""
		table.insert(out, `Resources to update: {table.concat(behind, ", ", 1, math.min(#behind, 8))}{more}`)
	end
	return out
end

local function look()
	if Config.updates == false or type(http) ~= "table" or type(http.request) ~= "function" then
		return
	end
	http.request(LIST, function(status, body, _, why)
		if status ~= 200 then
			-- Not allowed by server.toml: said once how to allow it. GitHub down, or no network: said to nobody.
			why = tostring(why)
			if not hinted and status == 0 and (why:find("network off", 1, true) or why:find("not allowed for this resource", 1, true)) then
				hinted = true
				print('To hear of new versions of XEL here, add to server.toml: [network.resources] and, under it, xel_core = ["raw.githubusercontent.com"]')
			end
			return
		end
		local ok, list = pcall(json.decode, body)
		found = ok and compare(list) or nil
		local text = found and table.concat(found, "\n") or ""
		if text ~= "" and text ~= said then
			for _, line in found do
				print(line)
			end
		end
		said = text
	end)
end

on("xel:hello", function(from, version)
	if type(from) == "string" and parts(version) then
		installed[from] = version
	end
end)

Core.versions = {
	compare = compare,
	-- For /xel.
	news = function(): { string }
		return found or {}
	end,
	start = function()
		set_timeout(15000, look) -- once every resource has said hello
		set_interval(12 * 3600 * 1000, look)
	end,
}
