
APADV.PermaDeath = APADV.PermaDeath or false
APADV.DeadPlys = APADV.DeadPlys or {}

ApAdvPly = ApAdvPly or {}

util.AddNetworkString("apAdv_BHopUpdate")
util.AddNetworkString("ApAdvPlyBHop")

net.Receive("ApAdvPlyBHop",function(_,ply)
	local state = net.ReadBool()
	ply.APADV_BHOP = state or nil
	for k,v in player.Iterator() do
		net.Start("ApAdvPlyBHop")
			net.WritePlayer(ply)
			net.WriteBool(state)
		net.Broadcast()
	end
end)

local BASEGM = baseclass.Get("gamemode_base")
local SBOX = baseclass.Get("gamemode_sandbox")

local allowedcolgroups = {
	[COLLISION_GROUP_NONE] = true,
	[COLLISION_GROUP_DEBRIS] = true,
	[COLLISION_GROUP_DEBRIS_TRIGGER] = true,
	[COLLISION_GROUP_IN_VEHICLE] = true,
	[COLLISION_GROUP_WEAPON] = true,
	[COLLISION_GROUP_VEHICLE_CLIP] = true,
	[COLLISION_GROUP_DOOR_BLOCKER] = true,
	[COLLISION_GROUP_PASSABLE_DOOR] = true,
	[COLLISION_GROUP_DISSOLVING] = true,
	[COLLISION_GROUP_NPC_ACTOR] = true,
	[COLLISION_GROUP_WORLD] = true,
}

function GM:IsSpawnpointSuitable()
	return true
end

function GM:PlayerSpawn(ply,trans)

	if APADV.DeadPlys[ply.APADV_STEAMID64] then
		GAMEMODE:PlayerSpawnAsSpectator(ply)
		return
	end

	ply:SetTeam( TEAM_UNASSIGNED )
	player_manager.SetPlayerClass(ply,"player_apadv")
	BASEGM.PlayerSpawn(self,ply,trans)

	if APADV_SPAWNS and next(APADV_SPAWNS) then
		local boundmins, boundmaxs = ply:GetCollisionBounds()
		local spawnpick = false
		for k,v in ipairs(APADV_SPAWNS) do
			local canspawn = true
			for ik,iv in ipairs(ents.FindInBox(v.pos+boundmins,v.pos+boundmaxs)) do
				if !allowedcolgroups[iv:GetCollisionGroup()] then
					canspawn = false
					break
				end
			end
			if canspawn then
				spawnpick = v
				break
			end
		end

		if !spawnpick then -- should try to make the player temporarily not collide with the things that obstructed them instead but this works for now
			spawnpick = APADV_SPAWNS[math.random(#APADV_SPAWNS)]
		end

		ply:SetPos(spawnpick.pos)
		ply:SetEyeAngles(spawnpick.ang)

	end
end

function GM:PlayerInitialSpawn(ply)
	local connected = tobool(APADV_SLOT and APADV_SLOT.Connected)
	net.Start("ApAdvConnectionState")
		net.WriteBool(connected)
	net.Send(ply)

	ply.APADV_STEAMID64 = ply:SteamID64()

	if APADV_TRACKER.runid then
		APADV_TRACKER:SendTrackerData(ply)
	end

	APADV.SendItemInfo(ply)
	if APADV_SLOT and APADV_SLOT.slotata then
		net.Start("ApAdvStartMapInfo")
			net.WriteString(APADV_SLOT.slotData.startmap or "")
		net.Send(ply)
	end

	local bhop = tobool(ply:GetInfoNum("apadv_cl_bhop_enable",1))
	ply.APADV_BHOP = bhop or nil
	net.Start("ApAdvPlyBHop")
		net.WritePlayer(ply)
		net.WriteBool(bhop)
	net.Broadcast()
	for k,v in player.Iterator() do
		if v != ply then
			net.Start("ApAdvPlyBHop")
				net.WritePlayer(v)
				net.WriteBool(tobool(v.APADV_BHOP))
			net.Send(ply)
		end
	end

	if APADV_DESIREDTICK then
		net.Start("ApAdvTickrateNotif")
			net.WriteString(APADV_DESIREDTICK.g)
			net.WriteFloat(APADV_DESIREDTICK.v)
		net.Send(ply)
	end

	if APADV_SAVEID then
		net.Start("ApAdvRunIDUpdate")
			net.WriteString(APADV_SAVEID)
			net.WriteString(APADV_SLOT.slotName)
		net.Send(ply)
	end

	local mismatchinfo = APADV.MapRevMismatchInfo
	if mismatchinfo then
		net.Start("ApAdvMapMismatch")
			net.WriteFloat(mismatchinfo.cfg)
			net.WriteFloat(APADV.MapRev)
			net.WriteBool(mismatchinfo.delid)
			net.WriteBool(mismatchinfo.force)
		net.Send(ply)
	end
end

local resettext_color = Color(222,44,44)

function GM:PostPlayerDeath(ply)

	if !APADV.PermaDeath then return end

	local deadplys = APADV.DeadPlys

	deadplys[ply.APADV_STEAMID64] = true

	local remaining
	for k,v in player.Iterator() do
		if !deadplys[v.APADV_STEAMID64] then
			remaining = true
			break
		end
	end

	if !remaining then
		GMAP.SendChatMessage("All players have died. Config will be reloaded.",resettext_color,true)
		if APADV_MAPGROUP then
			timer.Simple(3, function() APADV.LoadCfg() end)
		end
	end
end

function GM:PlayerShouldTakeDamage(ply,attkr)
	if APADV_GODMODE then
		return false
	end
	return true
end

function GM:GetFallDamage(ply,spd)
	if APADV_GODMODE then return 0 end
	return BASEGM:GetFallDamage(ply,spd)
end

function GM:PlayerLoadout(ply)
	if !APADV_WEPS then return true end
	local plyequip = ply.ApAdvWepEquip

	local granted = {}
	for k,v in pairs(APADV_WEPS) do
		if v then
			local give = !APADV_DEFAULTWEPUNEQUIP[k]
			print("give:",give)
			if plyequip != nil and plyequip[k] != nil then give = plyequip[k] end
			if give then
				ply:Give(k)
				granted[k] = true
			end
		end
	end

	for k,v in ipairs(ply:GetWeapons()) do
		local class = v:GetClass()
		if !granted[class] then ply:StripWeapon(class) end
	end

	return true
end

local justchanged
function GM:PlayerAmmoChanged(ply,ammoID,old,new)
	if justchanged or !APADV_AMMOMERGE then return end
	ammodata = APADV_AMMOMERGE[ammoID]
	if ammodata then
		justchanged = true
		for k,v in ipairs(ammodata) do ply:SetAmmo(new,v) end
		justchanged = false
	end
end

local sv_cheats = GetConVar("sv_cheats")

local permhooks = {
	"PlayerSpawnSENT",
	"PlayerSpawnEffect",
	"PlayerSpawnNPC",
	"PlayerSpawnObject",
	"PlayerSpawnProp",
	"PlayerSpawnRagdoll",
	"PlayerSpawnSWEP",
	"PlayerSpawnVehicle",
	"PlayerGiveSWEP"
}

for k,v in ipairs(permhooks) do
	local ogfunc = SBOX[v]
	if ogfunc then
		GM[v] = function (self,ply,...)
			if !sv_cheats:GetBool() then return false end
			return ogfunc(self,ply,...)
		end
	else
		GM[v] = function (self,ply) return sv_cheats:GetBool() end
	end
end

local plymeta = FindMetaTable("Player")

plymeta.ApAdvIsCollector = true
plymeta.ApAdvDoKillFeed = true

APADV_PLYSTATS = APADV_PLYSTATS or {}

function ApAdvPly.UpdateBHop(val)
	if !isbool(val) then return end
	APADV_BHOP = val

	net.Start("apAdv_BHopUpdate")
		net.WriteBool(val)
	net.Broadcast()
end

function ApAdvPly.SetWalkSpeed(val)
	APADV_PLYSTATS.SlowWalkSpeed = val
	for k,v in player.Iterator() do
		v:SetSlowWalkSpeed(val)
	end
end

function ApAdvPly.SetRunSpeed(val)
	APADV_PLYSTATS.WalkSpeed = val
	for k,v in player.Iterator() do
		v:SetWalkSpeed(val)
	end
end

function ApAdvPly.SetSprintSpeed(val)
	APADV_PLYSTATS.RunSpeed = val
	for k,v in player.Iterator() do
		v:SetRunSpeed(val)
	end
end

function ApAdvPly.SetJumpPower(val)
	APADV_PLYSTATS.JumpPower = val
	for k,v in player.Iterator() do
		v:SetJumpPower(val)
	end
end