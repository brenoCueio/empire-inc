--!strict
--[[
	ExpandController: modo "Expandir território".

	- Câmera livre vista de cima (mesma do modo Construir).
	- Cada parcela ganha uma camada colorida com o estado:
	    dourado = sua • verde = à venda agora • cinza = bloqueada (compre uma
	    vizinha antes) • roxo = premium (Game Pass, sem sorteio).
	- Tocar numa parcela verde abre a confirmação com preço, medidas e saldo
	  depois da compra; o servidor valida tudo de novo (posse, vizinhança, saldo).
	- Andar também pede confirmação.
	- Tocar numa parcela roxa ou num Game Pass mostra o que ele libera, com um
	  volume 3D em cima de cada parcela. A compra em si fica na loja premium.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local Passes = require(ReplicatedStorage.Shared.Config.Passes)
local EstateLogic = require(ReplicatedStorage.Shared.Logic.EstateLogic)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Territory = require(script.Parent.Parent.Territory)
local PremiumController = require(script.Parent.PremiumController)
local BuildCamera = require(script.Parent.Parent.UI.BuildCamera)
local HelpButton = require(script.Parent.Parent.UI.HelpButton)
local Theme = require(script.Parent.Parent.UI.Theme)

local ExpandController = {}

local player = Players.LocalPlayer

local STATE_COLORS: { [string]: Color3 } = {
	owned = Color3.fromRGB(255, 196, 61),
	available = Color3.fromRGB(76, 201, 122),
	blocked = Color3.fromRGB(120, 126, 140),
	maxed = Color3.fromRGB(120, 126, 140),
	premium = Color3.fromRGB(160, 96, 240),
}
local PASS_ORDER = { "expansionI", "expansionII", "skyscraper" }

local gui: ScreenGui
local panel: Frame
local titleLabel: TextLabel
local hintLabel: TextLabel
local floorsLabel: TextLabel
local floorButton: TextButton
local floorNote: TextLabel
local passesTitle: TextLabel
local passCards: { [string]: { frame: Frame, name: TextLabel, desc: TextLabel, buy: TextButton } } =
	{}
local exitButton: TextButton
local confirm: Frame
local confirmText: TextLabel
local confirmBuy: TextButton
local confirmCancel: TextButton

local overlay: Folder? = nil
local tiles: { [string]: { part: Part, label: TextLabel } } = {}
-- O que a confirmação está mostrando.
type Choice = {
	kind: "parcel" | "floor" | "pass" | "note",
	px: number?,
	pz: number?,
	pass: string?,
	price: number?,
	number: number?,
}
local selected: Choice? = nil
local volumes: Folder? = nil
local choose: (Choice?) -> ()
local connections: { RBXScriptConnection } = {}

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function money(n: number): string
	return Format.money(n, ClientState.locale())
end

local function passFor(px: number, pz: number): string?
	local key = EstateLogic.key(px, pz)
	for passKey, list in Estate.PREMIUM_PARCEL_PASSES do
		if table.find(list, key) then
			return passKey
		end
	end
	return nil
end

local function ownsPass(key: string): boolean
	local state = ClientState.get()
	local e = state and state.estate
	return e ~= nil and table.find(e.passes or {}, key) ~= nil
end

-- ------------------------------------------------------------------ interface

local function buildGui(parent: Instance)
	gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "EmpireExpand"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.DisplayOrder = 4
	gui.Parent = parent

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -12, 0, 12)
	panel.Size = UDim2.new(0.34, 0, 1, -24)
	panel.BackgroundColor3 = Theme.colors.background
	panel.BackgroundTransparency = 0.05
	Theme.corner(panel, 14)
	Theme.stroke(panel)
	panel.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(240, 0)
	limit.MaxSize = Vector2.new(340, math.huge)
	limit.Parent = panel

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Scroll"
	-- Deixa espaço embaixo para o botão Sair, que fica sempre visível.
	scroll.Size = UDim2.new(1, 0, 1, -(Theme.TOUCH_MIN + 16))
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 4
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.Parent = panel
	Theme.padding(scroll, 12)
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 8)
	list.Parent = scroll

	titleLabel = Theme.label(scroll, "Title", 20, Theme.fonts.title, Theme.colors.gold)
	titleLabel.LayoutOrder = 1
	titleLabel.Size = UDim2.new(1, -50, 0, 26)
	local help = HelpButton.new(panel, "land")
	help.AnchorPoint = Vector2.new(1, 0)
	help.Position = UDim2.new(1, -12, 0, 6)

	hintLabel = Theme.label(scroll, "Hint", 14, Theme.fonts.body, Theme.colors.textMuted)
	hintLabel.LayoutOrder = 2
	hintLabel.Size = UDim2.fromScale(1, 0)
	hintLabel.AutomaticSize = Enum.AutomaticSize.Y

	-- Legenda de cores.
	local legend = Instance.new("Frame")
	legend.Name = "Legend"
	legend.LayoutOrder = 3
	legend.BackgroundTransparency = 1
	legend.Size = UDim2.fromScale(1, 0)
	legend.AutomaticSize = Enum.AutomaticSize.Y
	legend.Parent = scroll
	local legendGrid = Instance.new("UIGridLayout")
	legendGrid.CellSize = UDim2.new(0.5, -4, 0, 20)
	legendGrid.CellPadding = UDim2.fromOffset(8, 4)
	legendGrid.SortOrder = Enum.SortOrder.LayoutOrder
	legendGrid.Parent = legend
	for index, state in { "owned", "available", "blocked", "premium" } do
		local row = Instance.new("Frame")
		row.Name = state
		row.LayoutOrder = index
		row.BackgroundTransparency = 1
		row.Parent = legend
		local dot = Instance.new("Frame")
		dot.Size = UDim2.fromOffset(14, 14)
		dot.Position = UDim2.fromOffset(0, 3)
		dot.BackgroundColor3 = STATE_COLORS[state]
		Theme.corner(dot, 7)
		dot.Parent = row
		local label = Theme.label(row, "Label", 13, Theme.fonts.body, Theme.colors.text)
		label.Position = UDim2.fromOffset(20, 0)
		label.Size = UDim2.new(1, -20, 1, 0)
		label.TextScaled = true
	end

	floorsLabel = Theme.label(scroll, "Floors", 16, Theme.fonts.bold)
	floorsLabel.LayoutOrder = 4
	floorsLabel.Size = UDim2.new(1, 0, 0, 22)

	floorButton = Theme.button(scroll, "BuyFloor", Theme.colors.action)
	floorButton.LayoutOrder = 5
	floorButton.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	floorButton.TextScaled = true
	floorButton.Activated:Connect(function()
		local state = ClientState.get()
		local e = state and state.estate
		if e and e.nextFloorNumber and e.nextFloorPrice then
			choose({ kind = "floor", number = e.nextFloorNumber, price = e.nextFloorPrice })
		end
	end)

	floorNote = Theme.label(scroll, "FloorNote", 13, Theme.fonts.body, Theme.colors.textMuted)
	floorNote.LayoutOrder = 6
	floorNote.Size = UDim2.fromScale(1, 0)
	floorNote.AutomaticSize = Enum.AutomaticSize.Y

	passesTitle = Theme.label(scroll, "PassesTitle", 16, Theme.fonts.bold, Theme.colors.gold)
	passesTitle.LayoutOrder = 7
	passesTitle.Size = UDim2.new(1, 0, 0, 22)

	for index, key in PASS_ORDER do
		local frame = Instance.new("Frame")
		frame.Name = key
		frame.LayoutOrder = 7 + index
		frame.BackgroundColor3 = Theme.colors.panel
		frame.Size = UDim2.fromScale(1, 0)
		frame.AutomaticSize = Enum.AutomaticSize.Y
		Theme.corner(frame, 10)
		Theme.padding(frame, 10)
		frame.Parent = scroll
		local fl = Instance.new("UIListLayout")
		fl.SortOrder = Enum.SortOrder.LayoutOrder
		fl.Padding = UDim.new(0, 4)
		fl.Parent = frame
		local name = Theme.label(
			frame,
			"Name",
			15,
			Theme.fonts.bold,
			STATE_COLORS.premium:Lerp(Color3.new(1, 1, 1), 0.35)
		)
		name.LayoutOrder = 1
		name.Size = UDim2.new(1, 0, 0, 20)
		local desc = Theme.label(frame, "Desc", 13, Theme.fonts.body, Theme.colors.textMuted)
		desc.LayoutOrder = 2
		desc.Size = UDim2.fromScale(1, 0)
		desc.AutomaticSize = Enum.AutomaticSize.Y
		local buy = Theme.button(frame, "Buy", Color3.fromRGB(112, 64, 190))
		buy.LayoutOrder = 3
		buy.Size = UDim2.new(1, 0, 0, 38)
		buy.Activated:Connect(function()
			choose({ kind = "pass", pass = key })
		end)
		passCards[key] = { frame = frame, name = name, desc = desc, buy = buy }
	end

	exitButton = Theme.button(panel, "Exit", Theme.colors.panelLight)
	exitButton.AnchorPoint = Vector2.new(0.5, 1)
	exitButton.Position = UDim2.new(0.5, 0, 1, -8)
	exitButton.Size = UDim2.new(1, -24, 0, Theme.TOUCH_MIN)
	Theme.onPress(exitButton, function()
		Mode.set("play")
	end)

	-- Confirmação de compra (embaixo, no meio da área livre à esquerda do painel).
	confirm = Instance.new("Frame")
	confirm.Name = "Confirm"
	confirm.AnchorPoint = Vector2.new(0.5, 1)
	confirm.Position = UDim2.new(0.33, 0, 1, -16)
	confirm.Size = UDim2.fromOffset(340, 0)
	confirm.AutomaticSize = Enum.AutomaticSize.Y
	confirm.BackgroundColor3 = Theme.colors.background
	confirm.Visible = false
	Theme.corner(confirm, 14)
	Theme.stroke(confirm)
	Theme.padding(confirm, 12)
	confirm.Parent = gui
	local cl = Instance.new("UIListLayout")
	cl.SortOrder = Enum.SortOrder.LayoutOrder
	cl.Padding = UDim.new(0, 8)
	cl.Parent = confirm
	confirmText = Theme.label(confirm, "Text", 16, Theme.fonts.bold)
	confirmText.LayoutOrder = 1
	confirmText.Size = UDim2.fromScale(1, 0)
	confirmText.AutomaticSize = Enum.AutomaticSize.Y
	confirmText.TextXAlignment = Enum.TextXAlignment.Center
	local row = Instance.new("Frame")
	row.LayoutOrder = 2
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	row.Parent = confirm
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.Padding = UDim.new(0, 8)
	rl.Parent = row
	confirmBuy = Theme.button(row, "Buy", Theme.colors.action)
	confirmBuy.Size = UDim2.new(0.6, -4, 1, 0)
	confirmCancel = Theme.button(row, "Cancel", Theme.colors.panelLight)
	confirmCancel.Size = UDim2.new(0.4, -4, 1, 0)
	confirmBuy.Activated:Connect(function()
		local c = selected
		choose(nil)
		if not c then
			return
		elseif c.kind == "parcel" then
			Net.fire("BuyParcel", c.px, c.pz, c.price)
		elseif c.kind == "floor" then
			Net.fire("BuyFloor", c.number)
		elseif c.kind == "pass" and c.pass then
			Mode.set("play")
			PremiumController.open("expansions")
			PremiumController.detail(c.pass)
		end
	end)
	confirmCancel.Activated:Connect(function()
		choose(nil)
	end)
end

-- ------------------------------------------------------------------ camada das parcelas

local function clearVolumes()
	if volumes then
		volumes:Destroy()
	end
	volumes = nil
end

-- Caixa translúcida em cima de cada parcela, do andar `from` até o `to`
-- (1 = térreo): mostra no terreno o espaço que a compra libera.
local function showVolumes(keys: { string }, from: number, to: number, color: Color3)
	clearVolumes()
	local spec = Territory.spec()
	if not spec then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "EmpireExpandPreview"
	local side = EstateLogic.area(1, Estate)
	local height = (to - from + 1) * Estate.FLOOR_HEIGHT
	local base = Territory.SURFACE_Y + (from - 1) * Estate.FLOOR_HEIGHT
	for _, key in keys do
		local px, pz = string.match(key, "^(%d+),(%d+)$")
		local x, z = City.parcelCenter(spec, tonumber(px) or 0, tonumber(pz) or 0, Estate)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = color
		p.Transparency = 0.75
		p.Size = Vector3.new(side - 2, height, side - 2)
		p.CFrame = CFrame.new(x, base + height / 2, z) * CFrame.Angles(0, City.yaw(spec), 0)
		local edges = Instance.new("SelectionBox")
		edges.Adornee = p
		edges.Color3 = color
		edges.LineThickness = 0.35
		edges.Parent = p
		p.Parent = folder
	end
	folder.Parent = Workspace.CurrentCamera
	volumes = folder
end

local function clearOverlay()
	if overlay then
		overlay:Destroy()
	end
	overlay = nil
	table.clear(tiles)
end

local function makeOverlay()
	clearOverlay()
	local spec = Territory.spec()
	if not spec then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "EmpireParcelOverlay"
	local size = Estate.PARCEL_CELLS * Estate.CELL
	for px = 0, Estate.PARCELS - 1 do
		for pz = 0, Estate.PARCELS - 1 do
			local x, z = City.parcelCenter(spec, px, pz, Estate)
			local p = Instance.new("Part")
			p.Name = `P{px}_{pz}`
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = true
			p.CastShadow = false
			p.Material = Enum.Material.SmoothPlastic
			p.Size = Vector3.new(size - 3, 0.4, size - 3)
			-- Girada como o território e mais 180°: o texto deitado no chão fica
			-- de pé para quem olha da rua (sem rótulos flutuando uns sobre os outros).
			p.CFrame = CFrame.new(x, Territory.SURFACE_Y + 0.6, z)
				* CFrame.Angles(0, City.yaw(spec) + math.pi, 0)
			p:SetAttribute("Px", px)
			p:SetAttribute("Pz", pz)
			p.Parent = folder
			local surface = Instance.new("SurfaceGui")
			surface.Face = Enum.NormalId.Top
			surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			surface.PixelsPerStud = 4
			surface.LightInfluence = 0
			surface.Parent = p
			local label = Instance.new("TextLabel")
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.Position = UDim2.fromScale(0.5, 0.5)
			label.Size = UDim2.fromScale(0.84, 0.34)
			label.BackgroundColor3 = Theme.colors.background
			label.BackgroundTransparency = 0.2
			label.Font = Theme.fonts.title
			label.TextScaled = true
			label.TextColor3 = Theme.colors.text
			label.Parent = surface
			Theme.corner(label, 14)
			Theme.padding(label, 8)
			tiles[EstateLogic.key(px, pz)] = { part = p, label = label }
		end
	end
	folder.Parent = Workspace.CurrentCamera
	overlay = folder
end

-- Preenche a confirmação com o que a compra dá.
local function describe(c: Choice)
	local state = ClientState.get()
	local estate = Territory.estateLike()
	if not state or not estate then
		return
	end
	local locale = ClientState.locale()
	local side, area = EstateLogic.area(1, Estate)
	local floors = EstateLogic.floorCount(estate, Estate)
	local lines = {}
	if c.kind == "parcel" and c.price then
		table.insert(lines, t("expand.available", { price = money(c.price) }))
		table.insert(
			lines,
			t("expand.parcelInfo", { side = side, area = Format.integer(area, locale), n = floors })
		)
	elseif c.kind == "floor" and c.price then
		local count = 0
		for _ in estate.parcels do
			count += 1
		end
		local _, total = EstateLogic.area(count, Estate)
		table.insert(lines, t("expand.buyFloor", { floor = c.number, price = money(c.price) }))
		table.insert(lines, t("expand.floorInfo", { area = Format.integer(total, locale) }))
	elseif c.kind == "pass" and c.pass then
		table.insert(lines, t(`pass.{c.pass}.name`))
		table.insert(lines, t(`pass.{c.pass}.desc`))
		local list = Estate.PREMIUM_PARCEL_PASSES[c.pass]
		if list then
			local _, total = EstateLogic.area(#list, Estate)
			table.insert(
				lines,
				t("premium.area", {
					n = #list,
					side = side,
					total = Format.integer(total, locale),
				})
			)
		end
		if ownsPass(c.pass) then
			table.insert(lines, t("pass.owned"))
		end
	end
	if c.price then
		local left = state.personalCash - c.price
		table.insert(
			lines,
			if left >= 0
				then t("expand.after", { cash = money(left) })
				else t("premium.missing", { missing = money(-left) })
		)
		confirmBuy.BackgroundColor3 = if left >= 0
			then Theme.colors.action
			else Theme.colors.panelLight
	elseif c.kind == "pass" then
		confirmBuy.BackgroundColor3 = Color3.fromRGB(112, 64, 190)
	end
	confirmBuy.Text = t(if c.kind == "pass" then "expand.openStore" else "expand.confirm")
	confirmBuy.Visible = c.kind ~= "note" and not (c.pass and ownsPass(c.pass))
	if #lines > 0 then
		confirmText.Text = table.concat(lines, "\n")
	end
end

function choose(c: Choice?)
	selected = c
	clearVolumes()
	confirm.Visible = c ~= nil
	local estate = Territory.estateLike()
	if not c or not estate then
		return
	end
	describe(c)
	local floors = EstateLogic.floorCount(estate, Estate)
	local owned = {}
	for key in estate.parcels do
		table.insert(owned, key)
	end
	if c.kind == "parcel" and c.px and c.pz then
		showVolumes({ EstateLogic.key(c.px, c.pz) }, 1, floors, STATE_COLORS.available)
	elseif c.kind == "floor" and c.number then
		showVolumes(owned, c.number, c.number, STATE_COLORS.available)
	elseif c.pass == Estate.PREMIUM_FLOOR_PASS then
		showVolumes(owned, Estate.PREMIUM_FLOOR_FROM, Estate.MAX_FLOORS, STATE_COLORS.premium)
	elseif c.pass then
		showVolumes(Estate.PREMIUM_PARCEL_PASSES[c.pass], 1, floors, STATE_COLORS.premium)
	end
end

local function stateText(state: string, px: number, pz: number, price: number?): string
	-- Curto: cabe deitado na parcela e lê de longe.
	if state == "owned" then
		return t("expand.owned")
	elseif state == "available" then
		return `🛒 {money(price or 0)}`
	elseif state == "premium" then
		local passKey = passFor(px, pz)
		return if passKey then `💎 {t(`pass.{passKey}.name`)}` else `💎 {t("expand.premium")}`
	elseif state == "maxed" then
		return t("expand.maxed")
	end
	return "🔒"
end

function ExpandController.refresh()
	local state = ClientState.get()
	local e = state and state.estate
	local estate = Territory.estateLike()
	if not state or not e or not estate then
		return
	end
	titleLabel.Text = t("expand.title")
	hintLabel.Text = t("expand.hint")
	local legend = panel:FindFirstChild("Legend", true)
	if legend then
		for _, s in { "owned", "available", "blocked", "premium" } do
			local row = legend:FindFirstChild(s)
			local label = row and row:FindFirstChild("Label") :: TextLabel?
			if label then
				label.Text = t(`expand.legend.{s}`)
			end
		end
	end

	-- Parcelas
	for _, tile in tiles do
		local px, pz =
			tile.part:GetAttribute("Px") :: number, tile.part:GetAttribute("Pz") :: number
		local s = EstateLogic.parcelState(estate, px, pz, Estate)
		tile.part.Color = STATE_COLORS[s] or STATE_COLORS.blocked
		tile.part.Transparency = if s == "owned" then 0.8 elseif s == "available" then 0.45 else 0.6
		tile.label.Text = stateText(s, px, pz, e.nextParcelPrice)
		tile.label.TextColor3 = if s == "available"
			then STATE_COLORS.available:Lerp(Color3.new(1, 1, 1), 0.4)
			else Theme.colors.text
		local surface = tile.label.Parent :: SurfaceGui
		surface.Enabled = s ~= "owned"
	end

	-- Andares
	local usable = 0
	for f = 0, Estate.MAX_FLOORS - 1 do
		if EstateLogic.floorAllowed(estate, f, Estate) then
			usable += 1
		end
	end
	floorsLabel.Text = t("expand.floors", { n = usable, max = Estate.MAX_FLOORS })
	if e.nextFloorNumber and e.nextFloorPrice then
		floorButton.Visible = true
		floorButton.Text =
			t("expand.buyFloor", { floor = e.nextFloorNumber, price = money(e.nextFloorPrice) })
		floorButton.BackgroundColor3 = if state.personalCash >= e.nextFloorPrice
			then Theme.colors.action
			else Theme.colors.panelLight
	else
		floorButton.Visible = false
	end
	floorNote.Text = if e.premiumFloors then t("expand.floorsMax") else t("expand.floorPremium")

	-- Game Passes
	passesTitle.Text = t("expand.passes")
	for key, card in passCards do
		local pass = Passes[key]
		card.name.Text = t(`pass.{key}.name`)
		card.desc.Text = `{t(`pass.{key}.desc`)}\n{t(
			"premium.robux",
			{ robux = Format.integer(pass.price, ClientState.locale()) }
		)} • {t("premium.permanent")}`
		local mine = ownsPass(key)
		card.buy.Text = t(if mine then "pass.owned" else "expand.preview")
		card.buy.BackgroundColor3 = if mine
			then Theme.colors.actionDark
			else Color3.fromRGB(112, 64, 190)
	end
	exitButton.Text = t("build.exit")
	confirmCancel.Text = t("common.close")
	-- A compra anterior muda o preço: a confirmação aberta nunca fica velha.
	local c = selected
	if c and c.kind == "parcel" then
		if
			c.price ~= e.nextParcelPrice
			or EstateLogic.owns(estate, c.px :: number, c.pz :: number)
		then
			choose(nil)
		else
			describe(c)
		end
	elseif c and c.kind == "floor" and c.number ~= e.nextFloorNumber then
		choose(nil)
	elseif c then
		describe(c)
	end
end

local function onPick(screen: Vector2)
	if not overlay then
		return
	end
	local ray = Workspace.CurrentCamera:ScreenPointToRay(screen.X, screen.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { overlay :: Folder }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 2000, params)
	if not hit then
		return
	end
	local px, pz = hit.Instance:GetAttribute("Px"), hit.Instance:GetAttribute("Pz")
	local estate = Territory.estateLike()
	local state = ClientState.get()
	if
		type(px) ~= "number"
		or type(pz) ~= "number"
		or not estate
		or not state
		or not state.estate
	then
		return
	end
	local s = EstateLogic.parcelState(estate, px, pz, Estate)
	local price = state.estate.nextParcelPrice
	if s == "available" and price then
		choose({ kind = "parcel", px = px, pz = pz, price = price })
	elseif s == "premium" then
		choose({ kind = "pass", pass = passFor(px, pz) })
	elseif s ~= "owned" then
		choose({ kind = "note" })
		confirmText.Text = t(if s == "maxed" then "expand.maxed" else "expand.blocked")
	else
		choose(nil)
	end
end

-- ------------------------------------------------------------------ entrar / sair

local function enter()
	local spec = Territory.spec()
	if not spec then
		Mode.set("play")
		return
	end
	gui.Enabled = true
	choose(nil)
	local half = City.TERRITORY / 2
	BuildCamera.enter(Vector3.new(spec.x, Territory.SURFACE_Y, spec.z), {
		minX = spec.x - half,
		maxX = spec.x + half,
		minZ = spec.z - half,
		maxZ = spec.z + half,
	}, 330, 55)
	makeOverlay()
	ExpandController.refresh()
	-- Toque/clique curto escolhe a parcela; arrastar só move a câmera.
	local downAt: Vector2? = nil
	local function isPointer(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
	end
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			if not processed and isPointer(input) then
				downAt = Vector2.new(input.Position.X, input.Position.Y)
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input)
			if not isPointer(input) or not downAt then
				return
			end
			local upAt = Vector2.new(input.Position.X, input.Position.Y)
			if (upAt - (downAt :: Vector2)).Magnitude < 14 then
				onPick(upAt)
			end
			downAt = nil
		end)
	)
end

local function exit()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	choose(nil)
	clearOverlay()
	if gui then
		gui.Enabled = false
	end
	if Mode.get() ~= "build" then
		BuildCamera.exit()
	end
end

function ExpandController.init()
	buildGui(player:WaitForChild("PlayerGui"))
end

function ExpandController.start()
	Mode.subscribe(function(mode, previous)
		if mode == "expand" then
			enter()
		elseif previous == "expand" then
			exit()
		end
	end)
	ClientState.subscribe(function()
		if Mode.get() == "expand" then
			ExpandController.refresh()
		end
	end)
end

return ExpandController
