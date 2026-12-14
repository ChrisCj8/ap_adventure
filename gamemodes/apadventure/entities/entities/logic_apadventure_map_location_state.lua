DEFINE_BASECLASS("base_point")

function ENT:Initialize()
	if self.LocName and self.Outputs then
		local locname = self.LocName
		local tracktbl = APADV.MapLocTrackers[locname]
		if !tracktbl then
			tracktbl = {}
			APADV.MapLocTrackers[locname] = tracktbl
		end
		tracktbl[#tracktbl+1] = self.Outputs
	end
	self:Remove()
end

local keyignore = {
	hammerid = true,
	classname = true,
	origin = true,
}

local events = {
	OnChecked = true,
	OnCheckedInitial = true,
	OnCheckedLater = true,
	OnUnchecked = true,
	OnMissing = true
}

function ENT:KeyValue(key,val)
	if keyignore[key] then return end
	if key == "lctn" then
		self.LocName = val
	elseif events[key] then
		local outs = self.Outputs
		if !outs then
			outs = {}
			self.Outputs = outs
		end
		local outtbl = outs[key]
		if !outtbl then
			outtbl = {}
			outs[key] = outtbl
		end
		outtbl[#outtbl+1] = val
	end
end

local firefromstring = APADV.FireFromString 

function APADV.RegisterMapLocationTrackers()
	APADV_MAPLOCTRACKERS = {}
	local toID = APADV_SLOT.location_name_to_id
	for k,v in pairs(APADV.MapLocTrackers) do
		local id = toID[APADV_MAPGROUP.." - "..APADV_MAP.." - "..k]
		local locstate = id and APADV_SLOT.Locations[id] or (!id and nil)
		print(k,id,locstate)
		local events,eventcnt = {},0
		for ik,iv in ipairs(v) do
			PrintTable(iv)
			if locstate == nil then
				local misstbl = iv.OnMissing
				if misstbl then for _,str in ipairs(misstbl) do firefromstring(str) end end
			else
				if locstate then
					local checkinit, check = iv.OnCheckedInitial, iv.OnChecked
					if checkinit then for _,str in ipairs(checkinit) do firefromstring(str) end end
					if check then for _,str in ipairs(check) do firefromstring(str) end end
				else
					local unchecked, check, checklater = iv.OnUnchecked, iv.OnChecked, iv.OnCheckedLater
					if unchecked then for _,str in ipairs(unchecked) do firefromstring(str) end end
					if check then
						for k,v in ipairs(check) do
							eventcnt = eventcnt+1
							events[eventcnt] = v
						end
					end
					if checklater then
						for k,v in ipairs(checklater) do
							eventcnt = eventcnt+1
							events[eventcnt] = v
						end
					end
				end
				
			end
		end
		if id then APADV_MAPLOCTRACKERS[id] = events end
	end
end