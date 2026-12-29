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
	-- Categorias do Construir.
	all = {
		{ 3, 3, 8, 8, GOLD, 2 },
		{ 13, 3, 8, 8, BLUE, 2 },
		{ 3, 13, 8, 8, GREEN, 2 },
		{ 13, 13, 8, 8, RED, 2 },
	},
	favorites = {
		{ 6, 6, 12, 12, GOLD, 1, 45 },
		{ 6, 6, 12, 12, GOLD, 1 },
	},
	recent = {
		{ 3, 3, 18, 18, STEEL, 9, 0, 2.4 },
		{ 11, 6, 2, 7, GOLD, 1 },
		{ 11, 11, 6, 2, GOLD, 1 },
	},
	gifts = {
		{ 4, 10, 16, 12, RED, 2 },
		{ 2, 6, 20, 5, RED, 2 },
		{ 10, 3, 4, 19, GOLD, 1 },
	},
	structure = {
		{ 2, 4, 9, 5, RED, 1 },
		{ 13, 4, 9, 5, RED, 1 },
		{ 2, 10.5, 5, 5, RED, 1 },
		{ 9, 10.5, 9, 5, RED, 1 },
		{ 20, 10.5, 2, 5, RED, 1 },
		{ 2, 17, 9, 5, RED, 1 },
		{ 13, 17, 9, 5, RED, 1 },
	},
	openings = {
		{ 4, 2, 16, 20, WOOD_DARK, 1 },
		{ 6, 4, 12, 18, WOOD, 1 },
		{ 8, 6, 8, 6, BLUE, 1 },
		{ 14.5, 14, 2, 2, GOLD, 1 },
	},
	circulation = {
		{ 2, 17, 20, 4, STEEL, 1 },
		{ 7, 12, 15, 4, STEEL, 1 },
		{ 12, 7, 10, 4, STEEL, 1 },
		{ 17, 2, 5, 4, STEEL, 1 },
	},
	roads = {
		{ 4, 1, 16, 22, STEEL, 2 },
		{ 11, 3, 2, 4, GOLD, 0 },
		{ 11, 10, 2, 4, GOLD, 0 },
		{ 11, 17, 2, 4, GOLD, 0 },
	},
	functional = {
		{ 5, 2, 10, 7, BLUE, 1 },
		{ 9, 9, 2, 3, STEEL, 0 },
		{ 2, 12, 20, 4, WHITE, 1 },
		{ 4, 16, 16, 6, STEEL, 1 },
		{ 10, 18, 4, 2, GOLD, 0 },
	},
	furniture = {
		{ 6, 2, 12, 9, WOOD, 2 },
		{ 5, 12, 14, 4, WOOD_DARK, 1 },
		{ 6, 16, 2.5, 6, WOOD, 0 },
		{ 15.5, 16, 2.5, 6, WOOD, 0 },
	},
	decor = {
		{ 2, 3, 20, 18, GOLD, 1 },
		{ 4, 5, 16, 14, BLUE, 0 },
		{ 4, 13, 16, 6, GREEN, 0 },
		{ 14, 6.5, 4, 4, WHITE, 2 },
	},
	lighting = {
		{ 6, 2, 12, 12, GOLD, 6 },
		{ 9, 12, 6, 4, GOLD, 0 },
		{ 9, 17, 6, 2, STEEL, 1 },
		{ 10, 20, 4, 2, STEEL, 1 },
	},
	landscape = {
		{ 10, 13, 4, 10, WOOD, 1 },
		{ 5, 2, 14, 13, GREEN, 6 },
		{ 2, 7, 9, 8, GREEN, 4 },
		{ 13, 7, 9, 8, GREEN, 4 },
	},
	logistics = {
		{ 3, 12, 8.5, 8, WOOD, 1 },
		{ 12.5, 12, 8.5, 8, WOOD, 1 },
		{ 8, 3, 8.5, 8, WOOD, 1 },
		{ 11, 3, 2.5, 3, GOLD, 0 },
		{ 1, 21, 22, 2, STEEL, 0 },
	},
	signs = {
		{ 2, 3, 20, 10, BLUE, 2 },
		{ 5, 6, 14, 1.6, WHITE, 0 },
		{ 5, 9, 9, 1.6, WHITE, 0 },
		{ 11, 13, 2, 10, STEEL, 0 },
	},
	vehicles = {
		{ 6, 5, 12, 7, BLUE, 3 },
		{ 1, 10, 22, 8, RED, 3 },
		{ 4, 15, 6, 6, DARK, 3 },
		{ 14, 15, 6, 6, DARK, 3 },
	},
	fun = {
		{ 1, 7, 22, 11, STEEL, 5 },
		{ 5, 11.5, 6, 2, DARK, 0 },
		{ 7, 9.5, 2, 6, DARK, 0 },
		{ 14, 12.5, 3, 3, RED, 2 },
		{ 17.5, 9.5, 3, 3, GOLD, 2 },
	},
	seasonal = {
		{ 11, 1, 2, 22, WHITE, 1 },
		{ 11, 1, 2, 22, WHITE, 1, 60 },
		{ 11, 1, 2, 22, WHITE, 1, 120 },
		{ 9, 9, 6, 6, BLUE, 1, 45 },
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
