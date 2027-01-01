--!strict
--[[
	ItemFacts: o que a ficha do Construir diz sobre uma peça.

	Só entra o que o jogo faz de verdade: capacidade, variedades e acesso vêm
	das mesmas tabelas que o servidor usa. Peça sem uma propriedade não
	mostra a linha. Cada fato é { chave de texto, parâmetros }.
	Módulo PURO (testado com Lune).
]]

local AccessNeeds = if script ~= nil
	then require(script.Parent.Parent.Config.AccessNeeds)
	else (require :: any)("../Config/AccessNeeds")
local Products = if script ~= nil
	then require(script.Parent.Parent.Config.Products)
	else (require :: any)("../Config/Products")
local Store = if script ~= nil
	then require(script.Parent.Parent.Config.Store)
	else (require :: any)("../Config/Store")
local Machines = if script ~= nil
	then require(script.Parent.Parent.Config.Machines)
	else (require :: any)("../Config/Machines")
local SpotLogic = if script ~= nil
	then require(script.Parent.SpotLogic)
	else (require :: any)("./SpotLogic")
local CatalogFind = if script ~= nil
	then require(script.Parent.CatalogFind)
	else (require :: any)("./CatalogFind")

local ItemFacts = {}

export type Fact = { key: string, params: { [string]: any }? }

function ItemFacts.of(item: any, at: { string }, seg: { string }, models: number): { Fact }
	local out: { Fact } = {}
	local function add(key: string, params: { [string]: any }?)
		table.insert(out, { key = "cat.fact." .. key, params = params })
	end
	add(if item.layer == "edge" then "edge" else "size", { w = item.w, d = item.d })
	local display = Store.DISPLAYS[item.id]
	if display and display.kind ~= "demo" then
		add("units", { n = display.units })
		add("sections", { n = display.sections or 1 })
	elseif display then
		add("demo")
	end
	if Products.STORAGE[item.id] then
		add("boxes", { n = Products.STORAGE[item.id] })
	end
	local machine = Machines.LIST[item.id]
	if machine and machine.play then
		add("play", { price = machine.play.price, s = machine.seconds, n = machine.play.seats })
	elseif machine then
		add("vending", { slots = machine.slots, n = machine.slots * machine.units })
		add("vendingStock")
	end
	local own = Store.SELF_CHECKOUTS[item.id]
	if own then
		add(`self.{own.goods}`, { n = own.units })
		add("self.speed")
	end
	if Store.STATIONS[item.id] then
		add("station")
	end
	for _, need in AccessNeeds.ITEMS[item.id] or {} do
		if need.role ~= "queue" then
			add(`access.{need.side}.{need.who}`)
		end
	end
	local traits = CatalogFind.traits(item, at, seg)
	if traits.lit then
		add("lit")
	end
	if traits.moving then
		add("moving")
	end
	if models > 1 then
		add("models", { n = models })
	end
	add("paint")
	add(if SpotLogic.isSpot(item.id) then "spot" else "refund")
	return out
end

return ItemFacts
