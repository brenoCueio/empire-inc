--!strict
--[[
	DevFill: abastece os expositores que já estão no terreno (painel Dev, só DEV
	e TESTE). Não monta nada: quem testa um móvel novo coloca a peça, aperta o
	botão e espera um cliente comprar.

	Módulo PURO: recebe o perfil da loja e as tabelas de produtos e peças.
]]

-- No Roblox, pelo script; no Lune (testes), pelo caminho relativo.
local ShopLogic = if script ~= nil
	then require(script.Parent.ShopLogic)
	else (require :: any)("./ShopLogic")

local DevFill = {}

-- Peça com mercadoria própria: a categoria que combina com ela.
DevFill.CATEGORY = table.freeze({
	produce_stand = "produce",
	produce_stand_metal = "produce",
	freezer_island = "frozen",
	freezer_upright = "frozen",
	fridge_drinks = "drinks",
	fridge_dairy = "dairy",
	parts_shelf = "autoparts",
} :: { [string]: string })

-- Reposições que ficam no depósito, para ver o repositor trabalhar.
DevFill.SPARE = 2

local function options(d: any, item: string, level: number, products: any, config: any): { string }
	local category = DevFill.CATEGORY[item]
	local general, segment = {}, {}
	for _, p in products.LIST do
		if
			(p.unlockLevel or 1) <= level
			and ShopLogic.accepts(d.kind, p, config)
			and (category == nil or p.category == category)
		then
			table.insert(if p.segment then segment else general, p.id)
		end
	end
	return if #general > 0 then general else segment
end

-- Completa todo expositor: o produto que já está nele, o fixado pelo dono ou
-- um que combine com a peça. Devolve peças (ou seções) e unidades postas.
function DevFill.shelves(
	shop: any,
	layout: { [string]: any },
	level: number,
	products: any,
	config: any
): (number, number)
	local pieces, units = 0, 0
	local used: { [string]: number } = {}
	for _, d in ShopLogic.displays(layout, config) do
		local entry = ShopLogic.entryOf(layout, d.pid)
		local item = entry.i
		local shelf = shop.shelves[d.pid]
		local pick: string? = if shelf and shelf.u > 0
			then shelf.p
			else ShopLogic.assigned(shop, d.pid)
		if not pick then
			local list = options(d, item, level, products, config)
			if #list > 0 then
				-- Produtos diferentes em peças iguais.
				pick = list[(used[item] or 0) % #list + 1]
				used[item] = (used[item] or 0) + 1
			end
		end
		local product = pick and products.get(pick)
		if product then
			local before = if shelf and shelf.p == pick then shelf.u else 0
			if before < d.units then
				pieces += 1
				units += d.units - before
				shop.shelves[d.pid] = { p = product.id, u = d.units }
			end
			local spare = math.ceil(DevFill.SPARE * d.units / math.max(1, product.unitsPerBox))
			shop.stock[product.id] = math.max(shop.stock[product.id] or 0, spare)
			-- Eletrônicos: o exposto é mostruário; o cliente leva o lacrado.
			if product.sealed then
				for _, addon in product.addons or {} do
					shop.stock[addon] = math.max(shop.stock[addon] or 0, spare)
				end
			end
		end
	end
	return pieces, units
end

return DevFill
