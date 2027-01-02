--!strict
--[[
	UniformLogic: uniformes da equipe por função (13.6), sem Roblox.

	Cada função tem peça (avental, colete, camisa social ou macacão), cor da
	paleta e boné opcional. Crachá sempre. Além da cor, cada função tem um
	símbolo no crachá com forma própria (moeda, caixa, seta, gota, engrenagem, chave, estrela, ingresso), para
	quem não distingue cores. O jogador muda pelo painel; o servidor valida
	e guarda em shop.uniforms[role] = { p, c, h }.

	parts() descreve as peças (âncora, tamanho, posição, cor, forma) para o
	CustomerVisuals montar; os testes conferem a mesma descrição.
]]

local function need(name: string): any
	return if script ~= nil
		then (require :: any)((script.Parent :: any).Parent.Config[name])
		else (require :: any)(`../Config/{name}`)
end
local Brands = need("Brands")

local UniformLogic = {}

UniformLogic.PIECES = table.freeze({ "apron", "vest", "shirt", "overall", "tee" })
UniformLogic.COLORS = table.freeze({
	{ 210, 60, 60 },
	{ 240, 150, 40 },
	{ 46, 140, 90 },
	{ 60, 120, 200 },
	{ 120, 80, 160 },
	{ 40, 44, 56 },
	{ 235, 235, 230 },
	{ 230, 110, 150 },
	table.clone(Brands.LIST.bigacai.main), -- cor da marca (BRAND_COLORS)
})
-- Cor que traz a marca: quem a veste leva o logotipo no uniforme e no boné.
-- Qual marca aparece é decidido só em Config/Brands.
UniformLogic.BRAND_COLORS = table.freeze({ [9] = Brands.LIST.bigacai.id } :: { [number]: string })
UniformLogic.SYMBOLS = table.freeze({
	cashier = "coin",
	stocker = "box",
	restocker = "arrow",
	cleaner = "drop",
	mechanic = "gear",
	receptionist = "key",
	seller = "star",
	boxoffice = "ticket",
	drivethru = "burger",
	attendant = "flame",
	stationmanager = "clipboard",
	baker = "loaf",
	cupmaker = "cup",
})

export type Spec = { p: string, c: number, h: boolean }

local DEFAULTS: { [string]: Spec } = {
	cashier = { p = "vest", c = 1, h = true },
	stocker = { p = "overall", c = 2, h = true },
	restocker = { p = "apron", c = 3, h = true },
	cleaner = { p = "overall", c = 4, h = false },
	mechanic = { p = "overall", c = 5, h = true },
	receptionist = { p = "shirt", c = 6, h = false },
	seller = { p = "shirt", c = 5, h = false },
	boxoffice = { p = "vest", c = 7, h = false },
	drivethru = { p = "apron", c = 1, h = true },
	attendant = { p = "overall", c = 1, h = true },
	stationmanager = { p = "shirt", c = 1, h = false },
	baker = { p = "apron", c = 6, h = true },
	cupmaker = { p = "apron", c = 9, h = true },
}

local function isPiece(p: any): boolean
	return table.find(UniformLogic.PIECES, p) ~= nil
end

function UniformLogic.validate(role: any, p: any, c: any, h: any): boolean
	return type(role) == "string"
		and DEFAULTS[role] ~= nil
		and isPiece(p)
		and type(c) == "number"
		and c == math.floor(c)
		and c >= 1
		and c <= #UniformLogic.COLORS
		and type(h) == "boolean"
end

function UniformLogic.get(uniforms: { [string]: Spec }?, role: string): Spec
	local u = uniforms and uniforms[role]
	if u and UniformLogic.validate(role, u.p, u.c, u.h) then
		return u
	end
	return DEFAULTS[role] or { p = "shirt", c = 6, h = false }
end

function UniformLogic.isValid(uniforms: any): boolean
	if uniforms == nil then
		return true
	end
	if type(uniforms) ~= "table" then
		return false
	end
	for role, u in uniforms do
		if type(u) ~= "table" or not UniformLogic.validate(role, u.p, u.c, u.h) then
			return false
		end
	end
	return true
end

export type Piece = {
	anchor: string,
	name: string,
	size: { number },
	offset: { number },
	color: { number },
	shape: string?, -- "Ball" ou "Cylinder"; nil = bloco
	angle: number?, -- giro em Z (graus), para a seta
	brand: string?, -- marca estampada na frente (Config/Brands)
}

local function shade(c: { number }, k: number): { number }
	return {
		math.clamp(math.floor(c[1] * k), 0, 255),
		math.clamp(math.floor(c[2] * k), 0, 255),
		math.clamp(math.floor(c[3] * k), 0, 255),
	}
end

-- Cor da camisa (tronco) e das pernas para a HumanoidDescription.
function UniformLogic.body(spec: Spec): ({ number }, { number })
	local color = UniformLogic.COLORS[spec.c]
	if spec.p == "overall" then
		return color, color
	elseif spec.p == "shirt" or spec.p == "tee" then
		return color, { 40, 44, 56 }
	end
	-- Avental e colete vão por cima de uma camisa clara.
	return { 235, 235, 230 }, { 40, 44, 56 }
end

-- Peças presas ao boneco R15 (frente do boneco = -Z do UpperTorso).
function UniformLogic.parts(spec: Spec, role: string): { Piece }
	local color = UniformLogic.COLORS[spec.c]
	local out: { Piece } = {}
	if spec.p == "apron" then
		table.insert(out, {
			anchor = "UpperTorso",
			name = "UniApron",
			size = { 1.7, 1.2, 0.08 },
			offset = { 0, -0.1, -0.55 },
			color = color,
		})
		table.insert(out, {
			anchor = "LowerTorso",
			name = "UniApronSkirt",
			size = { 1.8, 1.4, 0.08 },
			offset = { 0, -0.5, -0.5 },
			color = color,
		})
	elseif spec.p == "vest" then
		for _, x in { -1, 1 } do
			table.insert(out, {
				anchor = "UpperTorso",
				name = "UniVest",
				size = { 0.75, 1.5, 0.12 },
				offset = { x * 0.5, 0, -0.52 },
				color = color,
			})
		end
		table.insert(out, {
			anchor = "UpperTorso",
			name = "UniVestBack",
			size = { 1.9, 1.5, 0.12 },
			offset = { 0, 0, 0.52 },
			color = color,
		})
	elseif spec.p == "shirt" then
		-- Camisa social: colarinho e gravata.
		table.insert(out, {
			anchor = "UpperTorso",
			name = "UniCollar",
			size = { 1.2, 0.2, 0.9 },
			offset = { 0, 0.72, -0.05 },
			color = { 245, 245, 245 },
		})
		table.insert(out, {
			anchor = "UpperTorso",
			name = "UniTie",
			size = { 0.22, 1, 0.06 },
			offset = { 0, 0.1, -0.53 },
			color = shade(color, 0.55),
		})
	elseif spec.p == "tee" then
		-- Camiseta: gola e barra das mangas claras.
		table.insert(out, {
			anchor = "UpperTorso",
			name = "UniNeck",
			size = { 0.9, 0.14, 0.85 },
			offset = { 0, 0.76, -0.05 },
			color = { 245, 245, 245 },
		})
		for _, side in { "LeftUpperArm", "RightUpperArm" } do
			table.insert(out, {
				anchor = side,
				name = "UniSleeve",
				size = { 1.06, 0.14, 1.06 },
				offset = { 0, -0.3, 0 },
				color = { 245, 245, 245 },
			})
		end
	else
		-- Macacão: alças e bolso no peito.
		for _, x in { -1, 1 } do
			table.insert(out, {
				anchor = "UpperTorso",
				name = "UniStrap",
				size = { 0.25, 1.5, 0.08 },
				offset = { x * 0.45, 0, -0.53 },
				color = shade(color, 0.7),
			})
		end
		table.insert(out, {
			anchor = "UpperTorso",
			name = "UniPocket",
			size = { 0.7, 0.45, 0.06 },
			offset = { 0, -0.35, -0.54 },
			color = shade(color, 0.7),
		})
	end
	if spec.h then
		table.insert(out, {
			anchor = "Head",
			name = "UniCap",
			size = { 1.25, 0.4, 1.25 },
			offset = { 0, 0.65, 0 },
			color = color,
		})
		table.insert(out, {
			anchor = "Head",
			name = "UniBrim",
			size = { 1, 0.1, 0.6 },
			offset = { 0, 0.5, -0.8 },
			color = color,
		})
	end
	local brand = UniformLogic.BRAND_COLORS[spec.c]
	if brand then
		-- Sobre quadrado claro, para o logotipo não perder o contorno.
		local paper = Brands.LIST[brand].paper
		local function stamp(anchor: string, size: number, offset: { number })
			table.insert(out, {
				anchor = anchor,
				name = "UniBrand",
				size = { size, size, 0.04 },
				offset = offset,
				color = paper,
				brand = brand,
			})
		end
		if spec.p == "apron" then
			stamp("LowerTorso", 1, { 0, -0.5, -0.56 })
		elseif spec.p == "tee" then
			stamp("UpperTorso", 0.85, { -0.25, 0, -0.55 })
		else
			stamp("UpperTorso", 0.5, { -0.5, 0.25, -0.61 })
		end
		if spec.h then
			stamp("Head", 0.38, { 0, 0.66, -0.64 })
		end
	end
	-- Crachá branco com o símbolo da função (forma diferente por função).
	table.insert(out, {
		anchor = "UpperTorso",
		name = "UniBadge",
		size = { 0.5, 0.35, 0.05 },
		offset = { 0.5, 0.35, -0.6 },
		color = { 250, 250, 250 },
	})
	local symbol = UniformLogic.SYMBOLS[role]
	local dark = { 30, 30, 34 }
	if symbol == "coin" then
		table.insert(out, {
			anchor = "UpperTorso",
			name = "UniSymbol",
			size = { 0.04, 0.22, 0.22 },
			offset = { 0.5, 0.35, -0.64 },
			color = { 220, 170, 40 },
			shape = "Cylinder",
		})
	elseif symbol == "box" then
		table.insert(out, {
			anchor = "UpperTorso",
			name = "UniSymbol",
			size = { 0.2, 0.2, 0.04 },
			offset = { 0.5, 0.35, -0.64 },
			color = { 160, 110, 60 },
		})
	elseif symbol == "arrow" then
		table.insert(out, {
			anchor = "UpperTorso",
			name = "UniSymbol",
			size = { 0.06, 0.22, 0.04 },
			offset = { 0.5, 0.33, -0.64 },
			color = dark,
		})
		for _, a in { 45, -45 } do
			table.insert(out, {
				anchor = "UpperTorso",
				name = "UniSymbol",
				size = { 0.06, 0.14, 0.04 },
				offset = { 0.5 + (if a > 0 then -0.04 else 0.04), 0.4, -0.64 },
				color = dark,
				angle = a,
			})
		end
	elseif symbol == "drop" then
		table.insert(out, {
			anchor = "UpperTorso",
			name = "UniSymbol",
			size = { 0.2, 0.2, 0.2 },
			offset = { 0.5, 0.33, -0.64 },
			color = { 60, 140, 230 },
			shape = "Ball",
		})
	elseif symbol == "key" then
		-- Chave: argola redonda e haste.
		table.insert(out, {
			anchor = "UpperTorso",
			name = "UniSymbol",
			size = { 0.04, 0.12, 0.12 },
			offset = { 0.44, 0.35, -0.64 },
			color = { 220, 180, 60 },
			shape = "Cylinder",
		})
		table.insert(out, {
			anchor = "UpperTorso",
			name = "UniSymbol",
			size = { 0.16, 0.04, 0.04 },
			offset = { 0.56, 0.35, -0.64 },
			color = { 220, 180, 60 },
		})
	elseif symbol == "loaf" then
		-- Pão: filão claro com dois cortes escuros.
		table.insert(out, {
			anchor = "UpperTorso",
			name = "UniSymbol",
			size = { 0.28, 0.14, 0.04 },
			offset = { 0.5, 0.35, -0.64 },
			color = { 206, 140, 70 },
		})
		for _, x in { 0.45, 0.55 } do
			table.insert(out, {
				anchor = "UpperTorso",
				name = "UniSymbol",
				size = { 0.03, 0.1, 0.04 },
				offset = { x, 0.35, -0.67 },
				color = { 110, 66, 30 },
				angle = 25,
			})
		end
	elseif symbol == "star" then
		-- Estrela: dois quadrados girados.
		for _, a in { 0, 45 } do
			table.insert(out, {
				anchor = "UpperTorso",
				name = "UniSymbol",
				size = { 0.14, 0.14, 0.04 },
				offset = { 0.5, 0.35, -0.64 },
				color = { 240, 200, 70 },
				angle = a,
			})
		end
	elseif symbol == "ticket" then
		-- Ingresso: retângulo largo com faixa escura.
		table.insert(out, {
			anchor = "UpperTorso",
			name = "UniSymbol",
			size = { 0.24, 0.12, 0.04 },
			offset = { 0.5, 0.35, -0.64 },
			color = { 230, 90, 90 },
		})
		table.insert(out, {
			anchor = "UpperTorso",
			name = "UniSymbol",
			size = { 0.03, 0.12, 0.05 },
			offset = { 0.56, 0.35, -0.64 },
			color = { 90, 30, 30 },
		})
	elseif symbol == "flame" then
		-- Gota de combustível: quadrado girado com miolo claro.
		for k, c in { { 255, 150, 40 }, { 255, 225, 120 } } do
			table.insert(out, {
				anchor = "UpperTorso",
				name = "UniSymbol",
				size = { 0.2 / k, 0.2 / k, 0.03 + k * 0.01 },
				offset = { 0.5, 0.35, -0.64 },
				color = c,
				angle = 45,
			})
		end
	elseif symbol == "clipboard" then
		-- Prancheta: folha clara, presilha e duas linhas.
		for _, p in
			{
				{ 0.17, 0.22, 0.35, 0.04, { 245, 246, 250 } },
				{ 0.08, 0.04, 0.46, 0.05, { 90, 96, 110 } },
				{ 0.11, 0.02, 0.38, 0.05, { 210, 60, 60 } },
				{ 0.11, 0.02, 0.32, 0.05, { 90, 96, 110 } },
			} :: { any }
		do
			table.insert(out, {
				anchor = "UpperTorso",
				name = "UniSymbol",
				size = { p[1], p[2], p[4] },
				offset = { 0.5, p[3], -0.64 },
				color = p[5],
			})
		end
	elseif symbol == "burger" then
		-- Lanche: pão, carne e pão.
		for k, c in { { 224, 160, 80 }, { 110, 60, 40 }, { 224, 160, 80 } } do
			table.insert(out, {
				anchor = "UpperTorso",
				name = "UniSymbol",
				size = { 0.2, 0.05, 0.04 },
				offset = { 0.5, 0.35 + (2 - k) * 0.055, -0.64 },
				color = c,
			})
		end
	elseif symbol == "cup" then
		-- Copo: corpo claro, açaí roxo em cima e canudo inclinado.
		for _, p in
			{
				{ 0.14, 0.14, 0.5, 0.31, { 200, 204, 214 }, 0 },
				{ 0.18, 0.06, 0.5, 0.41, { 92, 30, 78 }, 0 },
				{ 0.03, 0.12, 0.54, 0.47, { 230, 56, 59 }, -20 },
			} :: { any }
		do
			table.insert(out, {
				anchor = "UpperTorso",
				name = "UniSymbol",
				size = { p[1], p[2], 0.04 },
				offset = { p[3], p[4], -0.64 },
				color = p[5],
				angle = p[6],
			})
		end
	elseif symbol == "gear" then
		-- Engrenagem: disco com dois dentes cruzados.
		table.insert(out, {
			anchor = "UpperTorso",
			name = "UniSymbol",
			size = { 0.04, 0.16, 0.16 },
			offset = { 0.5, 0.35, -0.64 },
			color = { 120, 124, 134 },
			shape = "Cylinder",
		})
		for _, a in { 0, 90 } do
			table.insert(out, {
				anchor = "UpperTorso",
				name = "UniSymbol",
				size = { 0.24, 0.05, 0.04 },
				offset = { 0.5, 0.35, -0.64 },
				color = { 120, 124, 134 },
				angle = a,
			})
		end
	end
	return out
end

return UniformLogic
