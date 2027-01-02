--!strict
--[[
	SettingsController: Ajustes (🔧 ou F1) com três abas.
	Gráficos: níveis prontos, Automático e cada opção por conta própria.
	Som: volume por canal. Geral: idioma, atalhos e tutorial.
	Aplica na hora neste aparelho e manda ao servidor só para guardar.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Graphics = require(ReplicatedStorage.Shared.Config.Graphics)
local GraphicsLogic = require(ReplicatedStorage.Shared.Logic.GraphicsLogic)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Net = require(script.Parent.Parent.Net)
local Quality = require(script.Parent.Parent.Quality)
local Panel = require(script.Parent.Parent.UI.Panel)
local HelpButton = require(script.Parent.Parent.UI.HelpButton)
local Theme = require(script.Parent.Parent.UI.Theme)
local HudController = require(script.Parent.HudController)
local SoundController = require(script.Parent.SoundController)

local SettingsController = {}

local SAVE_DELAY = 1.5
local ROW = 48

local panel: Panel.Panel
local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local auto = GraphicsLogic.autoNew(touch)
local choice = GraphicsLogic.new()
local adopted = false -- já usou a escolha salva
local saveToken = 0

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

-- ----------------------------------------------------------------- aplicar

-- Luzes decorativas dos itens (atributo Night): alcance original guardado
-- para voltar. O servidor continua acendendo e apagando.
local lights: { [Light]: number } = {}

local function applyLight(light: Light)
	(light :: any).Range = lights[light] * Quality.value("lights")
end

local function addLight(d: Instance)
	if d:IsA("Light") and lights[d] == nil and d:GetAttribute("Night") ~= nil then
		lights[d] = (d :: any).Range
		applyLight(d)
	end
end

local lastLights = 1
local function applyWorld()
	Lighting.GlobalShadows = Quality.value("shadows") > 0
	local now = Quality.value("lights")
	if now ~= lastLights then
		lastLights = now
		for light in lights do
			applyLight(light)
		end
	end
	for _, id in Graphics.VOLUMES do
		if id ~= "master" then
			SoundController.setVolume(id, GraphicsLogic.volume(choice, id))
		end
	end
end

local render: () -> ()

local function changed(save: boolean)
	Quality.set(choice, auto.level)
	applyWorld()
	render()
	if not save then
		return
	end
	-- Vários toques seguidos viram um envio só.
	saveToken += 1
	local token = saveToken
	task.delay(SAVE_DELAY, function()
		if token == saveToken then
			Net.fire("SetGraphics", choice)
		end
	end)
end

-- ------------------------------------------------------------------- telas

local presetButtons: { [string]: TextButton } = {}
local autoLabel: TextLabel
local rows: { [string]: { name: TextLabel, value: TextLabel, less: TextButton, more: TextButton } } =
	{}
local langTitle: TextLabel
local langButtons: { [string]: TextButton } = {}
local keysLabel: TextLabel
local tutorialButton: TextButton
local helpButton: TextButton
local miniButton: TextButton
local hideButton: TextButton

local function scroller(page: Frame, top: number): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Name = "List"
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.Position = UDim2.fromOffset(0, top)
	s.Size = UDim2.new(1, 0, 1, -top)
	s.ScrollBarThickness = 5
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	s.Parent = page
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 6)
	list.Parent = s
	return s
end

-- Linha "nome  [-] valor [+]".
local function stepper(parent: Instance, id: string, order: number, change: (number) -> ())
	local row = Instance.new("Frame")
	row.Name = id
	row.LayoutOrder = order
	row.BackgroundColor3 = Theme.colors.panel
	row.Size = UDim2.new(1, -8, 0, ROW)
	Theme.corner(row, 8)
	row.Parent = parent
	local name = Theme.label(row, "Name", 15, Theme.fonts.bold)
	name.Position = UDim2.fromOffset(12, 0)
	name.Size = UDim2.new(1, -250, 1, 0)
	local function button(text: string, x: number, by: number): TextButton
		local b = Theme.button(row, text, Theme.colors.panelLight)
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, x, 0.5, 0)
		b.Size = UDim2.fromOffset(Theme.TOUCH_MIN, Theme.TOUCH_MIN)
		b.TextSize = 22
		b.Text = text
		b.Activated:Connect(function()
			change(by)
		end)
		return b
	end
	local more = button("+", -2, 1)
	local less = button("-", -182, -1)
	local value = Theme.label(row, "Value", 15, Theme.fonts.bold, Theme.colors.gold)
	value.AnchorPoint = Vector2.new(1, 0)
	value.Position = UDim2.new(1, -50, 0, 0)
	value.Size = UDim2.new(0, 128, 1, 0)
	value.TextXAlignment = Enum.TextXAlignment.Center
	rows[id] = { name = name, value = value, less = less, more = more }
end

local function buildGraphics(page: Frame)
	local ids = { "auto", table.unpack(Graphics.LEVELS) }
	for n, id in ids do
		local b = Theme.button(page, id, Theme.colors.panelLight)
		b.Position = UDim2.fromScale((n - 1) / #ids, 0)
		b.Size = UDim2.new(1 / #ids, -6, 0, Theme.TOUCH_MIN)
		b.TextSize = 14
		b.Activated:Connect(function()
			-- Nível pronto limpa os ajustes feitos à mão.
			choice = { p = id, o = {}, v = choice.v }
			changed(true)
		end)
		presetButtons[id] = b
	end
	autoLabel = Theme.label(page, "Info", 13, Theme.fonts.body, Theme.colors.textMuted)
	autoLabel.Position = UDim2.fromOffset(0, 48)
	autoLabel.Size = UDim2.new(1, 0, 0, 34)
	local list = scroller(page, 86)
	for n, option in Graphics.OPTIONS do
		stepper(list, option.id, n, function(by)
			local now = GraphicsLogic.stepOf(choice, option.id, auto.level)
			local new = math.clamp(now + by, 1, #option.values)
			if new ~= now then
				choice.o[option.id] = new
				changed(true)
			end
		end)
	end
end

local function buildSound(page: Frame)
	local list = scroller(page, 0)
	for n, id in Graphics.VOLUMES do
		stepper(list, "vol." .. id, n, function(by)
			local now = choice.v[id] or (Graphics.VOLUME_DEFAULT :: any)[id]
			local new = math.clamp(now + by, 0, Graphics.VOLUME_MAX)
			if new ~= now then
				choice.v[id] = new
				changed(true)
			end
		end)
	end
end

-- Painel administrativo: botão só para as contas que o servidor autoriza.
local adminOpen: (() -> ())? = nil
local adminButton: TextButton
function SettingsController.setAdminOpen(callback: () -> ())
	adminOpen = callback
end

local function buildGeneral(page: Frame)
	adminButton = Theme.button(page, "Admin", Theme.colors.panelLight)
	adminButton.AnchorPoint = Vector2.new(0, 1)
	adminButton.Position = UDim2.fromScale(0, 1)
	adminButton.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	adminButton.Visible = false
	adminButton.Activated:Connect(function()
		if adminOpen then
			adminOpen()
		end
	end)
	langTitle = Theme.label(page, "LangTitle", 15, Theme.fonts.bold)
	langTitle.Size = UDim2.new(1, 0, 0, 20)
	for n, entry in { { "pt-br", "Português" }, { "en", "English" } } do
		local b = Theme.button(page, entry[1], Theme.colors.panelLight)
		b.Position = UDim2.new((n - 1) * 0.5, if n > 1 then 4 else 0, 0, 26)
		b.Size = UDim2.new(0.5, -4, 0, Theme.TOUCH_MIN)
		b.Text = entry[2]
		b.Activated:Connect(function()
			Net.fire("SetLocale", entry[1])
		end)
		langButtons[entry[1]] = b
	end
	-- Retomar o tutorial pulado (só aparece quando ele está em "done").
	tutorialButton = Theme.button(page, "Tutorial", Theme.colors.panelLight)
	tutorialButton.Position = UDim2.new(0.5, 4, 0, 80)
	tutorialButton.Size = UDim2.new(0.5, -4, 0, Theme.TOUCH_MIN)
	tutorialButton.Activated:Connect(function()
		Net.fire("TutorialResume")
		panel.close()
	end)
	helpButton = Theme.button(page, "Help", Theme.colors.panelLight)
	helpButton.Position = UDim2.fromOffset(0, 80)
	helpButton.Size = UDim2.new(0.5, -4, 0, Theme.TOUCH_MIN)
	helpButton.Activated:Connect(function()
		if HelpButton.open then
			HelpButton.open("screen")
		end
	end)
	miniButton = Theme.button(page, "Minimap", Theme.colors.panelLight)
	miniButton.Position = UDim2.fromOffset(0, 132)
	miniButton.Size = UDim2.new(0.5, -4, 0, Theme.TOUCH_MIN)
	miniButton.Activated:Connect(function()
		local state = ClientState.get()
		local ui = state and state.ui
		Net.fire("SetUi", ((ui and ui.map or 1) + 1) % 3, ui ~= nil and ui.fold)
	end)
	hideButton = Theme.button(page, "HideAll", Theme.colors.panelLight)
	hideButton.Position = UDim2.new(0.5, 4, 0, 132)
	hideButton.Size = UDim2.new(0.5, -4, 0, Theme.TOUCH_MIN)
	hideButton.Activated:Connect(function()
		panel.close()
		-- Depois da animação de fechar: o painel precisa sumir antes.
		task.delay(0.3, function()
			HudController.setHidden(true)
		end)
	end)
	keysLabel = Theme.label(page, "Keys", 14, Theme.fonts.body, Theme.colors.textMuted)
	keysLabel.Position = UDim2.fromOffset(0, 186)
	keysLabel.Size = UDim2.new(1, 0, 1, -186)
	keysLabel.TextYAlignment = Enum.TextYAlignment.Top
end

local function paintRow(id: string, name: string, value: string, atMin: boolean, atMax: boolean)
	local row = rows[id]
	row.name.Text = name
	row.value.Text = value
	row.less.TextTransparency = if atMin then 0.7 else 0
	row.more.TextTransparency = if atMax then 0.7 else 0
end

render = function()
	if not panel.isOpen() then
		return
	end
	panel.refresh()
	if panel.tab == "graphics" then
		for id, b in presetButtons do
			local on = choice.p == id
			b.Text = t("gfx.preset." .. id)
			b.BackgroundColor3 = if on then Theme.colors.gold else Theme.colors.panelLight
			b.TextColor3 = if on then Theme.colors.background else Theme.colors.text
		end
		autoLabel.Text = if choice.p == "auto"
			then t("gfx.autoNow", { level = t("gfx.preset." .. Graphics.LEVELS[auto.level]) })
			else t("gfx.info")
		for _, option in Graphics.OPTIONS do
			local step = GraphicsLogic.stepOf(choice, option.id, auto.level)
			paintRow(
				option.id,
				t("gfx.opt." .. option.id),
				t("gfx.step." .. option.labels[step]),
				step == 1,
				step == #option.values
			)
		end
	elseif panel.tab == "sound" then
		for _, id in Graphics.VOLUMES do
			local v = choice.v[id] or (Graphics.VOLUME_DEFAULT :: any)[id]
			paintRow(
				"vol." .. id,
				t("gfx.vol." .. id),
				if v == 0 then t("gfx.step.off") else `{v * 10}%`,
				v == 0,
				v == Graphics.VOLUME_MAX
			)
		end
	else
		langTitle.Text = t("settings.language")
		for id, b in langButtons do
			local on = id == ClientState.locale()
			b.BackgroundColor3 = if on then Theme.colors.gold else Theme.colors.panelLight
			b.TextColor3 = if on then Theme.colors.background else Theme.colors.text
		end
		local state = ClientState.get()
		tutorialButton.Text = t("settings.tutorial.resume")
		tutorialButton.Visible = state ~= nil and state.tutorialStep == "done"
		helpButton.Text = t("help.title")
		miniButton.Text = t(
			"settings.minimap",
			{ size = t(`settings.minimap.{state and state.ui and state.ui.map or 1}`) }
		)
		hideButton.Text = t("settings.hide")
		keysLabel.Text = t("settings.keys")
		adminButton.Text = `🔑 {t("admin.title")}`
		adminButton.Visible = state ~= nil and state.admin == true
	end
end

function SettingsController.open(tab: string?)
	panel.open(tab)
end

function SettingsController.init()
	panel = Panel.new({
		name = "EmpireSettings",
		size = Vector2.new(720, 560),
		title = "settings.title",
		tabKey = "settings.tab.",
		text = t,
		tabs = {
			{ id = "graphics", icon = "🎨" },
			{ id = "sound", icon = "🔊" },
			{ id = "general", icon = "🔧" },
		},
		onOpen = function()
			HudController.setFocus(true)
		end,
		onHide = function()
			HudController.setFocus(false)
		end,
		onTab = function()
			render()
		end,
	})
	buildGraphics(panel.pages.graphics)
	buildSound(panel.pages.sound)
	buildGeneral(panel.pages.general)
	Quality.set(choice, auto.level)
end

-- Automático: média de quadros por segundo com a janela em uso.
local function watchFrames()
	local frames, since, focused = 0, os.clock(), true
	UserInputService.WindowFocusReleased:Connect(function()
		focused = false
	end)
	UserInputService.WindowFocused:Connect(function()
		focused = true
		frames, since = 0, os.clock()
	end)
	RunService.RenderStepped:Connect(function()
		frames += 1
		local gone = os.clock() - since
		if gone < Graphics.AUTO.SAMPLE then
			return
		end
		local fps = frames / gone
		frames, since = 0, os.clock()
		if focused and choice.p == "auto" and GraphicsLogic.autoSample(auto, fps, touch) then
			changed(false)
		end
	end)
end

function SettingsController.start()
	HudController.setSettingsToggle(panel.toggle)
	ClientState.subscribe(function(state)
		if not adopted then
			adopted = true
			if state.graphics and GraphicsLogic.isValid(state.graphics) then
				choice = GraphicsLogic.clean(state.graphics)
			end
			changed(false)
		else
			render()
		end
	end)
	for _, d in Workspace:GetDescendants() do
		addLight(d)
	end
	Workspace.DescendantAdded:Connect(addLight)
	Workspace.DescendantRemoving:Connect(function(d)
		if d:IsA("Light") then
			lights[d] = nil
		end
	end)
	watchFrames()
end

return SettingsController
