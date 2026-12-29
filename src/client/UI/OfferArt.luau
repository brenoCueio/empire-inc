--!strict
--[[
	OfferArt: arte 3D das ofertas da loja premium, feita só com peças.
	Dinheiro (notas, maço, maletas, cofre, barras de ouro), território com a
	área premium destacada e prédio com os andares novos.
	Ofertas ainda sem modelo usam um símbolo.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local ItemView = require(script.Parent.ItemView)
local Theme = require(script.Parent.Theme)

local OfferArt = {}

local BILL = Color3.fromRGB(98, 176, 112)
local BILL_DARK = Color3.fromRGB(58, 122, 74)
local BAND = Color3.fromRGB(240, 232, 205)
local LEATHER = Color3.fromRGB(92, 58, 36)
local STEEL = Color3.fromRGB(96, 104, 120)
local GOLD = Color3.fromRGB(255, 196, 61)
local LAND = Color3.fromRGB(96, 140, 84)
local START = Color3.fromRGB(70, 130, 210)

type Add = (
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: Color3,
	material: Enum.Material?
) -> ()

local function bundle(add: Add, x: number, y: number, z: number)
	add(x, y, z, 2.4, 0.5, 1.2, BILL)
	add(x, y, z, 0.5, 0.54, 1.24, BAND)
end

local function case(add: Add, x: number, z: number)
	add(x, 0.5, z, 4.4, 1, 3, LEATHER)
	add(x, 1.02, z, 4, 0.1, 2.6, Color3.fromRGB(40, 28, 22))
	add(x, 2.4, z - 1.55, 4.4, 2.8, 0.4, LEATHER)
	for i = 0, 2 do
		bundle(add, x + (i % 2 - 0.5) * 2, 1.3, z - 0.75 + (i // 2) * 1.4)
	end
	bundle(add, x + 1, 1.3, z + 0.65)
end

local BUILD: { [string]: (Add) -> () } = {
	notes = function(add)
		for i = 0, 3 do
			add(i * 0.35, i * 0.12, i * 0.2, 2.6, 0.08, 1.3, if i % 2 == 0 then BILL else BILL_DARK)
		end
	end,
	stack = function(add)
		for i = 0, 3 do
			bundle(add, (i % 2) * 0.15, i * 0.52, 0)
		end
	end,
	case = function(add)
		case(add, 0, 0)
	end,
	cases = function(add)
		case(add, -2.5, 0)
		case(add, 2.5, 0.6)
	end,
	safe = function(add)
		add(0, 2.5, -0.4, 5, 5, 3.4, STEEL, Enum.Material.Metal)
		add(0, 2.5, 1.32, 4.4, 4.4, 0.1, Color3.fromRGB(34, 38, 48))
		add(-3.6, 2.5, 2.4, 0.4, 4.4, 3.4, STEEL, Enum.Material.Metal) -- porta aberta
		add(-3.9, 2.5, 2.8, 0.3, 1.2, 1.2, GOLD, Enum.Material.Metal)
		for row = 0, 2 do
			for i = 0, 1 do
				bundle(add, -1 + i * 2.2, 0.7 + row * 0.55, 1.8)
			end
		end
	end,
	gold = function(add)
		for row = 0, 2 do
			for i = 0, 2 - row do
				add(
					(i - (2 - row) / 2) * 1.5,
					row * 0.75,
					0,
					1.35,
					0.7,
					3,
					GOLD,
					Enum.Material.Metal
				)
			end
		end
		bundle(add, -3, 0, 0.6)
		bundle(add, 3, 0, 0.6)
	end,
}

-- Território visto de cima: azul = início, dourado = o que a oferta libera.
local function land(add: Add, key: string)
	local gold = {}
	for _, parcel in Estate.PREMIUM_PARCEL_PASSES[key] do
		gold[parcel] = true
	end
	for x = 0, Estate.PARCELS - 1 do
		for z = 0, Estate.PARCELS - 1 do
			local on = gold[`{x},{z}`]
			local start = x == Estate.START_PX and z == Estate.START_PZ
			local height = if on then 0.6 else 0.25
			add(
				x * 2.1,
				height / 2,
				-z * 2.1,
				2,
				height,
				2,
				if on then GOLD elseif start then START else LAND
			)
		end
	end
	add((Estate.PARCELS - 1) * 1.05, 0.05, 2.2, 11, 0.1, 1.6, Color3.fromRGB(60, 62, 70)) -- rua
end

BUILD.expansionI = function(add)
	land(add, "expansionI")
end
BUILD.expansionII = function(add)
	land(add, "expansionII")
end
BUILD.skyscraper = function(add)
	for f = 1, Estate.MAX_FLOORS do
		local new = f >= Estate.PREMIUM_FLOOR_FROM
		add(0, f * 1.1, 0, 4, 0.9, 4, if new then GOLD else STEEL)
		add(0, f * 1.1 + 0.5, 0, 4.2, 0.12, 4.2, Color3.fromRGB(230, 232, 238))
	end
end

function OfferArt.draw(parent: Instance, art: string, spin: boolean?)
	local build = BUILD[art]
	if not build then
		local icon = Theme.label(parent, "Icon", 54, Theme.fonts.bold)
		icon.Size = UDim2.fromScale(1, 1)
		icon.TextXAlignment = Enum.TextXAlignment.Center
		icon.Text = art
		return
	end
	local model = Instance.new("Model")
	build(function(x, y, z, sx, sy, sz, color, material)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.Size = Vector3.new(sx, sy, sz)
		p.CFrame = CFrame.new(x, y, z)
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Parent = model
	end)
	local view = ItemView.show(parent, model, UDim2.fromScale(1, 1), UDim2.new(), spin)
	view.BackgroundTransparency = 1
end

return OfferArt
