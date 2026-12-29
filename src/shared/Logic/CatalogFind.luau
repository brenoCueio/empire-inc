--!strict
--[[
	CatalogFind: busca e filtros do Construir. Entende português e inglês,
	sem acento, singular e plural, sinônimos (Config/SearchWords), o nome da
	categoria e do negócio, e um erro de digitação. Todas as palavras da busca
	precisam bater. O resultado vem do mais parecido para o menos, junto dos
	assuntos em que cada peça aparece. Módulo PURO.
]]

local CatalogSearch: any = if script ~= nil
	then require(script.Parent.CatalogSearch)
	else (require :: any)("./CatalogSearch")

local CatalogFind = {}

export type Entry = { id: string, name: { string }, extra: { string }, label: { string } }
export type Finder = {
	entries: { Entry },
	groups: { { string } },
	skip: string,
	byWord: { [string]: { number } }, -- palavra -> grupos de sinônimos
}
export type Filter = {
	order: string?, -- nil | "cheap" | "expensive"
	min: number?,
	max: number?,
	affordable: boolean?,
	size: string?, -- "1x1", "1x2", "2x2", "2x3", "3x3", "big"
	traits: { [string]: boolean }?,
	segments: { [string]: boolean }?,
}

local EXACT, PREFIX, EXTRA, SYNONYM, LABEL, TYPO = 100, 60, 50, 40, 25, 10

-- Singular simples das duas línguas. Vale igual para a busca e para os
-- nomes, então um radical estranho não atrapalha.
function CatalogFind.stem(word: string): string
	if #word <= 3 or string.sub(word, -2) == "ss" then
		return word
	end
	for _, rule in
		{ { "oes", "ao" }, { "aes", "ao" }, { "ais", "al" }, { "eis", "el" }, { "ns", "m" } }
	do
		if string.sub(word, -#rule[1]) == rule[1] then
			return string.sub(word, 1, -#rule[1] - 1) .. rule[2]
		end
	end
	if string.match(word, "[zr]es$") then
		return string.sub(word, 1, -3)
	end
	if string.sub(word, -1) == "s" then
		return string.sub(word, 1, -2)
	end
	return word
end

function CatalogFind.words(text: string): { string }
	local out = {}
	for word in string.gmatch(CatalogSearch.normalize(text), "[%w]+") do
		table.insert(out, CatalogFind.stem(word))
	end
	return out
end

-- Distância de edição (trocar, faltar, sobrar ou inverter letras), até `max`.
function CatalogFind.near(a: string, b: string, max: number): boolean
	if math.abs(#a - #b) > max then
		return false
	end
	local older: { number } = {}
	local prev: { number } = {}
	for j = 0, #b do
		prev[j + 1] = j
	end
	for i = 1, #a do
		local row: { number } = { i }
		local best = i
		for j = 1, #b do
			local same = string.byte(a, i) == string.byte(b, j)
			local v = math.min(prev[j + 1] + 1, row[j] + 1, prev[j] + (if same then 0 else 1))
			if
				i > 1
				and j > 1
				and string.byte(a, i) == string.byte(b, j - 1)
				and string.byte(a, i - 1) == string.byte(b, j)
			then
				v = math.min(v, older[j - 1] + 1)
			end
			row[j + 1] = v
			best = math.min(best, v)
		end
		if best > max then
			return false
		end
		older, prev = prev, row
	end
	return prev[#b + 1] <= max
end

-- `docs`: por peça, nomes nas duas línguas, sinônimos próprios e os nomes das
-- categorias e negócios. Nome composto ("Portas e janelas") fica de fora:
-- buscar "porta" não deve trazer janelas.
function CatalogFind.new(
	docs: { { id: string, names: string, extra: string, labels: { string } } },
	config: any
): Finder
	local entries = {}
	for _, doc in docs do
		local label = {}
		for _, text in doc.labels do
			if not string.find(text, " e ") and not string.find(text, " and ") then
				for _, w in CatalogFind.words(text) do
					if not string.find(config.SKIP, ` {w} `, 1, true) then
						table.insert(label, w)
					end
				end
			end
		end
		table.insert(entries, {
			id = doc.id,
			name = CatalogFind.words(doc.names),
			extra = CatalogFind.words(doc.extra),
			label = label,
		})
	end
	local groups, byWord = {}, {}
	for n, line in config.GROUPS do
		groups[n] = CatalogFind.words(line)
		for _, w in groups[n] do
			byWord[w] = byWord[w] or {}
			table.insert(byWord[w], n)
		end
	end
	return { entries = entries, groups = groups, skip = config.SKIP, byWord = byWord }
end

local function direct(entry: Entry, word: string): number
	local best = 0
	for _, w in entry.name do
		if w == word then
			return EXACT
		elseif #word >= 2 and string.sub(w, 1, #word) == word then
			best = PREFIX
		end
	end
	if best == 0 and table.find(entry.extra, word) then
		best = EXTRA
	end
	return best
end

local function related(entry: Entry, word: string, others: { [string]: boolean }): number
	for _, w in entry.name do
		if others[w] then
			return SYNONYM
		end
	end
	for _, w in entry.label do
		if w == word or (#word >= 4 and string.sub(w, 1, #word) == word) then
			return LABEL
		end
	end
	return 0
end

function CatalogFind.find(finder: Finder, query: string): { string }
	local scores: { [string]: number } = {}
	local alive: { Entry } = finder.entries
	local used = false
	for _, word in CatalogFind.words(query) do
		if string.find(finder.skip, ` {word} `, 1, true) then
			continue
		end
		used = true
		local others: { [string]: boolean } = {}
		for _, n in finder.byWord[word] or {} do
			for _, w in finder.groups[n] do
				others[w] = true
			end
		end
		local nextAlive = {}
		for _, entry in alive do
			local s = direct(entry, word)
			if s == 0 then
				s = related(entry, word, others)
			end
			if s > 0 then
				scores[entry.id] = (scores[entry.id] or 0) + s
				table.insert(nextAlive, entry)
			end
		end
		if #nextAlive == 0 and #word >= 4 then
			local max = if #word >= 8 then 2 else 1
			for _, entry in alive do
				for _, w in entry.name do
					if #w >= 4 and CatalogFind.near(word, w, max) then
						scores[entry.id] = (scores[entry.id] or 0) + TYPO
						table.insert(nextAlive, entry)
						break
					end
				end
			end
		end
		alive = nextAlive
	end
	if not used then
		return {}
	end
	local place, ids = {}, {}
	for n, entry in alive do
		place[entry.id] = n
		table.insert(ids, entry.id)
	end
	table.sort(ids, function(a, b)
		if scores[a] ~= scores[b] then
			return scores[a] > scores[b]
		end
		return place[a] < place[b]
	end)
	return ids
end

-- Características de uma peça para os filtros.
function CatalogFind.traits(item: any, at: { string }, seg: { string }): { [string]: boolean }
	local out: { [string]: boolean } = {}
	local function has(prefix: string): boolean
		for _, p in at do
			if string.sub(p, 1, #prefix) == prefix then
				return true
			end
		end
		return false
	end
	out.functional = item.special ~= nil or has("functional.") or has("circulation.")
	out.decorative = has("decor.") or has("landscape.") or has("seasonal.")
	out.lit = has("lighting.") or has("signs.neon") or has("signs.screens") or has("signs.store")
	out.moving = has("decor.moving")
	out.storage = has("functional.storage")
		or has("functional.displays")
		or has("furniture.cabinets")
	out.outdoor = table.find(seg, "outdoor") ~= nil
		or has("landscape.")
		or has("roads.")
		or has("decor.outdoor")
		or has("lighting.outdoor")
	out.indoor = not out.outdoor
	return out
end

CatalogFind.TRAITS = { "functional", "decorative", "lit", "moving", "storage", "indoor", "outdoor" }
CatalogFind.SIZES = { "1x1", "1x2", "2x2", "2x3", "3x3", "big" }

function CatalogFind.sizeOf(item: any): string
	local a, b = math.min(item.w, item.d), math.max(item.w, item.d)
	if b > 3 then
		return "big"
	end
	return `{a}x{b}`
end

function CatalogFind.active(f: Filter): number
	local n = 0
	for _, v in { f.order :: any, f.min, f.max, f.size } do
		if v ~= nil then
			n += 1
		end
	end
	if f.affordable then
		n += 1
	end
	for _, set in { f.traits or {}, f.segments or {} } do
		for _, on in set do
			if on then
				n += 1
			end
		end
	end
	return n
end

-- Aplica os filtros juntos. Negócios somam entre si (qualquer um serve);
-- características e o resto precisam bater todos.
function CatalogFind.filter(
	ids: { string },
	f: Filter,
	info: (
		id: string
	) -> { item: any, at: { string }, seg: { string }, price: number },
	cash: number
): { string }
	local out: { string } = {}
	local price: { [string]: number } = {}
	local place: { [string]: number } = {}
	for n, id in ids do
		local x = info(id)
		local ok = not (f.min and x.price < f.min)
			and not (f.max and x.price > f.max)
			and not (f.affordable and x.price > cash)
			and not (f.size and CatalogFind.sizeOf(x.item) ~= f.size)
		if ok and f.traits and next(f.traits) then
			local own = CatalogFind.traits(x.item, x.at, x.seg)
			for key, on in f.traits do
				ok = ok and (not on or own[key] == true)
			end
		end
		if ok and f.segments and next(f.segments) then
			local any = false
			for _, s in x.seg do
				any = any or f.segments[s] == true
			end
			ok = any
		end
		if ok then
			table.insert(out, id)
			price[id], place[id] = x.price, n
		end
	end
	if f.order then
		local up = f.order == "cheap"
		table.sort(out, function(a, b)
			if price[a] ~= price[b] then
				return (price[a] < price[b]) == up
			end
			return place[a] < place[b]
		end)
	end
	return out
end

return CatalogFind
