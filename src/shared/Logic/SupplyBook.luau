--!strict
--[[
	SupplyBook: caderno de compras do jogador (V50), em profile.supply.
	Chave opcional: perfil antigo sem ela vale vazio, sem subir a versão.

	supply = {
	  no    = número do último pedido,
	  fav   = { [productId] = true },
	  got   = { [productId] = hora da última compra },
	  sold  = { d = dia, a = { [id] = un. hoje }, b = { [id] = un. ontem } },
	  lists = { { n = nome, l = { { p, u } } } },
	  last  = { { p, u } } (último pedido),
	  cart  = { { p, u } } (carrinho ainda não enviado; nil = vazio),
	  view  = { sort = string?, f = { string } } (filtros salvos),
	}
	Módulo PURO.
]]

local SupplyBook = {}

SupplyBook.MAX_FAVS = 200
SupplyBook.MAX_GOT = 300
SupplyBook.MAX_SOLD = 400
SupplyBook.MAX_LISTS = 10
SupplyBook.MAX_LINES = 40
SupplyBook.NAME_MAX = 24

-- Ordenações e filtros que o jogador pode deixar salvos.
SupplyBook.SORTS = table.freeze({
	"name",
	"cheap",
	"expensive",
	"margin",
	"profit",
	"sold",
	"recent",
})
SupplyBook.FILTERS = table.freeze({
	"fav",
	"recent",
	"never",
	"low",
	"out",
	"transit",
	"stored",
	"equipment",
	"afford",
})

function SupplyBook.new(): any
	return { no = 0, fav = {}, got = {}, lists = {} }
end

function SupplyBook.of(profile: any): any
	profile.supply = profile.supply or SupplyBook.new()
	return profile.supply
end

local function size(t: { [any]: any }?): number
	local n = 0
	for _ in t or {} do
		n += 1
	end
	return n
end

function SupplyBook.setFavorite(book: any, id: string, on: boolean): boolean
	if on and not book.fav[id] and size(book.fav) >= SupplyBook.MAX_FAVS then
		return false
	end
	book.fav[id] = if on then true else nil
	return true
end

-- Guarda o carrinho, só com produtos que existem (`known`).
function SupplyBook.setCart(
	book: any,
	lines: { { p: string, u: number } },
	known: (id: string) -> boolean
)
	local copy = {}
	for _, line in lines do
		if known(line.p) then
			table.insert(copy, { p = line.p, u = line.u })
		end
	end
	book.cart = if #copy > 0 then copy else nil
end

-- Registra a compra: número novo, último pedido e data de cada produto.
function SupplyBook.noteOrder(book: any, lines: { { p: string, u: number } }, now: number): number
	book.no += 1
	book.last = {}
	for _, line in lines do
		table.insert(book.last, { p = line.p, u = line.u })
		book.got[line.p] = now
	end
	-- Esquece as compras mais antigas: o perfil não cresce sem fim.
	local extra = size(book.got) - SupplyBook.MAX_GOT
	if extra > 0 then
		local ids = {}
		for id in book.got do
			table.insert(ids, id)
		end
		table.sort(ids, function(a, b)
			if book.got[a] ~= book.got[b] then
				return book.got[a] < book.got[b]
			end
			return a < b
		end)
		for n = 1, extra do
			book.got[ids[n]] = nil
		end
	end
	return book.no
end

-- Unidades vendidas, guardadas por hoje e ontem.
function SupplyBook.noteSold(book: any, units: { [string]: number }, now: number)
	local day = now // 86400
	local sold = book.sold
	if not sold or sold.d ~= day then
		sold = { d = day, a = {}, b = if sold and sold.d == day - 1 then sold.a else {} }
		book.sold = sold
	end
	for id, n in units do
		if n > 0 and (sold.a[id] or size(sold.a) < SupplyBook.MAX_SOLD) then
			sold.a[id] = (sold.a[id] or 0) + n
		end
	end
end

-- Vendas recentes (hoje e ontem) de todos os produtos.
function SupplyBook.recentSales(book: any, now: number): { [string]: number }
	local out: { [string]: number } = {}
	local sold = book and book.sold
	if not sold then
		return out
	end
	local day = now // 86400
	local function add(from: { [string]: number })
		for id, n in from do
			out[id] = (out[id] or 0) + n
		end
	end
	if sold.d == day then
		add(sold.a)
		add(sold.b)
	elseif sold.d == day - 1 then
		add(sold.a)
	end
	return out
end

-- Guarda uma lista (mesmo nome substitui). Devolve false se não há vaga.
function SupplyBook.saveList(book: any, name: string, lines: { { p: string, u: number } }): boolean
	local copy = {}
	for _, line in lines do
		table.insert(copy, { p = line.p, u = line.u })
	end
	for _, list in book.lists do
		if list.n == name then
			list.l = copy
			return true
		end
	end
	if #book.lists >= SupplyBook.MAX_LISTS then
		return false
	end
	table.insert(book.lists, { n = name, l = copy })
	return true
end

function SupplyBook.deleteList(book: any, name: string): boolean
	for n, list in book.lists do
		if list.n == name then
			table.remove(book.lists, n)
			return true
		end
	end
	return false
end

-- Ordenação e filtros vindos do cliente: só valores conhecidos.
function SupplyBook.cleanView(raw: any): any?
	if type(raw) ~= "table" or type(raw.f) ~= "table" then
		return nil
	end
	if raw.sort ~= nil and not table.find(SupplyBook.SORTS :: any, raw.sort) then
		return nil
	end
	if size(raw.f) > #SupplyBook.FILTERS then
		return nil
	end
	local wanted: { [string]: boolean } = {}
	for _, key in raw.f do
		if not table.find(SupplyBook.FILTERS :: any, key) then
			return nil
		end
		wanted[key] = true
	end
	local f = {}
	for _, key in SupplyBook.FILTERS do
		if wanted[key] then
			table.insert(f, key)
		end
	end
	return { sort = raw.sort, f = f }
end

local function whole(v: any, min: number): boolean
	return type(v) == "number" and v == math.floor(v) and v >= min and v < 1e12
end

local function counts(t: any, min: number): boolean
	if type(t) ~= "table" then
		return false
	end
	for k, v in t do
		if type(k) ~= "string" or not whole(v, min) then
			return false
		end
	end
	return true
end

local function linesValid(t: any): boolean
	if type(t) ~= "table" or size(t) > SupplyBook.MAX_LINES then
		return false
	end
	for _, line in t do
		if type(line) ~= "table" or type(line.p) ~= "string" or not whole(line.u, 1) then
			return false
		end
	end
	return true
end

function SupplyBook.isValid(book: any): boolean
	if book == nil then
		return true
	end
	if
		type(book) ~= "table"
		or not whole(book.no, 0)
		or type(book.fav) ~= "table"
		or type(book.lists) ~= "table"
		or not counts(book.got, 0)
		or (book.last ~= nil and not linesValid(book.last))
		or (book.cart ~= nil and not linesValid(book.cart))
		or (book.view ~= nil and SupplyBook.cleanView(book.view) == nil)
	then
		return false
	end
	for k, v in book.fav do
		if type(k) ~= "string" or v ~= true then
			return false
		end
	end
	if book.sold ~= nil then
		local s = book.sold
		if type(s) ~= "table" or not whole(s.d, 0) or not counts(s.a, 1) or not counts(s.b, 1) then
			return false
		end
	end
	for _, list in book.lists do
		if type(list) ~= "table" or type(list.n) ~= "string" or not linesValid(list.l) then
			return false
		end
	end
	return true
end

return SupplyBook
