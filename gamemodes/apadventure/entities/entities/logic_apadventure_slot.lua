DEFINE_BASECLASS("base_point")

function ENT:Initialize()

end

local function dlfunc(activator,caller,param,kill)
	local plyname = isentity(activator) and activator:IsPlayer() and activator:Nick()
	local funcs
	funcs = {
		ply = function()
			return plyname or "someone"
		end,
		Ply = function()
			return plyname or "Someone"
		end,
		slot = function()
			return APADV_SLOT and APADV_SLOT.slotName or "?"
		end
	}
	local function evalmsg(tag)
		local val = funcs[tag]
		if isfunction(val) then
			val = val()
			funcs[tag] = val
		end
		return val
	end
	APADV.SendDeathLink(isstring(param) and string.gsub(param,"#([_%a][_%w]*)#",evalmsg) or nil,
		plyname or nil,
		kill
	)
end


local inputs = {
	SendMapLocation = function(_,_,param)
		APADV.SendMapLocation(param)
	end,
	SendChat = function(_,_,param)
		APADV_SLOT:SendChatMessage(param)
	end,
	UseExit = function(_,_,param)
		APADV.UseExit(param,false)
	end,
	UseExitOrGoHome = function(_,_,param)
		APADV.UseExit(param,true)
	end,
	SendDeathLink = function(activator,caller,param)
		dlfunc(activator,caller,param)
	end,
	SendDeathLinkAndKillAll = function(activator,caller,param)
		dlfunc(activator,caller,param,true)
	end
}

function ENT:AcceptInput(inName,activator,caller,param)
	if !APADV_SLOT or !APADV_SLOT.Connected then return end
	local infunc = inputs[inName]
	if infunc then
		infunc(activator,caller,param)
		return true
	else
		return false
	end
end