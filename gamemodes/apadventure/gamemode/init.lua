APADV = APADV or {}
APADV.MapItemCounters = {}
APADV.MapLocTrackers = {}

AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")
AddCSLuaFile("ui/connect.lua")
AddCSLuaFile("ui/tracker.lua")
AddCSLuaFile("ui/require.lua")
AddCSLuaFile("ui/bind.lua")
AddCSLuaFile("cl/bind.lua")
AddCSLuaFile("cl/deathlink.lua")
AddCSLuaFile("cl/mapiconmat.lua")
AddCSLuaFile("ui/mapmismatch.lua")
AddCSLuaFile("ui/inventory.lua")

for k,v in ipairs(file.Find("gamemodes/apadventure/gamemode/ui/binds/*.lua","GAME")) do
	AddCSLuaFile("gamemodes/apadventure/gamemode/ui/binds/"..v)
end

for k,v in ipairs(file.Find("gamemodes/apadventure/gamemode/ui/bindpresets/*.lua","GAME")) do
	AddCSLuaFile("gamemodes/apadventure/gamemode/ui/bindpresets/"..v)
end

local baseweps, baseunequip = {}, {}
local freewepcnt, defunequipcnt = 0, 0
for k,v in ipairs(file.Find("gamemodes/apadventure/gamemode/baseitm/*.lua","GAME")) do
	local path = "baseitm/"..v
	local tbl = include(path)
	if tbl then
		if tbl.Type == "Weapon" then
			local class = tbl.Class
			if class then
				if tbl.FreeItem then
					freewepcnt = freewepcnt + 1
					baseweps[freewepcnt] = class
				end
				if tbl.DefaultUnEquip then
					defunequipcnt = defunequipcnt + 1
					baseunequip[defunequipcnt] = class
				end
			end
		end
		AddCSLuaFile(path)
	end
end

function APADV.GetBaseWepTbl()
	local new = {}
	for k,v in ipairs(baseweps) do new[v] = true end
	return new
end

function APADV.GetBaseUnequipTbl()
	local new = {}
	for k,v in ipairs(baseunequip) do new[v] = true end
	return new
end

include("misc.lua")
include("player.lua")
include("shared.lua")
include("cfgload.lua")
include("save.lua")
include("wephandler.lua")
include("ap.lua")
include("tracker.lua")
include("inventory.lua")

util.AddNetworkString("apAdvConnectionInfo")
util.AddNetworkString("ApAdvConnectionState")
util.AddNetworkString("ApAdvRequirements")
util.AddNetworkString("ApAdvTickrateNotif")
util.AddNetworkString("ApAdvRunIDUpdate")
util.AddNetworkString("ApAdvMapMismatch")
util.AddNetworkString("ApAdvEntranceUpdate")
util.AddNetworkString("ApAdvTravelReq")
util.AddNetworkString("ApAdvStartMapInfo")
util.AddNetworkString("ApAdvSetWepEquip")
util.AddNetworkString("ApAdvInventoryInit")
util.AddNetworkString("ApAdvInventoryItemInfo")
util.AddNetworkString("ApAdvInventoryMapItemInfo")
util.AddNetworkString("ApAdvItemCount")

APADV_LASTMAPTBL = APADV_LASTMAPTBL or {}
APADV_NEXTMAPTBL = APADV_NEXTMAPTBL or {}
APADV_ENTRANCES = APADV_ENTRANCES or {}
APADV_EXITENTS = APADV_EXITENTS or {}
APADV_MAPITEMCOUNTERS = APADV_MAPITEMCOUNTERS or {}
APADV_MAPLOCTRACKERS = APADV_MAPLOCTRACKERS or {}

RunConsoleCommand("gmod_maxammo",0)
RunConsoleCommand("ai_disabled",0)
RunConsoleCommand("ai_ignoreplayers",0)
RunConsoleCommand("npc_citizen_auto_player_squad",1)

local BASEGM = baseclass.Get("gamemode_base")

local substr = string.sub

function GM:PreCleanupMap()
	APADV.MapItemCounters = {}
	APADV.MapLocTrackers = {}
end

local function sendentranceupdate(gr,map,name,ply)
	net.Start("ApAdvEntranceUpdate")
		net.WriteString(gr)
		net.WriteString(map)
		net.WriteString(name)
	if IsValid(ply) then
		net.Send(ply)
	else
		net.Broadcast()
	end
end

APADV.UpdateEntranceInfo = sendentranceupdate

function APADV.SendEntranceInfo(ply)
	local visited = APADV_SAVEDATA and APADV_SAVEDATA._visited
	if !visited then return end
	for mapn,map in pairs(visited) do
		for grn,gr in pairs(map) do
			for k,v in pairs(gr) do
				if v then sendentranceupdate(grn,mapn,k) end
			end
		end
	end
end

function APADV.MarkEntrance(map,group,name)
	APADV_SAVEDATA._visited = APADV_SAVEDATA._visited or {}
	APADV_SAVEDATA._visited[map] = APADV_SAVEDATA._visited[map] or {}
	APADV_SAVEDATA._visited[map][group] = APADV_SAVEDATA._visited[map][group] or {}
	APADV_SAVEDATA._visited[map][group][name] = true
	sendentranceupdate(map,group,name)
end

function APADV.DoMapTransition(map,group,entrname)
	local curmap = game.GetMap()
	local slotdata = APADV_SLOT and APADV_SLOT.slotData
	if map == curmap then
		if entrname then
			APADV_ENTRNAME = entrname
			APADV_USESTART = nil
		else
			if slotdata then
				APADV_USESTART = slotdata.startregion
			end
			APADV_ENTRNAME = nil
		end
		APADV.LoadCfg(group)
		return
	elseif !file.Exists("maps/"..map..".bsp","GAME") then
		-- lazy, but this shouldn't happen too often in theory so it should be fine, i feel like setting up a network string and callback for this is excessive
		BroadcastLua("notification.AddLegacy(string.gsub(language.GetPhrase(\"#apadventure.warning.mapmissing\"),\"{m}\",\""..map.."\"),NOTIFY_ERROR,5)")
		return
	end
	local checknum = math.random(999999)
	APADV_NEXTMAPTBL.checknum = checknum
	APADV_NEXTMAPTBL.lastmap = game.GetMap()
	APADV_NEXTMAPTBL.apslot = {
		addr = APADV_SLOT.address,
		name = APADV_SLOT.slotName,
		pw = APADV_SLOT.password
	}
	APADV_NEXTMAPTBL.loadcfg = {
		m = map,
		g = group,
		e = entrname
	}

	if entrname then
		APADV.MarkEntrance(map,group,entrname)
	elseif slotdata and slotdata.start == curmap then
		APADV_NEXTMAPTBL.SentToStart = slotdata.startregion
	end

	game.SetGlobalCounter("ApAdvLevelTrans",checknum)
	file.Write("apadventure/leveltransdata.json",util.TableToJSON(APADV_NEXTMAPTBL))
	RunConsoleCommand("changelevel",map)
end

net.Receive("ApAdvTravelReq",function()
	local visited = APADV_SAVEDATA and APADV_SAVEDATA._visited
	if !visited then return end
	local gr,map,name = net.ReadString(),net.ReadString(),net.ReadString()
	print(gr,map,name)
	local tbl = visited[map]
	if !tbl then return end
	tbl = tbl[gr]
	if !tbl then return end
	if tbl[name] then
		APADV.DoMapTransition(map,gr,name)
	end
end)

if file.Exists("apadventure/leveltransdata.json","DATA") then
	local checknum = game.GetGlobalCounter("ApAdvLevelTrans")
	if checknum != 0 then
		local lastmaptbl = util.JSONToTable(file.Read("apadventure/leveltransdata.json","DATA"))
		if lastmaptbl.checknum == checknum then
			APADV_LASTMAPTBL = lastmaptbl

			if lastmaptbl.SentToStart then
				APADV_USESTART = lastmaptbl.SentToStart
			end

			APADV_ENTRNAME = lastmaptbl.loadcfg.e

			local sltbl = lastmaptbl.apslot
			if sltbl then
				APADV.CreateApSlot(sltbl.addr,sltbl.name,sltbl.pw)
			end

			hook.Add("InitPostEntity","ApAdvCfgLoader",function()
				APADV.LoadCfg(lastmaptbl.loadcfg.g)
			end)
		end
	end
	file.Delete("apadventure/leveltransdata.json")
else
	local presetconv = GetConVar("apadv_connection_preset")
	local presetpath = "apadventure/connect/"..presetconv:GetString()..".json"
	if file.Exists(presetpath,"DATA") then
		local data = util.JSONToTable(file.Read(presetpath,"DATA"))
		if data.s then
			APADV.CreateApSlot(data.a,data.s,data.p)
		end
	end
end

local IsCollector

local function IsCollector(ent)
	if !IsValid(ent) then return false end
	if isfunction(ent.ApAdvIsCollector) then return !!ent:ApAdvIsCollector() end
	if ent:IsVehicle() then return IsCollector(ent:GetDriver()) end
	return !!ent.ApAdvIsCollector
end

-- doing it like this because i think making the recursive IsCollector call use a local reference is faster
APADV.IsCollector = IsCollector

function GM:SendDeathNotice(attacker,inflictor,victim,flags)
	if victim.ApAdvDoKillFeed then
		return BASEGM:SendDeathNotice(attacker,inflictor,victim,flags)
	end
end

function GM:DoPlayerDeath(ply,attckr,dmg)
	if APADV_SLOT and APADV_SLOT.FullData and APADV_SLOT.deathlink then
		APADV.DLDeathHandler(ply,attckr,dmg)
	end
	BASEGM.DoPlayerDeath(self,ply,attckr,dmg)
end

local strstart = string.StartsWith
local checksayperms

local sayperms = CreateConVar("apadv_apsay_perms",1,FCVAR_ARCHIVE,
	[[Determines who is allowed to use the \"/ap\" chat command and \"apadv_say\" console command to talk directly through the Archipelago slot.\n
	0 - anyone\n
	1 - Admins and Listen Server Host only\n
	2 - Super Admins and Listen Server Host only]],0,2)

local function updatesayperms()
	local funcs = {
		function() return true end,
		function(ply)
			if ply:IsListenServerHost() then return true end
			local group = ply:GetUserGroup()
			return group == "admin" or group == "superadmin"
		end,
		function(ply) return ply:IsListenServerHost() or ply:GetUserGroup() == "superadmin" end
	}
	checksayperms = funcs[sayperms:GetInt()+1]
end
updatesayperms()

cvars.AddChangeCallback("apadv_apsay_perms",updatesayperms)

local function apsay(txt)
	if !APADV_SLOT or !APADV_SLOT.Connected then return end
	APADV_SLOT:SendChatMessage(txt)
end

function GM:PlayerSay(ply,txt)
	if strstart(txt,"/ap ") then
		if checksayperms(ply) then apsay(substr(txt,5,-1)) end
		return ""
	end
	return txt
end

concommand.Add("apadv_apsay",function(ply,_,args)
	if ply == NULL or checksayperms(ply) then apsay(args[1]) end
end)

function APADV.ProcessRequirements(reqs)
	local games, addons, gamelookup, addonlookup, miscinfo, unknown = {},{},{},{},{},{}
	local info = {
		addons = addonlookup,
		games = gamelookup
	}

	local gamelist = engine.GetGames()

	for k,v in ipairs(engine.GetAddons()) do
		addonlookup[v.wsid] = v
	end

	for k,v in ipairs(gamelist) do
		gamelookup[v.folder] = v
	end

	local tagfuncs = {}
	local files = file.Find("gamemodes/apadventure/gamemode/require/sv/*.lua","GAME")
	for k,v in ipairs(files) do
		local tbl = include("apadventure/gamemode/require/sv/"..v)
		tagfuncs[substr(v,0,-5)] = tbl.DoCheck
	end

	local tagstartfuncs = {
		game = function(tag)
			games[tag] = false
		end,
		wsid = function(tag)
			addons[tag] = false
		end,
		E2ex = function(tag)
			local e2tbl = miscinfo.wiree2
			if e2tbl then
				e2tbl[tag] = tag
			else
				miscinfo.wiree2 = {[tag] = E2Lib.GetExtensionStatus(tag) or false}
			end
		end
	}

	for k,v in ipairs(reqs) do
		if tagfuncs[v] then
			local out = tagfuncs[v](info)
			if out then
				local addoncheck = out.checkaddon
				local msg = out.msg
				local status = out.status
				if addoncheck then
					if isstring(addoncheck) then
						addons[addoncheck] = false
					elseif istable(addoncheck) then
						for ik,iv in ipairs(addoncheck) do
							addons[iv] = false
						end
					end
				end
				if msg then
					if status and( !isnumber(status) or status % 1 != 0 ) then
						status = nil
					end
					if isstring(msg) then msg = {msg} end
					if istable(msg) then
						miscinfo[v] = {
							status = status,
							msg = msg,
						}
					end
				end
			end
		else
			local tagstart = substr(v,0,4)
			if tagstartfuncs[tagstart] then
				tagstartfuncs[tagstart](substr(v,5,-1))
			else
				unknown[#unknown+1] = v
			end
		end
	end

	for k,v in ipairs(gamelist) do
		if games[v.folder] != nil then
			games[v.folder] = v.mounted
		end
	end

	for k,v in pairs(addons) do
		local lookup = addonlookup[k]
		addons[k] = lookup and lookup.mounted or false
	end

	return {
		addons = addons,
		games = games,
		misc = miscinfo,
		unknown = unknown,
		lastcheck = APADV_SAVEID,
	}
end

function GM:ShutDown()
	game.SetGlobalState("antlion_allied",GLOBAL_DEAD)
	game.SetGlobalState("super_phys_gun",GLOBAL_DEAD)
end

local substr = string.sub
net.Receive("ApAdvRequirements",function(len,ply)
	local clreqs = net.ReadString()
	if APADV_SLOT then
		--if !APADV_SLOT.requireinfo or APADV_SLOT.requireinfo.lastcheck != APADV_SAVEID then
			APADV_SLOT.requireinfo = APADV.ProcessRequirements(APADV_SLOT.slotData.requirements)
		--end
		local json = util.TableToJSON(APADV_SLOT.requireinfo)
		local done
		repeat
			local msg = substr(json,1,60000)
			json = substr(json,60001,-1)
			done = json[1] == ""
			net.Start("ApAdvRequirements")
				net.WriteString(msg)
				net.WriteBool(done)
			net.Send(ply)
		until (done)
	end
end)