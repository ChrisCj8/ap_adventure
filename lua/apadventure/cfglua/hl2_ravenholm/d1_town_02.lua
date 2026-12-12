return {
	PostCfgLoad = function(self)
		ents.FindByName("churchyard_portal")[1]:Fire("Open")

		hook.Add("PlayerCanPickupWeapon",self,function(self, ply,wep)
			if wep:GetName() == "shotgun_throw_shotgun" then
				APADV.SendMapLocation("Gift from Grigori")
				hook.Remove("PlayerCanPickupWeapon",self)
			end
		end)
	end,
	OnFullConnect = function(self)
		local door = ents.FindByName("returndoor")[1]
		if !door then return end
		if APADV_CFGSAV.door then
			door:Fire("Unlock")
			door:Fire("Open")
		else
			hook.Add("AcceptInput","APADV_ReturnDoor",function(ent,input,activator,caller,val) 
				if ent != door and input != "Unlock" then return end
				APADV_CFGSAV.door = true
				hook.Remove("AcceptInput","APADV_ReturnDoor")
			end)
		end
	end,
	CfgUnload = function(self)
		hook.Remove("AcceptInput","APADV_ReturnDoor")
	end
}