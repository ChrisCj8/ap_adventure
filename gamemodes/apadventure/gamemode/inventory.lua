local wstr = net.WriteString
local wint = net.WriteInt
local wuint = net.WriteUInt
local wbool = net.WriteBool

function APADV.UpdateEquipInfo(ply,weps)
	local update = ApAdvWeps.UpdateEquip
	local equiptbl = ply.ApAdvWepEquip or {}
	if !weps then
		weps,wepcnt = {},0
		for k,v in pairs(equiptbl) do
			wepcnt = wepcnt+1
			weps[wepcnt] = k
		end
	end
	for k,v in ipairs(weps) do
		local equip = equiptbl[v]
		if equip == nil then
			equip = !APADV_DEFAULTWEPUNEQUIP[v]
		end
		update(ply,v,equip)
	end
end

function APADV.UpdateItemCount(id,count,ply)
	net.Start("ApAdvItemCount")
		wint(id,32)
		wuint(count,32)
	if IsValid(ply) then
		net.Send(ply)
	else
		net.Broadcast()
	end
end

function APADV.UpdateMapItemInfo(ply)
	local sendfunc = IsValid(ply) and net.Send or net.Broadcast
	local iteminfo = APADV_TRACKER and APADV_TRACKER.mapitemsgr
	if !iteminfo then return end
	for gr,v in pairs(iteminfo) do
		for map,iv in pairs(v) do
			for name,id in pairs(iv) do
				net.Start("ApAdvInventoryMapItemInfo")
					wbool(gr != nil)
					if gr then wstr(gr) end
					wbool(map != nil)
					if map then wstr(map) end
					wstr(name)
					wuint(id,32)
				sendfunc(ply)
				gr,map = nil
			end
		end
	end
end

local sendicount = APADV.UpdateItemCount

function APADV.SendItemInfo(ply)
	local sendfunc = IsValid(ply) and net.Send or net.Broadcast
	local weps,wepcnt = {"gmod_camera"}, 1
	net.Start("ApAdvInventoryInit")
		local slotdata = APADV_SLOT.slotData
		wuint(slotdata and slotdata.bhop or 1,2)
	sendfunc(ply)
	
	if APADV.LoadedItemInfo then
		for k,v in pairs(APADV.LoadedItemInfo) do
			for ik,iv in pairs(v) do
				net.Start("ApAdvInventoryItemInfo")
					wstr(k)
					wstr(ik)
					wint(iv.itemID,32)
					--wstr(iv.Type or "")
				sendfunc(ply)
				if iv.Type == "Weapon" then
					wepcnt = wepcnt+1
					weps[wepcnt] = iv.Class
				end
			end
		end
	end

	APADV.UpdateMapItemInfo(ply)

	if APADV_SLOT and APADV_SLOT.Items then
		for k,v in pairs(APADV_SLOT.Items) do
			sendicount(k,#v)
		end
	end

	if IsValid(ply) then
		APADV.UpdateEquipInfo(ply,weps)
	else
		for k,v in player.Iterator() do
			APADV.UpdateEquipInfo(v,weps)
		end
	end
end