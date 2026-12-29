--!strict
--[[
	Icon: ícones próprios do menu, desenhados com formas (sem imagem para
	enviar e iguais em qualquer aparelho, ao contrário dos emojis). Cada forma
	é { x, y, largura, altura, cor, raio?, giro?, traço? } num quadro de 24 por
	24, com x e y no canto; o giro é pelo centro. Com traço, só o contorno.
]]

local Icon = {}

type Shape = { any }

local WHITE = Color3.fromRGB(245, 246, 250)
local GOLD = Color3.fromRGB(255, 196, 61)
local GREEN = Color3.fromRGB(76, 201, 122)
local RED = Color3.fromRGB(240, 98, 98)
local BLUE = Color3.fromRGB(120, 200, 255)
local WOOD = Color3.fromRGB(196, 136, 84)
local WOOD_DARK = Color3.fromRGB(158, 104, 60)
local DARK = Color3.fromRGB(40, 49, 76)
local STEEL = Color3.fromRGB(190, 200, 220)

local SHAPES: { [string]: { Shape } } = {
	home = {
		{ 5, 4, 14, 14, GOLD, 2, 45 },
		{ 5, 11, 14, 11, WHITE, 1 },
		{ 10, 15, 4, 7, DARK, 1 },
	},
	build = {
		{ 8, 7, 4, 17, WOOD, 2, 45 },
		{ 9, 4, 14, 7, STEEL, 2, 45 },
	},
	expand = {
		{ 8, 8, 8, 8, GOLD, 2 },
		{ 2, 2, 7, 3, WHITE, 1 },
		{ 2, 2, 3, 7, WHITE, 1 },
		{ 15, 2, 7, 3, WHITE, 1 },
		{ 19, 2, 3, 7, WHITE, 1 },
		{ 2, 19, 7, 3, WHITE, 1 },
		{ 2, 15, 3, 7, WHITE, 1 },
		{ 15, 19, 7, 3, WHITE, 1 },
		{ 19, 15, 3, 7, WHITE, 1 },
	},
	store = {
		{ 3, 9, 18, 13, WHITE, 1 },
		{ 5, 13, 7, 6, BLUE, 1 },
		{ 14, 13, 5, 9, DARK, 1 },
		{ 1, 3, 6, 8, RED, 2 },
		{ 6, 3, 6, 8, WHITE, 2 },
		{ 12, 3, 6, 8, RED, 2 },
		{ 17, 3, 6, 8, WHITE, 2 },
	},
	supply = {
		{ 3, 6, 18, 16, WOOD, 2 },
		{ 2, 3, 20, 6, WOOD_DARK, 2 },
		{ 10, 3, 4, 10, GOLD, 1 },
	},
	map = {
		{ 5, 19, 14, 4, STEEL, 2 },
		{ 7, 9, 10, 10, RED, 1, 45 },
		{ 4.5, 1.5, 15, 15, RED, 8 },
		{ 9, 6, 6, 6, WHITE, 3 },
	},
	finance = {
		{ 3, 13, 5, 7, BLUE, 1 },
		{ 10, 8, 5, 12, GOLD, 1 },
		{ 17, 3, 5, 17, GREEN, 1 },
		{ 1, 21, 22, 2, WHITE, 1 },
	},
	rewards = {
		{ 5, 1, 7, 7, GOLD, 4 },
		{ 12, 1, 7, 7, GOLD, 4 },
		{ 4, 10, 16, 12, RED, 2 },
		{ 2, 6, 20, 5, Color3.fromRGB(214, 74, 80), 2 },
		{ 10, 6, 4, 16, GOLD, 0 },
	},
	-- Ferramentas do Construir.
	move = {
		{ 10.5, 4, 3, 16, WHITE, 1 },
		{ 4, 10.5, 16, 3, WHITE, 1 },
		{ 9, 1.5, 6, 6, GOLD, 1, 45 },
		{ 9, 16.5, 6, 6, GOLD, 1, 45 },
		{ 1.5, 9, 6, 6, GOLD, 1, 45 },
		{ 16.5, 9, 6, 6, GOLD, 1, 45 },
	},
	rotate = {
		{ 5, 5, 14, 14, WHITE, 7, 0, 2.6 },
		{ 16, 8, 7, 7, GOLD, 1, 45 },
		{ 1, 9, 7, 7, GOLD, 1, 45 },
	},
	copy = {
		{ 3, 2, 13, 16, STEEL, 2 },
		{ 8, 6, 13, 16, WHITE, 2 },
		{ 11, 10, 7, 2, DARK, 1 },
		{ 11, 14, 7, 2, DARK, 1 },
	},
	paint = {
		{ 18, 4, 4, 2, STEEL, 0 },
		{ 20, 4, 2, 8, STEEL, 0 },
		{ 11, 10, 11, 2, STEEL, 0 },
		{ 11, 10, 2, 5, STEEL, 0 },
		{ 2, 2, 17, 6, RED, 2 },
		{ 10, 14, 4, 9, WOOD, 1 },
	},
	sell = {
		{ 2, 17, 14, 5, GOLD, 2 },
		{ 4, 11.5, 14, 5, WHITE, 2 },
		{ 2, 6, 14, 5, GOLD, 2 },
		{ 18.5, 5, 3, 9, GREEN, 1 },
		{ 17.5, 2, 5, 5, GREEN, 1, 45 },
	},
	-- Saldos e ajustes.
	cash = {
		{ 1, 5, 22, 14, GREEN, 2 },
		{ 3, 7, 18, 10, Color3.fromRGB(46, 160, 92), 1 },
		{ 8.5, 8.5, 7, 7, WHITE, 4 },
	},
	diamond = {
		{ 5, 5, 14, 14, BLUE, 2, 45 },
		{ 8, 8, 8, 8, Color3.fromRGB(190, 230, 255), 1, 45 },
	},
	settings = {
		{ 10, 1, 4, 22, STEEL, 1 },
		{ 10, 1, 4, 22, STEEL, 1, 45 },
		{ 10, 1, 4, 22, STEEL, 1, 90 },
		{ 10, 1, 4, 22, STEEL, 1, 135 },
		{ 4, 4, 16, 16, STEEL, 8 },
		{ 8.5, 8.5, 7, 7, DARK, 4 },
	},
}

function Icon.has(name: string): boolean
	return SHAPES[name] ~= nil
end

function Icon.new(parent: Instance, name: string, size: number): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Icon"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(size, size)
	for index, s in SHAPES[name] or {} do
		local f = Instance.new("Frame")
		f.Name = `S{index}`
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale((s[1] + s[3] / 2) / 24, (s[2] + s[4] / 2) / 24)
		f.Size = UDim2.fromScale(s[3] / 24, s[4] / 24)
		f.BackgroundColor3 = s[5]
		f.BorderSizePixel = 0
		f.Active = false -- o toque é do botão embaixo
		f.Rotation = s[7] or 0
		f.ZIndex = index
		if s[6] and s[6] > 0 then
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0, s[6] * size / 24)
			c.Parent = f
		end
		if s[8] then
			f.BackgroundTransparency = 1
			local ring = Instance.new("UIStroke")
			ring.Color = s[5]
			ring.Thickness = s[8] * size / 24
			ring.Parent = f
		end
		f.Parent = holder
	end
	holder.Parent = parent
	return holder
end

return Icon
