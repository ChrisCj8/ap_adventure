return {
	Name = "BunnyHop",
	ID = 3,
	InventoryActions = {
		function(pnl,itm)
			local check = vgui.Create("DCheckBoxLabel",pnl)
			check:SetConVar("apadv_cl_bhop_enable")
			check:SetPos(5,5)
			check:SetDark(true)
			check:SetText("#apadventure.itemui.bhop.enable")
			pnl:SetTall(32)
			function pnl:PerformLayout(w,h)
				check:SetSize(w-10,22)
			end
		end
	},
	InventoryDescription = {"#apadventure.itemui.bhop.desc.base","#apadventure.itemui.bhop.desc.hl2boost"}
}