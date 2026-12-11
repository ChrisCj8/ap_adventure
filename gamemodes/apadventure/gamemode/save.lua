APADV = APADV or {}

APADV_SAVEDATA = APADV_SAVEDATA or {}
APADV_PLYSAVE = ADADV_SAVEPLYS or {}

local saveinit
local awaitingdata = {}

local max = math.max

local FromJSON = util.JSONToTable
local ToJSON = util.TableToJSON
local fileR = file.Read
local fileW = file.Write

local function applysave(ply,sav,late)
	ply:SetHealth(max(ply:GetMaxHealth()/3,sav.health))
	ply:SetArmor(max(ply:Armor(),sav.armor))

	for k,v in pairs(sav.ammo) do
		ply:SetAmmo(max(v,ply:GetAmmoCount(k)),k)
	end

	local equip = sav.wepequip
	ply.ApAdvWepEquip = equip
	APADV.UpdateEquipInfo(ply)

	if !late then return end
	for k,v in pairs(equip) do
		if v then
			ply:Give(k)
		else
			ply:StripWeapon(k)
		end
	end
end

function APADV.InitSaveData(saveid)
	print("Initializing Save Data", saveid)
	saveinit = true
	local savedir = "apadventure/sav/"..saveid.."/"
	APADV_SAVEDATA = {}
	APADV_PLYSAVE = {}
	if file.IsDir(savedir,"DATA") then
		local savfiles = file.Find(savedir.."*.json","DATA")
		for k,v in ipairs(savfiles) do
			local croppedname = string.sub(v,0,-6)
			APADV_SAVEDATA[croppedname] = FromJSON(fileR(savedir..v,"DATA"))
		end
		local plydir = savedir.."ply/"
		local plysav = file.Find(plydir.."*.json","DATA")
		for k,v in ipairs(plysav) do
			local croppedname = string.sub(v,0,-6)
			local plydata = FromJSON(fileR(plydir..v,"DATA"))
			APADV_PLYSAVE[croppedname] = plydata
			local awaiting = awaitingdata[croppedname]
			if awaiting then
				applysave(awaiting,plydata,true)
			end
		end

		APADV_ITEMSUSED = APADV_SAVEDATA._itemsused or {}

		if APADV_SAVEDATA._tracker then
			APADV_TRACKER:LoadFromTable(APADV_SAVEDATA._tracker)
			APADV_SAVEDATA._tracker = nil
		end

		if APADV_SAVEDATA._visited then APADV.SendEntranceInfo() end

	else
		APADV_ITEMSUSED = {}
		file.CreateDir(savedir.."ply/")
		file.CreateDir(savedir.."cfg/")
		file.Write(savedir.."name.txt",APADV_SLOT.slotName)
	end
	saveinit = true
	awaitingdata = {}
end

local function StorePlyData(ply)

	local sid = ply.APADV_STEAMID64
	local ammotypes = game.GetAmmoTypes()

	APADV_PLYSAVE[sid] = APADV_PLYSAVE[sid] or {}
	local plytbl = APADV_PLYSAVE[sid]
	plytbl.health = ply:Health()
	plytbl.armor = ply:Armor()

	plytbl.ammo = {}
	local ammotbl = plytbl.ammo

	for ik,iv in pairs(ply:GetAmmo()) do
		ammotbl[ammotypes[ik]] = iv
	end

	local plyequip = ply.ApAdvWepEquip
	if plyequip and next(plyequip) then
		plytbl.wepequip = plyequip
	end

end

function APADV.LoadMapSav()
	local savedir = "apadventure/sav/"..APADV_SAVEID.."/"
	local grpath = savedir.."/cfg/"..APADV_MAPGROUP
	local mappath = grpath.."/"..APADV_MAP..".json"
	local grjson, mapjson = fileR(grpath..".json","DATA"), fileR(mappath,"DATA")
	APADV_CFGSAV = mapjson and FromJSON(mapjson) or {}
	APADV_GRSAV = grjson and FromJSON(grjson) or {}
end

function APADV.SaveMapSav(group)
	if !group then group = APADV_MAPGROUP end
	local savedir = "apadventure/sav/"..APADV_SAVEID.."/"
	if group and APADV_MAP then
		local grpath = savedir.."/cfg/"..group

		if istable(APADV_GRSAV) then
			if next(APADV_GRSAV) then
				file.Write(grpath..".json",ToJSON(APADV_GRSAV))
			elseif file.Exists(grpath..".json","DATA") then
				file.Delete(grpath..".json")
			end
		end

		if istable(APADV_CFGSAV) then
			local mappath = grpath.."/"..APADV_MAP..".json"
			if next(APADV_CFGSAV) then
				if !file.IsDir(grpath,"DATA") then file.CreateDir(grpath) end
				file.Write(mappath,ToJSON(APADV_CFGSAV))
			elseif file.Exists(mappath,"DATA") then
				file.Delete(mappath)
			end
		end
	end
end

function APADV.StoreSaveData()
	if !APADV_SAVEID then return end
	local savedir = "apadventure/sav/"..APADV_SAVEID.."/"

	APADV_SAVEDATA._itemsused = APADV_ITEMSUSED

	for k,v in pairs(APADV_SAVEDATA) do
		fileW(savedir..k..".json",ToJSON(v))
	end

	for k,v in player.Iterator() do
		StorePlyData(v)
	end

	APADV.SaveMapSav()

	local plydir = savedir.."ply/"
	for k,v in pairs(APADV_PLYSAVE) do
		fileW(plydir..k..".json",ToJSON(v))
	end

	APADV_TRACKER:SaveToFile(savedir.."_tracker.json")
end

hook.Add("ShutDown","apAdvStoreSaveData",APADV.StoreSaveData)

hook.Add("DoPlayerDeath","apAdvStoreSaveData",function(ply)
	StorePlyData(ply)
end)

hook.Add("PlayerDisconnected","apAdvStoreSaveData",function(ply)
	StorePlyData(ply)
end)

hook.Add("PlayerLoadout","apAdvApplyPlySave", function(ply)
	local sid = ply.APADV_STEAMID64
	local plysav = APADV_PLYSAVE[sid]
	if plysav then
		--timer.Simple(0,function()
			applysave(ply,plysav)
		--end)
	elseif !saveinit then
		awaitingdata[sid] = ply
	end
end)