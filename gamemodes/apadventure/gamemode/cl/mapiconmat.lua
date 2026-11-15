
if APADV.StartMapPnl then APADV.StartMapPnl:Remove() end

local startpnl = vgui.Create("DHTML")
startpnl:SetSize(512,512)
APADV.StartMapPnl = startpnl

startpnl:SetHTML([[
	<head>
		<style>
			body {
				background-size: cover;
				image-rendering: pixelated;
				overflow: hidden;
				padding: 0;
			}
			svg {
				position: fixed;
				bottom: 0;
				left: 0;
			}
		</style>
	</head>
	<body>
		<svg width="128" height="64" viewBox="0 0 128 64" version="1.1"
			xmlns:sodipodi="http://sodipodi.sourceforge.net/DTD/sodipodi-0.dtd"
			xmlns="http://www.w3.org/2000/svg"
			xmlns:svg="http://www.w3.org/2000/svg">
			<path
				style="stroke-width:2;paint-order:stroke fill markers;stroke:#000000;stroke-opacity:1;fill:#ffffff;fill-opacity:1"
				d="M 32,4 60,32 H 48 V 60 H 38 c 0,-5.333333 0,-10.666667 0,-16 H 26 V 60 H 16 V 32 H 4 Z"
				sodipodi:nodetypes="cccccccccccc" />
			<path
				style="stroke-width:2;fill:#ffffff;fill-opacity:1;stroke-dasharray:none;stroke:#000000;stroke-opacity:1;paint-order:stroke fill markers"
				d="M 94,46 H 78 v -4 l -8,9 8,9 V 56 H 94 C 107.25483,56 118,45.254834 118,32 118,18.745166 107.25483,8 94,8 H 70 v 10 h 24 c 0,0 14,0 14,14 0,14 -14,14 -14,14 z"
				sodipodi:nodetypes="cccccccsccccsc" />
		</svg>
	</body>
]])
startpnl:Hide()

function startpnl:OnFinishLoadingDocument()
	self:UpdateHTMLTexture()
	timer.Create("APADV_StartMapPnlAwaitMatLoad",.5,0,function()
		local pnlmat = startpnl:GetHTMLMaterial()
		if !pnlmat then return end
		timer.Remove("APADV_StartMapPnlAwaitMatLoad")

		APADV.StartMapPnlMat = pnlmat

		local mdlmat = Material("apadventure/models/image")
		mdlmat:SetTexture("$basetexture",pnlmat:GetString("$basetexture"))
		mdlmat:Recompute()
	end)
end

function startpnl:SetMapIcon(map)
	-- these next lines are fucking disgusting
	self:QueueJavascript([[
		document.body.setAttribute("style","background-image: url('asset://garrysmod/maps/thumb/]]..
		(file.Exists("maps/thumb/"..map..".png","GAME") and map or "noicon")..[[.png')")
	]])
	timer.Simple(1,function() self:UpdateHTMLTexture() end)
end

if APADV.StartMap then timer.Simple(1,function() startpnl:SetMapIcon(APADV.StartMap) end) end

net.Receive("ApAdvStartMapInfo",function()
	local map = net.ReadString()
	APADV.StartMap = map
	timer.Simple(1,function() startpnl:SetMapIcon(map) end)
end)