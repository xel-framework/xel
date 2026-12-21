import { readFileSync, mkdtempSync, writeFileSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { execFileSync } from 'node:child_process'

const read = path => readFileSync(new URL('../resources/xel_core/' + path + '.luau', import.meta.url), 'utf8')

export function suite() {
	return `local Config={}
${read('config/weapons')}
Config.worldLoot.melee=true
local sHash
local callbacks,clock,held,requests,full={},0,"5595784f",0,false
local function on(k,f) callbacks[k]=f end
local poll
local function set_interval(ms,fn) if ms==300 then poll=fn end end
local function player() return {weapon=held} end
local function now() return clock end
local function take_weapon(id,h) requests+=1 assert(h==held or (sHash and h==sHash)) end
local c={metadata={weapons={}},inventory={items={}},source=1}
local s={settled=true,character=c}
local Core={tell=function() end,sessions={[1]=s},shared={items={}},db={healthy=true},ready=true,characters={setMeta=function(o,k,v) o.metadata[k]=v end},inventory={
 refresh=function() end,canCarry=function() return not full end,add=function(inv,item,count) if full then return false end table.insert(inv.items,{name=item,count=count}) return true end}}
local function commands() return {{resource="weapons"}} end
local net={emit=function() end}
${read('server/weapons')}
Weapons.load()
local function tick(h) held=h clock+=1 poll() end
local function confirm(h,ok) callbacks["weapons:taken"](1,h,ok) end
for name,item in meleeItems do
 Core.shared.items[item]={weapon=name,label=item,stack=false}
 local h=Config.weaponHashes[name].hash
 for i=1,2 do
    local before=#c.inventory.items
    tick(h) tick(h) confirm("362c337e",true) tick(h)
    assert(#c.inventory.items==before)
    confirm(h,true) confirm(h,true) tick(h) assert(#c.inventory.items==before)
    tick("5595784f") assert(#c.inventory.items==before+1)
    assert(c.inventory.items[before+1].name==item)
    confirm(h,true) tick("5595784f") assert(#c.inventory.items==before+1)
 end
 c.metadata.weapons[name]=true tick(h) Weapons.putAway(1,name) tick(h) tick(h) tick("5595784f")
end
assert(requests==12 and #c.inventory.items==12)
tick("362c337e") tick("ffdd1122")
full=true tick("6b992eee") full=false
c.metadata.cuffed=true tick("ed6e6008") c.metadata.cuffed=false tick("5595784f")
assert(requests==12)
tick("6b992eee") confirm(held,false) tick("5595784f")
assert(#c.inventory.items==12)
tick("6b992eee") confirm(held,true) full=true tick("5595784f")
assert(#c.inventory.items==12)
full=false tick("5595784f") tick("5595784f") assert(#c.inventory.items==13)


local aliases=0
for id,name in pickupAliases do
 local h=string.format("%08x",id)
 local before=#c.inventory.items
 local calls=requests
 full=true tick(h) full=false
 assert(requests==calls)
 tick(h) assert(requests==calls+1)
 confirm(h,false) tick("5595784f")
 assert(#c.inventory.items==before)
 tick(h) assert(requests==calls+2)
 confirm("362c337e",true) tick(h)
 assert(#c.inventory.items==before)
 confirm(h,true) confirm(h,true) tick("5595784f") tick("5595784f")
 assert(#c.inventory.items==before+1 and c.inventory.items[before+1].name==meleeItems[name])
 aliases+=1
end
assert(aliases==7)
for n,kind in meleeItems do
local h=Config.weaponHashes[n].hash
sHash=h
local inv=c.inventory
inv.items={{name=kind,uid="one",count=1},{name=kind,uid="two",count=1}}
local removed=0
Core.inventory.remove=function(i,item,count,slot)
 assert(i==inv and item==kind and count==1 and i.items[slot].uid=="two")
 removed+=1 i.items[slot]=nil Weapons.check(c) return true
end
local function start()
 assert(Weapons.equip(1,n,"two"))
 tick(h)
 assert(not Weapons.equip(1,n,"two"))
end
start()
tick("5595784f")
callbacks["weapons:taken"](1,h,true)
assert(not s.meleeDraw and removed==0)
start()
s.meleeDraw.stow=true tick(h)
callbacks["weapons:taken"](1,h,true)
tick("5595784f")
assert(not s.meleeDraw and removed==0)
start()
tick("5595784f")
callbacks["weapons:taken"](1,"ffffffff",false,"not carried")
assert(removed==0 and s.meleeDraw)
callbacks["weapons:taken"](1,h,false,"busy")
assert(removed==0 and s.meleeDraw)
tick("5595784f") tick("5595784f")
inv.items[3]=inv.items[2] inv.items[2]=nil
callbacks["weapons:taken"](1,h,false,"not carried")
callbacks["weapons:taken"](1,h,false,"not carried")
assert(removed==1 and inv.items[1].uid=="one" and not s.meleeDraw and not Weapons.drawn(c,n))

end

local events, timers, people = {}, {}, {}
net.on = function(k, fn) events[k] = fn end
local function set_timeout(ms, fn) timers[ms] = fn end
local function objects() return people end
local function object(id) return people[id] end
local XEL = { cooldown = function() return true end }
local origin = {x=0,y=0,z=0}
local p = {pos=origin,zone=1}
local function player() return p end
Config.peds = { human="0000000000000011", cra_test="0000000000000012" }
Config.worldLoot.pedestrians = true
Config.worldLoot.drops = {{name="water",chance=1000,max=1},{name="pistol",chance=1000,max=1}}
Core.shared.items.water = {}
Core.shared.items.pistol = {weapon="pistol"}
local grants = 0
Core.inventory.addAll = function(_, list)
	assert(#list==1 and list[1].name=="water")
	if full then return false end
	grants+=1
	return true
end
do
${read("server/loot")}
end
local ped = {id=5, model=Config.peds.human,pos=origin,zone=1,kind="ped",ambient=true}
people[5]=ped
local function search(model, skip)
	clock+=3
	events["xel:loot:start"](1)
	local body=events["xel:loot:body"]
	body(1,model,0,0,0)
	body(1,model,0,0,0)
	timers[1300]()
	if not skip then body(1,model,0,0,0) end
	timers[1900]()
	timers[1900]()
end
search(17,true)
ped.model=Config.peds.cra_test search(18)
ped.model=Config.peds.human ped.zone=2 search(17)
ped.zone=1 ped.ambient=false search(17)
ped.ambient=true ped.pos={x=10,y=0,z=0} search(17)
ped.pos=origin search(19)
full=true search(17)
assert(grants==0)
full=false search(17) search(17)
assert(grants==1)

do
	local probe, replies, low = nil, 0, false
	local function CreateThread() end
	local function RegisterNetEvent(_, fn) probe=fn end
	local function TriggerServerEvent() replies+=1 end
	local function GetGamePool() return {2} end
	local function GetEntityCoords() return origin end
	local function PlayerPedId() return 1 end
	local function GetGameTimer() return 100 end
	local function IsPedAPlayer() return false end
	local function IsPedInAnyVehicle() return false end
	local function GetEntityModel() return 17 end
	local function GetEntityBoneIndexByName(_, name)
		return name=="head" and 1 or name=="left_foot" and 2 or 3
	end
	local function GetWorldPositionOfEntityBone(h, i)
		if h==2 or i==2 then return origin end
		return {z=i==1 and (low and 1 or 1.7) or 0.5}
	end
${readFileSync(new URL('../extras/xel_ped_search/search.lua', import.meta.url), 'utf8')}
	probe()
	probe(true)
	assert(replies==1)
	probe()
	low=true
	probe(true)
	assert(replies==3)
end

`
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
	const dir = mkdtempSync(join(tmpdir(), 'xel-loot-'))
	try {
		const path = join(dir, 'world.luau')
		writeFileSync(path, suite())
		execFileSync(process.env.LUAU || 'luau', [path], { stdio: 'inherit' })
	} finally {
		rmSync(dir, { recursive: true, force: true })
	}
}
