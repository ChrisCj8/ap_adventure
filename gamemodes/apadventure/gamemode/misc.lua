-- gonna start putting random shared code in here that doesn't fit in anywhere else to keep things a little more organized

local splode = string.Explode
local entsbyname = ents.FindByName

function APADV.FireFromString (str)
	local tgt,input,param,delay,refire = unpack(splode("\x1B",str))
	for k,v in ipairs(entsbyname(tgt)) do v:Fire(input,param,delay) end
end