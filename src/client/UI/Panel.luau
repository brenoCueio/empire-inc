--!strict
--[[
	Panel: moldura única dos painéis grandes (recompensas, loja, gráficos).
	Título, botão de fechar, abas roláveis e área de conteúdo, com a mesma
	escala do HUD e animação curta de abrir e fechar. Um painel por vez: o
	Modal fecha os outros.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Modal = require(script.Parent.Parent.Modal)
local Theme = require(script.Parent.Theme)

local Panel = {}

local HEADER = 44
local TABS = 40
local OPEN = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local CLOSE = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

export type Tab = { id: string, icon: string }
export type Options = {
	name: string,
	size: Vector2, -- tamanho máximo, antes da escala da tela
	order: number?,
	tabs: { Tab }?,
	text: (key: string) -> string,
	title: string, -- chave de texto
	tabKey: string?, -- prefixo das chaves das abas
	onOpen: (() -> ())?,
	onHide: (() -> ())?,
	onTab: ((id: string) -> ())?,
}

export type Panel = {
	gui: ScreenGui,
	frame: Frame,
	pages: { [string]: Frame }, -- uma por aba ("main" sem abas)
	header: Frame,
	tab: string,
	open: (tab: string?) -> (),
	close: () -> (),
	toggle: () -> (),
	isOpen: () -> boolean,
	refresh: () -> (),
}

-- Mesma escala do HUD, do celular ao monitor.
function Panel.autoScale(gui: ScreenGui): UIScale
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local function rescale()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local size = camera.ViewportSize
		local touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
		scale.Scale =
			math.clamp(math.min(size.X / 1280, size.Y / 760), if touch then 0.8 else 0.6, 1.15)
	end
	rescale()
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end
	return scale
end

-- O X fecha mesmo com algo por cima dele que não se vê (de outra tela ou do
-- próprio Roblox): confere o lugar do clique em vez de esperar o botão. Uma
-- peça visível por cima, ou outra camada deste painel, continua valendo.
function Panel.hits(close: GuiObject, gui: ScreenGui, under: { GuiObject }): boolean
	for _, object in under do
		if object == close or object:IsDescendantOf(close) then
			return true
		end
		if object:IsDescendantOf(gui) or object.BackgroundTransparency < 1 then
			return false
		end
	end
	return false
end

function Panel.new(options: Options): Panel
	local gui = Instance.new("ScreenGui")
	gui.Name = options.name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = options.order or 9
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	Panel.autoScale(gui)

	local frame = Instance.new("Frame")
	frame.Name = "Panel"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(0.94, 0.94)
	frame.BackgroundColor3 = Theme.colors.background
	frame.Active = true -- o clique não passa para o mundo
	frame.Visible = false
	Theme.corner(frame, 16)
	Theme.stroke(frame)
	Theme.padding(frame, 12)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = options.size
	limit.Parent = frame
	local pop = Instance.new("UIScale")
	pop.Parent = frame
	frame.Parent = gui

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundTransparency = 1
	header.Size = UDim2.new(1, 0, 0, HEADER)
	header.Parent = frame
	local title = Theme.label(header, "Title", 22, Theme.fonts.title, Theme.colors.gold)
	title.Size = UDim2.new(1, -56, 1, 0)
	local close = Theme.button(header, "Close", Theme.colors.panelLight)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(1, 0)
	close.Size = UDim2.fromOffset(Theme.TOUCH_MIN, Theme.TOUCH_MIN)
	close.Text = "X"

	local tabs = options.tabs or {}
	local top = HEADER + 6
	local tabButtons: { [string]: TextButton } = {}
	local pages: { [string]: Frame } = {}
	local function page(id: string, y: number)
		local f = Instance.new("Frame")
		f.Name = "Page_" .. id
		f.BackgroundTransparency = 1
		f.Position = UDim2.fromOffset(0, y)
		f.Size = UDim2.new(1, 0, 1, -y)
		f.Visible = false
		f.Parent = frame
		pages[id] = f
	end

	local self: Panel
	if #tabs > 0 then
		local bar = Instance.new("ScrollingFrame")
		bar.Name = "Tabs"
		bar.Position = UDim2.fromOffset(0, top)
		bar.Size = UDim2.new(1, 0, 0, TABS)
		bar.BackgroundTransparency = 1
		bar.BorderSizePixel = 0
		bar.ScrollBarThickness = 0
		bar.ScrollingDirection = Enum.ScrollingDirection.X
		bar.AutomaticCanvasSize = Enum.AutomaticSize.X
		bar.CanvasSize = UDim2.new()
		bar.Parent = frame
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Padding = UDim.new(0, 6)
		list.Parent = bar
		for index, tab in tabs do
			local b = Theme.button(bar, tab.id, Theme.colors.panelLight)
			b.LayoutOrder = index
			b.Size = UDim2.fromOffset(0, TABS)
			b.AutomaticSize = Enum.AutomaticSize.X
			b.TextSize = 15
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0, 14)
			pad.PaddingRight = UDim.new(0, 14)
			pad.Parent = b
			b.Activated:Connect(function()
				self.open(tab.id)
			end)
			tabButtons[tab.id] = b
			page(tab.id, top + TABS + 10)
		end
	else
		page("main", top)
	end

	local closing = false
	local closeId = 0
	self = {
		gui = gui,
		frame = frame,
		pages = pages,
		header = header,
		tab = if tabs[1] then tabs[1].id else "main",
		refresh = function()
			title.Text = options.text(options.title)
			for _, tab in tabs do
				local b = tabButtons[tab.id]
				local on = tab.id == self.tab
				b.Text = `{tab.icon}  {options.text((options.tabKey or "") .. tab.id)}`
				b.BackgroundColor3 = if on then Theme.colors.gold else Theme.colors.panelLight
				b.TextColor3 = if on then Theme.colors.background else Theme.colors.text
			end
			for id, f in pages do
				f.Visible = id == self.tab
			end
		end,
		isOpen = function()
			return frame.Visible and not closing
		end,
		open = function(tab: string?)
			if tab and pages[tab] then
				self.tab = tab
			end
			local was = self.isOpen()
			closing = false
			self.refresh()
			frame.Visible = true
			if not was then
				pop.Scale = 0.92
				TweenService:Create(pop, OPEN, { Scale = 1 }):Play()
				if options.onOpen then
					options.onOpen()
				end
			end
			if options.onTab then
				options.onTab(self.tab)
			end
		end,
		close = function()
			if not self.isOpen() then
				return
			end
			closing = true
			TweenService:Create(pop, CLOSE, { Scale = 0.92 }):Play()
			-- Pelo relógio, não pelo aviso da animação: se ela não terminasse,
			-- o painel ficaria aberto e surdo ao X.
			closeId += 1
			local id = closeId
			task.delay(CLOSE.Time, function()
				if closing and id == closeId then
					closing = false
					frame.Visible = false
				end
			end)
		end,
		toggle = function()
			if self.isOpen() then
				self.close()
			else
				self.open()
			end
		end,
	}
	Theme.onPress(close, self.close)
	Modal.register(frame, options.onHide)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 or not self.isOpen() then
			return
		end
		local at = input.Position
		if Panel.hits(close, gui, playerGui:GetGuiObjectsAtPosition(at.X, at.Y) :: any) then
			self.close()
		end
	end)
	gui.Parent = playerGui
	return self
end

return Panel
