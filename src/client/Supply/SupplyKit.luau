--!strict
--[[
	SupplyKit: peças pequenas de interface usadas pelas abas do fornecedor,
	sempre com as cores e fontes do Theme.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GoodsBuild = require(ReplicatedStorage.Shared.Build.GoodsBuild)
local PackLabel = require(script.Parent.Parent.UI.PackLabel)
local ItemView = require(script.Parent.Parent.UI.ItemView)
local Theme = require(script.Parent.Parent.UI.Theme)

local SupplyKit = {}

local RBX = {
	Instance = Instance,
	Vector3 = Vector3,
	CFrame = CFrame,
	Color3 = Color3,
	Enum = Enum,
	UDim2 = UDim2,
	Vector2 = Vector2,
	Font = Font,
}

function SupplyKit.frame(parent: Instance, name: string, color: Color3?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	if color then
		f.BackgroundColor3 = color
	else
		f.BackgroundTransparency = 1
	end
	f.Parent = parent
	return f
end

function SupplyKit.scroll(parent: Instance, name: string, horizontal: boolean?): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Name = name
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.ScrollBarThickness = if horizontal then 0 else 5
	s.ScrollBarImageColor3 = Theme.colors.gold
	s.ScrollingDirection = if horizontal
		then Enum.ScrollingDirection.X
		else Enum.ScrollingDirection.Y
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = if horizontal then Enum.AutomaticSize.X else Enum.AutomaticSize.Y
	s.Parent = parent
	return s
end

function SupplyKit.list(parent: Instance, gap: number, horizontal: boolean?): UIListLayout
	local l = Instance.new("UIListLayout")
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, gap)
	if horizontal then
		l.FillDirection = Enum.FillDirection.Horizontal
	end
	l.Parent = parent
	return l
end

-- Texto de uma linha que corta com reticências.
function SupplyKit.line(
	parent: Instance,
	name: string,
	size: number,
	bold: boolean?,
	color: Color3?
): TextLabel
	local l = Theme.label(
		parent,
		name,
		size,
		if bold then Theme.fonts.bold else Theme.fonts.body,
		color or Theme.colors.text
	)
	l.TextWrapped = false
	l.TextTruncate = Enum.TextTruncate.AtEnd
	return l
end

-- Parágrafo que cresce com o texto.
function SupplyKit.paragraph(
	parent: Instance,
	name: string,
	size: number,
	bold: boolean?,
	color: Color3?
): TextLabel
	local l = SupplyKit.line(parent, name, size, bold, color)
	l.TextWrapped = true
	l.TextTruncate = Enum.TextTruncate.None
	l.Size = UDim2.fromScale(1, 0)
	l.AutomaticSize = Enum.AutomaticSize.Y
	return l
end

function SupplyKit.button(parent: Instance, name: string, color: Color3?, size: number?): TextButton
	local b = Theme.button(parent, name, color or Theme.colors.panelLight)
	b.TextSize = size or 14
	return b
end

-- Age ao apertar o mouse e aceita cliques seguidos.
SupplyKit.GAP = 0.06
function SupplyKit.press(button: GuiButton, act: () -> ())
	Theme.onPress(button, act, SupplyKit.GAP)
end

-- Botão na largura do próprio texto (filtros, atalhos).
function SupplyKit.chip(parent: Instance, name: string, height: number): TextButton
	local b = SupplyKit.button(parent, name, Theme.colors.panelLight, 13)
	b.Size = UDim2.fromOffset(0, height)
	b.AutomaticSize = Enum.AutomaticSize.X
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = b
	return b
end

function SupplyKit.input(parent: Instance, name: string, size: number): TextBox
	local box = Instance.new("TextBox")
	box.Name = name
	box.BackgroundColor3 = Theme.colors.panel
	box.BorderSizePixel = 0
	box.Font = Theme.fonts.bold
	box.TextSize = size
	box.TextColor3 = Theme.colors.text
	box.PlaceholderColor3 = Theme.colors.textMuted
	box.ClearTextOnFocus = false
	box.Text = ""
	Theme.corner(box, 8)
	box.Parent = parent
	Theme.quickFocus(box)
	return box
end

-- Só números inteiros, do campo de quantidade ("1.000" vale 1000).
function SupplyKit.number(text: string): number
	local digits = string.gsub(text, "%D", "")
	return tonumber(string.sub(digits, 1, 6)) or 0
end

-- Miniatura da mercadoria: a mesma peça que aparece na prateleira.
function SupplyKit.goods(
	parent: Instance,
	product: any,
	size: UDim2,
	position: UDim2,
	spin: boolean?
): ViewportFrame?
	local ok, view = pcall(function()
		local model = Instance.new("Model")
		local body = GoodsBuild.unit(
			RBX,
			product,
			{ x = 0, y = 0, z = 0, w = 1.4, h = 1.6, d = 1.4 } :: any,
			CFrame.new()
		)
		body.Parent = model
		model.PrimaryPart = body
		local shown = ItemView.show(parent, model, size, position, spin)
		PackLabel.tag(shown, product)
		return shown
	end)
	return if ok then view else nil
end

-- Linha "rótulo ....... valor".
function SupplyKit.pair(parent: Instance, name: string, order: number): (TextLabel, TextLabel)
	local row = SupplyKit.frame(parent, name)
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, 20)
	local left = SupplyKit.line(row, "Label", 13, false, Theme.colors.textMuted)
	left.Size = UDim2.fromScale(0.6, 1)
	local right = SupplyKit.line(row, "Value", 14, true)
	right.AnchorPoint = Vector2.new(1, 0)
	right.Position = UDim2.fromScale(1, 0)
	right.Size = UDim2.fromScale(0.4, 1)
	right.TextXAlignment = Enum.TextXAlignment.Right
	return left, right
end

return SupplyKit
