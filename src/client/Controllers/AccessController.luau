--!strict
--[[
	AccessController: avisos de objetos sem acesso e o Diagnóstico da empresa.

	- Um ⚠ pequeno em cima de cada objeto com problema (só o dono vê, só de
	  perto). Tocar nele explica o motivo e a solução.
	- Botão com o total de problemas, que abre a lista por tipo. Tocar numa
	  linha abre o Construir já olhando para o objeto, com o obstáculo em
	  vermelho e o espaço necessário em amarelo.
	Só mostra: quem calcula é o servidor (AccessService).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local Access = require(ReplicatedStorage.Shared.Logic.Access)
local BuildLogic = require(ReplicatedStorage.Shared.Logic.BuildLogic)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Modal = require(script.Parent.Parent.Modal)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Territory = require(script.Parent.Parent.Territory)
local HelpButton = require(script.Parent.Parent.UI.HelpButton)
local Theme = require(script.Parent.Parent.UI.Theme)
local BuildController = require(script.Parent.BuildController)
local HudController = require(script.Parent.HudController)

local AccessController = {}

local ORANGE = Color3.fromRGB(255, 160, 60)
local RED = Color3.fromRGB(240, 80, 80)
local YELLOW = Color3.fromRGB(250, 205, 50)
local MARKERS_MAX = 40
local MARKER_DISTANCE = 90 -- studs; no Construir vale MARKER_BUILD
local MARKER_BUILD = 260
local ROLES =
	{ "vehicle", "ramp", "queue", "customer", "staff", "dock", "operator", "landing", "steps" }
local DEPS = { catalog = Catalog, build = BuildLogic, size = Estate.gridCells() }

local issues: { Access.Issue } = {}
local total = 0
local selected: Access.Issue? = nil

local gui: ScreenGui
local markerGui: ScreenGui
local button: TextButton
local panel: Frame
local title: TextLabel
local listFrame: ScrollingFrame
local card: Frame
local cardTitle: TextLabel
local cardWhy: TextLabel
local cardFix: TextLabel
local cardShow: TextButton
local markers: { BillboardGui } = {}
local guide: Folder? = nil

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function modelOf(pid: string): Model?
	local items = Territory.items()
	return items and items:FindFirstChild(pid) :: Model?
end

local function clearGuide()
	if guide then
		guide:Destroy()
		guide = nil
	end
end

local function outline(folder: Folder, pid: string?, color: Color3)
	local model = pid and modelOf(pid)
	if model then
		local h = Instance.new("Highlight")
		h.Adornee = model
		h.FillColor = color
		h.OutlineColor = color
		h.FillTransparency = 0.6
		h.Parent = folder
	end
end

-- Objeto em laranja, obstáculo em vermelho, espaço necessário em amarelo.
local function drawGuide(issue: Access.Issue)
	clearGuide()
	local entry = Territory.layout()[issue.pid]
	if not entry then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "EmpireAccessGuide"
	guide = folder
	outline(folder, issue.pid, ORANGE)
	outline(folder, issue.hit, RED)
	local y = Territory.SURFACE_Y + (entry.f or 0) * Estate.FLOOR_HEIGHT + 0.2
	for _, c in Access.useCells(DEPS, entry, issue.role) do
		local cf = Territory.frameAt((c.x + 0.5) * Estate.CELL, (c.z + 0.5) * Estate.CELL, y)
		if cf then
			local p = Instance.new("Part")
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Material = Enum.Material.Neon
			p.Color = YELLOW
			p.Transparency = 0.5
			p.Size = Vector3.new(Estate.CELL - 0.3, 0.12, Estate.CELL - 0.3)
			p.CFrame = cf
			p.Parent = folder
		end
	end
	folder.Parent = Workspace.CurrentCamera
end

local function choose(issue: Access.Issue?)
	selected = issue
	card.Visible = issue ~= nil
	if not issue then
		clearGuide()
		return
	end
	cardTitle.Text = "⚠ " .. t("item." .. issue.item)
	cardWhy.Text = t("diag.why." .. issue.reason)
	cardFix.Text = t(Access.fixKey(issue))
	cardShow.Text = t("diag.show")
	cardShow.Visible = Mode.get() ~= "build"
	drawGuide(issue)
end

local function show(issue: Access.Issue)
	panel.Visible = false
	BuildController.focusOn(issue.pid)
	choose(issue)
end

local function refreshMarkers()
	local building = Mode.get() == "build"
	markerGui.Enabled = Mode.get() ~= "expand"
	local n = 0
	for _, issue in issues do
		local model = n < MARKERS_MAX and modelOf(issue.pid)
		if model then
			n += 1
			local m = markers[n]
			if not m then
				local index = n
				m = Instance.new("BillboardGui")
				m.Name = `Marker{n}`
				m.Size = UDim2.fromOffset(34, 34)
				m.AlwaysOnTop = true
				m.LightInfluence = 0
				m.Active = true
				m.ResetOnSpawn = false
				local b = Theme.button(m, "Open", Theme.colors.background)
				b.Size = UDim2.fromScale(1, 1)
				b.TextSize = 18
				b.Text = "⚠"
				b.Activated:Connect(function()
					local pid = markers[index]:GetAttribute("Pid")
					for _, other in issues do
						if other.pid == pid then
							choose(other)
							return
						end
					end
				end)
				m.Parent = markerGui
				markers[n] = m
			end
			m.Adornee = model
			m.StudsOffsetWorldSpace =
				Vector3.new(0, math.min(Catalog.get(issue.item).h, 8) / 2 + 2, 0)
			m.MaxDistance = if building then MARKER_BUILD else MARKER_DISTANCE
			m:SetAttribute("Pid", issue.pid)
			local b = m:FindFirstChild("Open") :: TextButton
			b.TextColor3 = if issue.stop then RED else ORANGE
			m.Enabled = true
		end
	end
	for i = n + 1, #markers do
		markers[i].Enabled = false
		markers[i].Adornee = nil
	end
end

local function render()
	title.Text = t("diag.title")
	for _, child in listFrame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local order = 0
	local function add(object: GuiObject, height: number)
		order += 1
		object.LayoutOrder = order
		object.Size = UDim2.new(1, -8, 0, height)
	end
	if total == 0 then
		local none = Theme.label(listFrame, "None", 16, Theme.fonts.bold, Theme.colors.positive)
		none.Text = t("diag.none")
		add(none, 44)
		return
	end
	for _, role in ROLES do
		local rows = {}
		for _, issue in issues do
			if issue.role == role then
				table.insert(rows, issue)
			end
		end
		if #rows == 0 then
			continue
		end
		local head = Theme.label(listFrame, "Group", 15, Theme.fonts.bold, Theme.colors.gold)
		head.Text = `{t("diag.group." .. role)}: {#rows}`
		add(head, 26)
		for _, issue in rows do
			local row = Theme.button(listFrame, "Row", Theme.colors.panel)
			add(row, 52)
			local entry = Territory.layout()[issue.pid]
			local f = entry and entry.f or 0
			local where = if f == 0 then t("diag.ground") else t("diag.floor", { n = f })
			local name = Theme.label(row, "Name", 14, Theme.fonts.bold)
			name.Position = UDim2.fromOffset(10, 4)
			name.Size = UDim2.new(1, -90, 0, 20)
			name.TextTruncate = Enum.TextTruncate.AtEnd
			name.Text = `{t("item." .. issue.item)} ({where})`
			local why = Theme.label(row, "Why", 12, nil, Theme.colors.textMuted)
			why.Position = UDim2.fromOffset(10, 24)
			why.Size = UDim2.new(1, -20, 0, 24)
			why.Text = t("diag.why." .. issue.reason)
			local tag =
				Theme.label(row, "Tag", 12, Theme.fonts.bold, if issue.stop then RED else ORANGE)
			tag.AnchorPoint = Vector2.new(1, 0)
			tag.Position = UDim2.new(1, -10, 0, 4)
			tag.Size = UDim2.fromOffset(70, 20)
			tag.TextXAlignment = Enum.TextXAlignment.Right
			tag.Text = t(if issue.stop then "diag.stopped" else "diag.warning")
			row.Activated:Connect(function()
				show(issue)
			end)
		end
	end
	if total > #issues then
		local more = Theme.label(listFrame, "More", 13, nil, Theme.colors.textMuted)
		more.Text = t("diag.more", { n = total - #issues })
		add(more, 24)
	end
end

local function refresh()
	button.Visible = total > 0 and Mode.get() ~= "expand" and not panel.Visible
	button.Text = `⚠ {total}`
	refreshMarkers()
	if panel.Visible then
		render()
	end
	-- Problema aberto no cartão: segue o estado novo ou fecha se foi resolvido.
	local open = selected
	if open then
		local still: Access.Issue? = nil
		for _, issue in issues do
			if issue.pid == open.pid then
				still = issue
			end
		end
		choose(still)
	end
end

local function frame(name: string): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = Theme.colors.background
	f.Visible = false
	Theme.corner(f, 16)
	Theme.stroke(f)
	Theme.padding(f, 14)
	f.Parent = gui
	return f
end

local function closeButton(parent: Frame, onClose: () -> ())
	local b = Theme.button(parent, "Close", Theme.colors.panelLight)
	b.AnchorPoint = Vector2.new(1, 0)
	b.Position = UDim2.fromScale(1, 0)
	b.Size = UDim2.fromOffset(44, 44)
	b.Text = "X"
	Theme.onPress(b, onClose)
end

function AccessController.init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = Instance.new("ScreenGui")
	gui.Name = "EmpireAccess"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 9
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	markerGui = Instance.new("ScreenGui")
	markerGui.Name = "EmpireAccessMarkers"
	markerGui.ResetOnSpawn = false
	markerGui.Parent = playerGui

	button = Theme.button(gui, "Problems", Theme.colors.background)
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Position = UDim2.new(1, -12, 0.5, 0)
	button.Size = UDim2.fromOffset(72, 44)
	button.TextColor3 = ORANGE
	button.Visible = false
	Theme.stroke(button, ORANGE)
	button.Activated:Connect(function()
		panel.Visible = true
	end)

	panel = frame("Panel")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.9, 0.8)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(460, 480)
	limit.Parent = panel
	title = Theme.label(panel, "Title", 20, Theme.fonts.title, Theme.colors.gold)
	title.Size = UDim2.new(1, -100, 0, 44)
	local help = HelpButton.new(panel, "parking")
	help.AnchorPoint = Vector2.new(1, 0)
	help.Position = UDim2.new(1, -50, 0, 0)
	closeButton(panel, function()
		panel.Visible = false
	end)
	listFrame = Instance.new("ScrollingFrame")
	listFrame.Name = "List"
	listFrame.Position = UDim2.fromOffset(0, 52)
	listFrame.Size = UDim2.new(1, 0, 1, -52)
	listFrame.BackgroundTransparency = 1
	listFrame.BorderSizePixel = 0
	listFrame.ScrollBarThickness = 6
	listFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	listFrame.CanvasSize = UDim2.new()
	listFrame.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = listFrame

	card = frame("Card")
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, 64)
	card.Size = UDim2.new(0.9, 0, 0, 160)
	local cardLimit = Instance.new("UISizeConstraint")
	cardLimit.MaxSize = Vector2.new(400, 170)
	cardLimit.Parent = card
	cardTitle = Theme.label(card, "Title", 17, Theme.fonts.bold, ORANGE)
	cardTitle.Size = UDim2.new(1, -50, 0, 24)
	cardWhy = Theme.label(card, "Why", 14, Theme.fonts.bold)
	cardWhy.Position = UDim2.fromOffset(0, 28)
	cardWhy.Size = UDim2.new(1, -50, 0, 34)
	cardFix = Theme.label(card, "Fix", 14, nil, Theme.colors.textMuted)
	cardFix.Position = UDim2.fromOffset(0, 62)
	cardFix.Size = UDim2.new(1, 0, 0, 34)
	cardShow = Theme.button(card, "Show", Theme.colors.action)
	cardShow.AnchorPoint = Vector2.new(0, 1)
	cardShow.Position = UDim2.fromScale(0, 1)
	cardShow.Size = UDim2.new(1, 0, 0, 34)
	cardShow.TextSize = 14
	cardShow.Activated:Connect(function()
		if selected then
			show(selected)
		end
	end)
	closeButton(card, function()
		choose(nil)
	end)

	gui.Parent = playerGui
	Modal.register(panel, function()
		HudController.setFocus(false)
	end)
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if panel.Visible then
			choose(nil)
			HudController.setFocus(true)
		end
		refresh()
	end)
end

function AccessController.start()
	Net.remote("AccessSync").OnClientEvent:Connect(function(list: any, count: any)
		if type(list) == "table" and type(count) == "number" then
			issues = list
			total = count
			refresh()
		end
	end)
	Mode.subscribe(function(mode)
		if mode == "expand" then
			choose(nil)
		end
		refresh()
	end)
	-- Modelos chegam aos poucos pelo streaming: reencaixa os marcadores.
	while true do
		task.wait(2)
		if total > 0 then
			refreshMarkers()
		end
	end
end

return AccessController
