APADV_WEPS = APADV_WEPS or APADV.GetBaseWepTbl()
APADV_DEFAULTWEPUNEQUIP = APADV_DEFAULTWEPUNEQUIP or APADV.GetBaseUnequipTbl()

ApAdvWeps = ApAdvWeps or {}

local sv_cheats = GetConVar("Sv_cheats")

function GM:PlayerCanPickupWeapon(ply,wep)
	if APADV_TESTMODE and sv_cheats:GetBool() then return true end
	local class = wep:GetClass()
	local canpick = APADV_WEPS[class]
	if canpick then
		local plyequip = ply.ApAdvWepEquip
		if plyequip and plyequip[class] != nil then
			canpick = plyequip[class]
		else
			canpick = !APADV_DEFAULTWEPUNEQUIP[class]
		end
	end
	if !canpick then
		local ammo = wep:GetPrimaryAmmoType()
		if ammo > 0 then
			ply:GiveAmmo(wep:Clip1(),ammo)
		end
		ammo = wep:GetSecondaryAmmoType()
		if ammo > 0 then
			ply:GiveAmmo(wep:Clip2(),ammo)
		end
		wep:Remove()
	end
	return canpick
end

ApAdvWeps.OnEquip = {}

function GM:WeaponEquip(wep,ply)
	local onequip = ApAdvWeps.OnEquip[wep:GetClass()]
	if onequip then
		onequip(wep,ply)
	end
end

function ApAdvWeps.SetAvailable(class,available)
	APADV_WEPS[class] = available
	for k,v in player.Iterator() do
		if available then
			v:Give(class)
		else
			v:StripWeapon(class)
		end
	end
end

function ApAdvWeps.UpdateEquip(ply,wep,equip)
	net.Start("ApAdvSetWepEquip")
		net.WriteString(wep)
		net.WriteBool(equip)
	net.Send(ply)
end

net.Receive("ApAdvSetWepEquip",function(len,ply)
	local wep, state = net.ReadString(), net.ReadBool()
	local equiptbl = ply.ApAdvWepEquip
	if equiptbl then
		if state and !APADV_DEFAULTWEPUNEQUIP[wep] then
			equiptbl[wep] = nil
		else
			equiptbl[wep] = state
		end
	else
		if state and !APADV_DEFAULTWEPUNEQUIP[wep] then return end
		ply.ApAdvWepEquip = { [wep] = state }
	end
	local haswep = IsValid(ply:GetWeapon(wep))
	if state and !haswep then
		ply:Give(wep,true)
	elseif !state and haswep then
		ply:StripWeapon(wep)
	end
	if state != haswep then
		ApAdvWeps.UpdateEquip(ply,wep,state)
	end
end)