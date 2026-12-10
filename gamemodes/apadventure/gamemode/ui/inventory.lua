APADV.InventoryItemInfo = APADV.InventoryItemInfo or {}
local iteminfo = APADV.InventoryItemInfo
APADV.WeaponInfo = APADV.WeaponInfo or {}
local wepinfo = APADV.WeaponInfo
APADV.MapItemInfo = APADV.MapItemInfo or {}
local mapiteminfo = APADV.MapItemInfo

local mkui = vgui.Create
local locstr = language.GetPhrase
local max = math.max

local function getextension(txt)
	if !isstring(txt) then return end
	local i = 0
	local char, dot
	repeat
		i = i+1
		char = txt[i]
		if char == "." then dot = i end
	until char == ""
	if !dot then return "" end
	return string.sub(txt,dot+1,-1)
end

local function basetbls(bhop)
	local lookup, baseinfo, wepinfo = {},{},{}
	for k,v in ipairs(file.Find("gamemodes/apadventure/gamemode/baseitm/*.lua","GAME")) do
		local idef = include("apadventure/gamemode/baseitm/"..v)
		if idef then
			local entry = {
				idef = idef,
				id = id,
				free = idef.FreeItem
			}
			local id = idef.ID
			if id then lookup[id] = entry end
			if idef.Type == "Weapon" and idef.Class then
				wepinfo[idef.Class] = entry
			end
			baseinfo[idef.Name or v] = entry
		end
	end
	if bhop == 1 then
		baseinfo.BunnyHop = nil
	elseif bhop == 3 then
		baseinfo.BunnyHop.free = true
	end
	return { ["Base Items"] = {
		Items = baseinfo
	}}, lookup, wepinfo
end

APADV.ItemLookup = APADV.ItemLookup or basetbls()
local itmlookup = APADV.ItemLookup

local rstr = net.ReadString
local rint = net.ReadInt
local ruint = net.ReadUInt
local rbool = net.ReadBool

net.Receive("ApAdvInventoryInit",function()
	local bhop = ruint(2)
	if IsValid(APADV.InventoryPnl) then APADV.InventoryPnl:Close() end
	iteminfo, itmlookup, wepinfo = basetbls(bhop)
	APADV.InventoryItemInfo = iteminfo
	APADV.ItemLookup = itmlookup
	APADV.WeaponInfo = wepinfo
end)

local isfile = file.Exists

net.Receive("ApAdvInventoryItemInfo",function()
	local set, name, id = rstr(), rstr(), rint(32)
	local settbl = iteminfo[set]
	local setpath = "apadventure/itemsets/"..set
	if !settbl then
		local setlua = setpath..".lua"
		settbl = isfile(setlua,"lcl") and include(setlua) or {}
		settbl.Items = {}
		iteminfo[set] = settbl
	end
	local itempath = setpath.."/"..name..".lua"
	local idef = isfile(itempath,"lcl") and include(itempath) or nil
	local entry = {
		id = id,
		idef = idef,
	}
	settbl.Items[name] = entry
	local type = idef and idef.Type or ""
	itmlookup[id] = entry

	local typehandle = {
		Weapon = function()
			local class = idef.Class
			if !class then ErrorNoHalt("Could not find a class name defined for weapon item "..name.." from set "..set..".") return end
			wepinfo[class] = entry
			entry.IsWep = true
		end
	}

	local handler = typehandle[type]
	if handler then handler() end
end)

local lastgr, lastmap
net.Receive("ApAdvInventoryMapItemInfo",function()
	if rbool() then lastgr = rstr() end
	if rbool() then lastmap = rstr() end
	local name, id = rstr(), ruint(32)
	local gr = mapiteminfo[lastgr]
	if !gr then
		gr = {}
		mapiteminfo[lastgr] = gr
	end
	local map = gr[lastmap]
	if !map then
		map = {}
		gr[lastmap] = map
	end
	local tbl = {
		id = id
	}
	map[name] = tbl
	itmlookup[id] = tbl
end)

net.Receive("ApAdvItemCount",function()
	local id, count = rint(32), ruint(32)
	local itbl = itmlookup[id]
	if itbl then itbl.Count = count end
	local inv = APADV.InventoryPnl
	if !IsValid(inv) then return end
	ln = inv.ActItemLookup[id]
	if ln then
		ln.cntlbl:SetText("x "..(count))
	end
end)

function APADV.SetWepEquip(wep,state)
	net.Start("ApAdvSetWepEquip")
		net.WriteString(wep)
		net.WriteBool(state)
	net.SendToServer()
end

net.Receive("ApAdvSetWepEquip",function()
	local wep, state = net.ReadString(), net.ReadBool()
	local weptbl = wepinfo[wep]
	if weptbl then weptbl.Equipped = state end
	local inv = APADV.InventoryPnl
	if !IsValid(inv) then return end
	local pnl = inv.EquipActLookup[wep]
	if pnl then pnl:OnEquipUpdate(state,wep) end
end)

local function voidfunc() end

local function catadd(self,itm)
	itm:SetParent(self)
	itm:DockMargin(0,0,0,5)
	itm:Dock(TOP)
end

local function imageicon(path,base)
	local pnl = mkui("DImage",base)
	pnl:SetImage(path,"archipelago/ap64.png")
	return pnl
end

local iconfuncs = {
	mdl = function(path,base)
		local pnl = mkui("ModelImage",base)
		pnl:SetModel(path)
		return pnl
	end,
	png = imageicon,
	vtf = imageicon,
	vmt = imageicon,
}

local function makeitempnl(parent,grname,gr,itmname,itm)
	local base = mkui("DPanel",parent)
	base.ItemTable = itm
	base.RowHeight,base.BaseHeight = 74,74
	local idef = itm.idef
	base:SetSize(200,74)
	local idef = itm.idef
	local icon

	local iconpath = idef.Icon
	local iconext = iconpath and getextension(iconpath)

	local iconfunc = iconext and iconfuncs[iconext]
	if iconfunc then icon = iconfunc(iconpath,base) end

	local namelbl = mkui("DLabel",base)
	namelbl:SetPos(74,5)
	namelbl:SetDark(true)
	namelbl:SetFont("Trebuchet18")
	namelbl:SetText(idef and idef.Name or itmname or "?")

	if !itm.free then
	local cntlbl = mkui("DLabel",base)
		cntlbl:SetPos(5,37)
		cntlbl:SetDark(true)
		cntlbl:SetSize(64,32)
		cntlbl:SetFont("Trebuchet18")
		cntlbl:SetText("x "..(itm.Count or "0"))
		cntlbl:SetContentAlignment(3)
		cntlbl:SetZPos(100)
		base.cntlbl = cntlbl
	end
	base.namelbl = namelbl

	local dodesc = tobool(idef.InventoryDescription)
	local actcat = mkui("DCollapsibleCategory",base)
	actcat:SetLabel("#apadventure.inventory.item.act")

	local descitms, desccnt = {},0

	local actions, actcnt = {},0
	local equipacts, equipactcnt = {},0
	local countfuncs, countfunccnt = {},0

	if idef then
		if idef.Type == "Weapon" then
			local classname = idef.Class
			local wepclass = classname and baseclass.Get(classname)
			if wepclass then
				if !icon then
					local model = wepclass.WorldModel
					if model then
						icon = mkui("ModelImage",base)
						icon:SetModel(model)
					end
				end

				if !dodesc and wepclass.Purpose != "" or wepclass.Author != "" or wepclass.Instructions != "" then
					dodesc = true
				end
			end

			local equippnl = mkui("DPanel",actcat)
			catadd(actcat,equippnl)
			equippnl:SetTall(32)
			local equipbtn = mkui("DImageButton",equippnl)
			equipbtn:SetSize(16,16)
			equipbtn:SetPos(5,8)
			equipbtn:SetImage(itm.Equipped and "icon16/tick.png" or "icon16/cross.png")
			function equipbtn:DoClick()
				APADV.SetWepEquip(classname,!itm.Equipped)
			end
			local equiplbl = mkui("DLabel",equippnl)
			equiplbl:SetDark(true)
			equiplbl:SetText("#apadventure.inventory.item.wep.equip")
			equiplbl:SetPos(26,5)
			function equippnl:OnEquipUpdate(state,wep,parent)
				equipbtn:SetImage(state and "icon16/tick.png" or "icon16/cross.png")
			end
			if !itm.free then
				equipbtn:SetEnabled(itm.Count and itm.Count != 0)
				function equippnl:OnCountUpdate(count,parent)
					equipbtn:SetEnabled(count)
				end
				countfunccnt = countfunccnt + 1
				countfuncs[countfunccnt] = equippnl
			end
			function equippnl:PerformLayout(w,h)
				equiplbl:SetSize(w-31,22)
			end
			
			actcnt = actcnt + 1
			actions[actcnt] = equippnl
			equipactcnt = equipactcnt + 1
			equipacts[equipactcnt] = equippnl

			local bindpnl = mkui("DPanel")
			catadd(actcat,bindpnl)
			bindpnl:SetTall(32)
			local bindbtn = mkui("DImageButton",bindpnl)
			bindbtn:SetSize(16,16)
			bindbtn:SetPos(5,8)
			bindbtn:SetImage("icon16/keyboard_add.png")
			function bindbtn:DoClick()
				APADV.BindPopup({
					type = "wep",
					wep = classname
				})
			end
			local bindlbl = mkui("DLabel",bindpnl)
			bindlbl:SetDark(true)
			bindlbl:SetText("#apadventure.inventory.item.wep.bind")
			bindlbl:SetPos(26,5)
			function bindpnl:PerformLayout(w,h)
				bindlbl:SetSize(w-31,22)
			end
			actcnt = actcnt + 1
			actions[actcnt] = bindpnl
		end
		if idef.InventoryActions then
			for k,v in ipairs(idef.InventoryActions) do
				local pnl = mkui("DPanel")
				catadd(actcat,pnl)
				v(pnl,itm)
				if pnl.OnCountUpdate then
					countfunccnt = countfunccnt+1
					countfuncs[countfunccnt] = pnl
				end
				if pnl.OnEquipUpdate then
					equipactcnt = equipactcnt+1
					equipacts[equipactcnt] = pnl
				end
				actcnt = actcnt + 1
				actions[actcnt] = pnl
			end
		end
	end

	if equipacts[2] then
		function base:OnEquipUpdate(state,wep)
			for k,v in ipairs(equipacts) do
				v:OnEquipUpdate(state,wep,self)
			end
		end
	elseif equipacts[1] then
		local act = equipacts[1]
		function base:OnEquipUpdate(state,wep)
			act:OnEquipUpdate(state,wep,self)
		end
	end

	if countfuncs[2] then
		function base:OnEquipUpdate(count)
			if self.cntlbl then self.cntlbl:SetText("x "..(count)) end
			for k,v in ipairs(countfuncs) do
				v:OnEquipUpdate(count,self)
			end
		end
	elseif countfuncs[1] then
		local act = countfuncs[1]
		function base:OnCountUpdate(state,wep)
			act:OnCountUpdate(state,wep,self)
		end
	end

	if !icon then
		icon = mkui("DImage",base)
		icon:SetImage("archipelago/ap64.png")
	end
	icon:SetPos(5,5)
	icon:SetSize(64,64)
	icon:SetZPos(99)

	local desccat = dodesc and mkui("DCollapsibleCategory",base) or nil
	if desccat then
		desccat:SetExpanded(false)
		desccat:SetLabel("#apadventure.inventory.item.desc")
		function desccat:OnToggle()
			function addtext(txt)
				local lbl = mkui("DLabel",desccat)
				lbl:SetText(txt)
				lbl:SetDark(true)
				lbl:DockMargin(5,5,5,0)
				lbl:Dock(TOP)
				lbl:SetWrap(true)
				lbl:SetAutoStretchVertical(true)
				return lbl
			end

			if idef then
				local class = idef.Class
				class = class and baseclass.Get(class)
				if class then
					local head = addtext("#apadventure.inventory.item.desc.spawnmenu")
					head:SetFont("Trebuchet18")
					local author, purpose, instruct = class.Author, class.Purpose, class.Instructions
					if isstring(author) and author != "" then
						addtext(locstr("#apadventure.inventory.item.desc.author")..locstr(author))
					end
					if isstring(purpose) and purpose != "" then
						addtext(locstr(purpose))
					end
					if isstring(instruct) and instruct != "" then
						addtext(locstr(instruct))
					end
				end
				local invdesc = idef.InventoryDescription
				if invdesc then
					local aplbl = addtext("#apadventure.inventory.item.desc.ap")
					aplbl:SetFont("Trebuchet18")
					if isstring(invdesc) then
						addtext(invdesc)
					elseif istable(invdesc) then
						for k,v in ipairs(invdesc) do
							if isstring(v) then
								addtext(v)
							end
						end
					end
				end
			end

			self.OnToggle = voidfunc
		end
	end

	if actcnt == 0 then actcat:Remove(); actcat = nil end

	function base:PerformLayout(w,h)
		local lblw = w-79
		namelbl:SetSize(lblw,22)
		local curh = 30
		if desccat then
			desccat:SetPos(74,curh)
			desccat:SetWide(lblw)
			curh = curh + (desccat:GetExpanded() and 5 or 1) + desccat:GetTall()
		end
		if actcat then
			actcat:SetPos(74,curh)
			actcat:SetWide(lblw)
			curh = curh + actcat:GetTall()
		end
		curh = max(curh+5,74)
		self.BaseHeight = curh
		self:GetParent():InvalidateLayout()
	end
	return base
end

local function mapitmpnllayout(self,w,h)
	self.lbl:SetSize(w-45,20)
end

local function makemapitempnl(name,tbl,prnt)
	local pnl = mkui("DPanel",prnt)
	pnl:Dock(TOP)
	pnl:SetSize(50,30)
	pnl:DockMargin(5,5,5,0)
	local lbl = mkui("DLabel",pnl)
	lbl:SetPos(50,5)
	lbl:SetSize(40,20)
	lbl:SetText(name)
	lbl:SetDark(true)
	pnl.lbl = lbl
	local cntlbl = mkui("DLabel",pnl)
	cntlbl:SetSize(40,20)
	cntlbl:SetPos(5,5)
	cntlbl:SetText("x "..(tbl.Count or 0))
	cntlbl:SetDark(true)
	pnl.cntlbl = cntlbl
	pnl.PerformLayout = mapitmpnllayout
	return pnl
end

function APADV.MakeInventoryPnl(window)
	local actnpnl = mkui("DPanel")
	actnpnl:SetPaintBackground(false)
	APADV.InventoryPnl = actnpnl

	local misscheck = mkui("DCheckBoxLabel",actnpnl)
	misscheck:SetPos(0,0)
	misscheck:SetText("#apadventure.inventory.showmissing")
	misscheck:SetDark(true)

	local actnlist = mkui("DScrollPanel",actnpnl)
	actnlist:SetPos(0,25)
	local actncanv = actnlist:GetCanvas()

	local allactitmpnls, allitempnlcnt = {},0
	local sorteditmpnls, sortedpnlcnt = {},0
	local actitmlookup, equipacts = {},{}
	actnpnl.ActItemLookup = actitmlookup
	actnpnl.EquipActLookup = equipacts

	for k,v in pairs(APADV.InventoryItemInfo) do
		local title = mkui("DLabel",actncanv)
		title:SetFont("DermaLarge")
		title:SetText(v.Name or k)
		local itms, itmcnt = {}, 0
		local grtbl = {
			itms = itms,
			title = title
		}

		for ik,iv in pairs(v.Items) do
			local pnl = makeitempnl(actncanv,k,v,ik,iv)
			itmcnt = itmcnt + 1
			itms[itmcnt] = pnl
			allitempnlcnt = allitempnlcnt + 1
			allactitmpnls[allitempnlcnt] = pnl
			if iv.id then actitmlookup[iv.id] = pnl end
			if isfunction(pnl.OnEquipUpdate) then
				local wep = iv.idef and iv.idef.Class
				if wep then equipacts[wep] = pnl end
			end
		end
		if itmcnt != 0 then
			sortedpnlcnt = sortedpnlcnt + 1
			sorteditmpnls[sortedpnlcnt] = grtbl
		end
	end

	local mapitmtitle = mkui("DLabel",actncanv)
	mapitmtitle:SetFont("DermaLarge")
	mapitmtitle:SetText("#apadventure.inventory.mapitms")

	local grpnls, grpnlcnt = {},0

	local invalscrl = function(self)
		timer.Simple(self:GetAnimTime(),function()
			actnlist:ScrollToChild(self)
		end)
	end

	for k,gr in SortedPairs(mapiteminfo) do
		local grpnl = mkui("DCollapsibleCategory",actncanv)
		grpnl:SetLabel(k)
		grpnlcnt = grpnlcnt + 1
		grpnls[grpnlcnt] = grpnl
		grpnl.OnToggle = invalscrl
		for ik,map in SortedPairs(gr) do
			local mappnl = mkui("DCollapsibleCategory",grpnl)
			mappnl:Dock(TOP)
			mappnl:DockMargin(5,0,5,0)
			mappnl:SetLabel(ik)
			mappnl.OnToggle = invalscrl
			--local itmpnls, itmpnlcnt = {},0
			for iik,itm in SortedPairs(map) do
				local itmpnl = makemapitempnl(iik,itm,mappnl)
				if itm.id then actitmlookup[itm.id] = itmpnl end
				--itmpnlcnt = itmpnlcnt + 1
				--itmpnls[itmpnlcnt] = itmpnl
			end
		end
	end

	local function evalhidden()
		local miss = misscheck:GetChecked()
		for k,v in ipairs(sorteditmpnls) do
			local viscnt = 0
			for ik,iv in ipairs(v.itms) do
				local itm = iv.ItemTable
				if miss or (itm and itm.free or (itm.Count and itm.Count != 0)) then
					iv:SetVisible(true)
					viscnt = viscnt + 1
				else
					iv:SetVisible(false)
				end
			end
			v.title:SetVisible(viscnt != 0)
		end
		actncanv:InvalidateLayout()
	end

	misscheck.OnChange = evalhidden

	evalhidden()

	function actncanv:PerformLayout(w,h)
		local curh = 5
		local iw = w-10
		local entryamt = max((w-w%350)/350,1)
		local multi = entryamt != 1
		local entryw = !multi and iw or (iw-(entryamt-1)*5)/entryamt
		local entryoffset = entryw+5
		for k,v in ipairs(sorteditmpnls) do
			local title = v.title
			if title:IsVisible() then
				title:SetSize(iw,32)
				title:SetPos(5,curh)
				curh = curh + 37
				local nr = 0
				local tallest = 74
				local row = {}
				for ik,iv in ipairs(v.itms) do
					if iv:IsVisible() then
						iv:SetPos(5+entryoffset*nr,curh)
						iv:SetWide(entryw)
						if multi then
							tallest = max(iv.BaseHeight,tallest)
							nr = nr + 1
							row[nr] = iv
							if nr == entryamt then
								curh = curh + 5 + tallest
								for k,v in ipairs(row) do 
									v.RowHeight = tallest
									v:SetTall(tallest)
								end
								tallest = 74
								nr = 0
								row = {}
							end
						else
							iv:SetTall(iv.BaseHeight)
							curh = curh + 5 + iv.BaseHeight
							iv.RowHeight = 74
						end
					end
				end
				curh = curh + 5
				if nr != 0 then 
					curh = curh + tallest
					for k,v in ipairs(row) do 
						v.RowHeight = tallest
						v:SetTall(tallest)
					end
				end
			end
		end
		curh = curh + 5
		mapitmtitle:SetPos(5,curh)
		mapitmtitle:SetSize(iw,32)
		curh = curh + 37
		for k,v in ipairs(grpnls) do
			v:SetPos(5,curh)
			v:SetWide(iw)

			curh = curh + v:GetTall()
		end
	end

	function actnpnl:PerformLayout(w,h)
		misscheck:SetSize(w,22)
		actnlist:SetSize(w,h-25)
	end

	return actnpnl
end