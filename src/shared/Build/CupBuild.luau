--!strict
--[[
	CupBuild: copo montado em camadas, igual ao pedido do cliente.

	Um código curto descreve o pedido ("acai_500|cream_banana|granola,banana")
	e viaja num atributo. Cada aparelho desenha o copo a partir dele com peças
	reaproveitadas: copo, açaí, creme, complementos, coberturas e colher. Nenhuma
	combinação vira um modelo salvo.

	`steps` mostra só as primeiras etapas (montagem no balcão); `simple` é a
	versão de longe, com 4 peças. O copo nasce em pé, com o fundo em `cf` e o
	rótulo virado para -Z (a frente de quem segura). Funciona no Roblox e no Lune.
]]

local RecipeLogic = if script ~= nil
	then require(script.Parent.Parent.Logic.RecipeLogic)
	else (require :: any)("../Logic/RecipeLogic")
local Brands = if script ~= nil
	then require(script.Parent.Parent.Config.Brands)
	else (require :: any)("../Config/Brands")

type Rgb = { number }

local CupBuild = {}

-- Etapas: 1 copo, 2 açaí, 3 creme do sabor, 4 complementos, 5 coberturas, 6 colher.
CupBuild.STEPS = 6
CupBuild.MAX_TOPPINGS = 4
CupBuild.BRAND = "bigacai"

-- Altura e largura (studs), um pouco maiores que o real para a marca se ler.
local CUPS: { [string]: { number } } = {
	cup_150 = { 0.5, 0.42 },
	cup_300 = { 0.64, 0.48 },
	cup_400 = { 0.72, 0.5 },
	cup_500 = { 0.8, 0.54 },
	cup_700 = { 0.95, 0.58 },
	cup_1000 = { 0.72, 0.84 }, -- pote
}

local ACAI: Rgb = { 64, 18, 70 }
CupBuild.COLORS = table.freeze({
	cream = { 248, 244, 232 },
	cream_banana = { 250, 228, 130 },
	cream_strawberry = { 242, 130, 150 },
	cream_passion = { 246, 190, 50 },
	cream_cupuacu = { 240, 234, 205 },
	cream_milk = { 255, 252, 244 },
	cream_choco = { 110, 66, 42 },
	cream_pacoca = { 206, 162, 104 },
	cream_special = { 226, 196, 236 },
	granola = { 196, 150, 82 },
	banana = { 246, 220, 96 },
	pacoca = { 200, 150, 90 },
	strawberry = { 220, 40, 54 },
	milk_powder = { 255, 250, 236 },
	peanut = { 186, 124, 66 },
	sprinkles = { 84, 46, 30 },
	cereal = { 232, 180, 84 },
	marshmallow = { 252, 214, 226 },
	gummies = { 90, 200, 90 },
	choco_balls = { 72, 40, 28 },
	confetti = { 60, 140, 230 },
	rice_flakes = { 244, 228, 190 },
	color_cereal = { 240, 110, 60 },
	condensed = { 250, 236, 196 },
	hazelnut = { 92, 52, 30 },
	syrup = { 58, 30, 20 },
	syrup_strawberry = { 200, 20, 50 },
	syrup_caramel = { 198, 120, 30 },
} :: { [string]: Rgb })

-- Escorrem por cima (fita); o resto são pedaços.
local SAUCE: { [string]: boolean } = {
	condensed = true,
	hazelnut = true,
	syrup = true,
	syrup_strawberry = true,
	syrup_caramel = true,
}
local ROUND: { [string]: boolean } =
	{ choco_balls = true, confetti = true, color_cereal = true, gummies = true }

export type Look = { cup: string, flavor: string, solids: { string }, sauces: { string } }

-- nil quando o código não é de um copo de açaí (sorvete, lanche, texto ruim).
function CupBuild.decode(code: any): Look?
	if type(code) ~= "string" then
		return nil
	end
	local sizeId, flavor, extras = string.match(code, "^([%w_]+)|([%w_]*)|([%w_,]*)$")
	local menu = RecipeLogic.ACAI
	local size: any
	for _, s in menu.sizes do
		if s.id == sizeId then
			size = s
		end
	end
	if not size then
		return nil
	end
	local list: { string } = {}
	-- O que já vem na receita (Big Copão) aparece junto com o que foi pedido.
	for k in size.base do
		if menu.extras[k] then
			table.insert(list, k)
		end
	end
	table.sort(list)
	for k in string.gmatch(extras :: string, "[^,]+") do
		if menu.extras[k] and not table.find(list, k) then
			table.insert(list, k)
		end
	end
	local look: Look = {
		cup = size.cup,
		flavor = if CupBuild.COLORS[flavor :: string] then flavor :: string else "cream",
		solids = {},
		sauces = {},
	}
	for i, k in list do
		if i <= CupBuild.MAX_TOPPINGS then
			table.insert(if SAUCE[k] then look.sauces else look.solids, k)
		end
	end
	return look
end

-- Altura do copo, para apoiar e segurar.
function CupBuild.height(look: Look): number
	return (CUPS[look.cup] or CUPS.cup_500)[1]
end

function CupBuild.parts(
	rbx: any,
	look: Look,
	cf: any,
	steps: number?,
	simple: boolean?,
	lid: boolean? -- tampa para viagem, no lugar de complementos e colher
): { any }
	local upTo = steps or CupBuild.STEPS
	local size = CUPS[look.cup] or CUPS.cup_500
	local h, w = size[1], size[2]
	local brand = Brands.LIST[CupBuild.BRAND]
	local out = {}
	local function add(
		name: string,
		shape: string,
		sx: number,
		sy: number,
		sz: number,
		at: any,
		rgb: Rgb
	): any
		local p = rbx.Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Massless = true
		p.Material = rbx.Enum.Material.SmoothPlastic
		p.TopSurface = rbx.Enum.SurfaceType.Smooth
		p.BottomSurface = rbx.Enum.SurfaceType.Smooth
		p.Color = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		if shape == "cyl" then
			p.Shape = rbx.Enum.PartType.Cylinder
			p.Size = rbx.Vector3.new(sy, sx, sz)
			p.CFrame = cf * at * rbx.CFrame.Angles(0, 0, math.pi / 2)
		else
			if shape == "ball" then
				p.Shape = rbx.Enum.PartType.Ball
			end
			p.Size = rbx.Vector3.new(sx, sy, sz)
			p.CFrame = cf * at
		end
		table.insert(out, p)
		return p
	end
	local function at(x: number, y: number, z: number): any
		return rbx.CFrame.new(x, y, z)
	end
	add("Cup", "cyl", w, h, w, at(0, h / 2, 0), brand.paper)
	add("CupBand", "cyl", w * 1.03, h * 0.16, w * 1.03, at(0, h * 0.1, 0), brand.main)
	if not simple then
		local label = add(
			"CupLabel",
			"box",
			w * 0.72,
			h * 0.62,
			0.03,
			at(0, h * 0.54, -w / 2 - 0.01),
			brand.paper
		)
		label:SetAttribute("Brand", brand.id)
		label:SetAttribute("BrandFace", "Front")
		label:AddTag("EmpireBrand")
	end
	if upTo >= 2 then
		add("Acai", "cyl", w * 0.94, 0.1, w * 0.94, at(0, h + 0.03, 0), ACAI)
	end
	if upTo >= 3 then
		local c = CupBuild.COLORS[look.flavor]
		add("Cream", "cyl", w * 0.66, 0.08, w * 0.66, at(0, h + 0.1, 0), c)
	end
	if lid then
		add("Lid", "cyl", w * 1.08, 0.1, w * 1.08, at(0, h + 0.1, 0), brand.paper)
		add("LidTop", "cyl", w * 0.7, 0.1, w * 0.7, at(0, h + 0.18, 0), brand.main)
		return out
	end
	if simple then
		return out
	end
	local top = h + 0.14
	if upTo >= 4 then
		for i, k in look.solids do
			local a = math.pi / 4 + (i - 1) * math.pi / 2
			local s = w * 0.3
			local spot = at(math.cos(a) * w * 0.26, top + s * 0.25, math.sin(a) * w * 0.26)
			add(
				`Topping{i}`,
				if ROUND[k] then "ball" else "box",
				s,
				s,
				s,
				if ROUND[k] then spot else spot * rbx.CFrame.Angles(0.5, a, 0.3),
				CupBuild.COLORS[k]
			)
		end
	end
	if upTo >= 5 then
		for i, k in look.sauces do
			local turn = rbx.CFrame.Angles(0, i * 0.9, 0)
			add(
				`Sauce{i}`,
				"box",
				w * 0.9,
				0.05,
				w * 0.16,
				at(0, top + i * 0.02, 0) * turn,
				CupBuild.COLORS[k]
			)
		end
	end
	if upTo >= 6 then
		local lean = rbx.CFrame.Angles(0, 0, -0.35)
		add("Spoon", "box", 0.07, h * 0.7, 0.05, at(w * 0.28, h + h * 0.22, 0) * lean, brand.accent)
	end
	return out
end

-- Sacola da marca para viagem, com os copos tampados aparecendo na boca.
-- `cf` = centro da sacola; codes = pedidos separados por ";" (até BAG_CUPS).
CupBuild.BAG_CUPS = 2
CupBuild.BAG = table.freeze({ 1.3, 1.1, 0.7 })
function CupBuild.bag(rbx: any, codes: string, cf: any): { any }
	local brand = Brands.LIST[CupBuild.BRAND]
	local W, H, D = CupBuild.BAG[1], CupBuild.BAG[2], CupBuild.BAG[3]
	local out = {}
	local function add(
		name: string,
		sx: number,
		sy: number,
		sz: number,
		y: number,
		rgb: Rgb,
		mark: boolean?
	)
		local p = rbx.Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Massless = true
		p.Material = rbx.Enum.Material.SmoothPlastic
		p.Size = rbx.Vector3.new(sx, sy, sz)
		p.Color = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		p.CFrame = cf * rbx.CFrame.new(0, y, 0)
		if mark then
			p:SetAttribute("Brand", brand.id)
			p:SetAttribute("BrandBoth", true)
			p:AddTag("EmpireBrand")
		end
		table.insert(out, p)
	end
	add("BrandBag", W, H, D, 0, brand.main)
	add("BrandBagTrim", W + 0.02, 0.1, D + 0.02, H / 2 - 0.03, brand.accent)
	add("BrandBagLogo", 0.8, 0.8, D + 0.04, -0.06, brand.paper, true)
	local n = 0
	for code in string.gmatch(codes, "[^;]+") do
		local look = CupBuild.decode(code)
		if look and n < CupBuild.BAG_CUPS then
			n += 1
			-- A tampa passa da boca; o resto do copo fica dentro.
			local y = H / 2 + 0.12 - CupBuild.height(look)
			local x = if n == 1 then -0.32 else 0.32
			for _, p in CupBuild.parts(rbx, look, cf * rbx.CFrame.new(x, y, 0), nil, true, true) do
				table.insert(out, p)
			end
		end
	end
	return out
end

return table.freeze(CupBuild)
