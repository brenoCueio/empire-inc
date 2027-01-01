--!strict
--[[
	CatalogIndex: monta a navegação do Construir a partir do Catalog e das
	etiquetas (Config/CatalogTags). Quatro níveis: categoria, subcategoria,
	divisão e peças. Só devolve o que tem peça dentro. Módulo PURO.

	Caminhos: "structure", "structure.floors", "structure.floors.wood".
	Em Funcionalidades existem também "functional.seg_bank" (por negócio) e,
	em Decoração, "decor.amb_bank" (por ambiente) e "decor.sty_luxury" (por
	estilo). Dentro deles a divisão é a subcategoria de origem da peça.
]]

local CatalogIndex = {}

export type Tags = {
	at: { string },
	seg: { string },
	style: { string },
	words: string,
	family: string?,
}
export type Node = {
	path: string,
	label: string, -- chave em Strings
	group: string, -- "type" | "segment" | "style"
	count: number, -- cartões (variações juntas contam uma vez)
}
export type Index = {
	order: { string }, -- ids na ordem do catálogo
	tags: { [string]: Tags },
	families: { [string]: { string } }, -- id -> ids do mesmo cartão
	config: any,
}

local function split(text: string): { string }
	local out = {}
	for id in string.gmatch(text, "%S+") do
		table.insert(out, id)
	end
	return out
end

local function parts(path: string): (string, string?, string?)
	local p = string.split(path, ".")
	return p[1], p[2], p[3]
end

function CatalogIndex.new(items: { any }, config: any): Index
	local tags: { [string]: Tags } = {}
	local order = {}
	local families: { [string]: { string } } = {}
	local named: { [string]: { string } } = {}
	for _, item in items do
		local own = item.tags or {}
		tags[item.id] = {
			at = table.clone(own.at or {}),
			seg = table.clone(own.seg or {}),
			style = table.clone(own.style or {}),
			words = own.words or "",
			family = own.family,
		}
		table.insert(order, item.id)
		if own.family then
			named[own.family] = named[own.family] or {}
			table.insert(named[own.family], item.id)
		end
	end
	local function add(field: string, id: string, value: string)
		local t: any = tags[id]
		if t and not table.find(t[field], value) then
			table.insert(t[field], value)
		end
	end
	for _, place in config.PLACES do
		for _, id in split(place[2]) do
			add("at", id, place[1])
		end
	end
	for key, list in config.SEGMENTS do
		for _, id in split(list) do
			add("seg", id, key)
		end
	end
	for key, list in config.STYLES do
		for _, id in split(list) do
			add("style", id, key)
		end
	end
	for _, list in config.FAMILIES do
		local ids = split(list)
		-- Peça nova com `family` igual ao primeiro id entra neste cartão.
		for _, id in named[ids[1]] or {} do
			if not table.find(ids, id) then
				table.insert(ids, id)
			end
		end
		named[ids[1]] = ids
	end
	for _, ids in named do
		for _, id in ids do
			families[id] = ids
		end
	end
	return { order = order, tags = tags, families = families, config = config }
end

-- A peça está neste caminho?
function CatalogIndex.inPath(index: Index, id: string, path: string): boolean
	local t = index.tags[id]
	if not t then
		return false
	end
	local main, sub, div = parts(path)
	local kind, key = nil, nil
	if sub then
		kind, key = string.match(sub, "^(%l%l%l)_(.+)$")
	end
	if kind == "seg" or kind == "amb" or kind == "sty" then
		local list = if kind == "sty" then t.style else t.seg
		if not table.find(list, key :: string) then
			return false
		end
		-- Por negócio entra tudo o que a operação usa; por ambiente e por
		-- estilo, só o que também está em Decoração (ou serve de enfeite).
		if div == nil then
			return true
		end
		return CatalogIndex.origin(index, id, main) == div
	end
	for _, at in t.at do
		if at == path or string.sub(at, 1, #path + 1) == path .. "." then
			return true
		end
	end
	return false
end

-- Subcategoria de origem, preferindo a da categoria aberta:
-- "functional_cooling", "furniture_seats"...
function CatalogIndex.origin(index: Index, id: string, prefer: string): string
	local t = index.tags[id]
	local best = t.at[1]
	for _, at in t.at do
		if (parts(at)) == prefer then
			best = at
			break
		end
	end
	local main, sub = parts(best)
	return `{main}_{sub}`
end

-- Ids do caminho, na ordem do catálogo.
function CatalogIndex.items(index: Index, path: string): { string }
	local out = {}
	for _, id in index.order do
		if CatalogIndex.inPath(index, id, path) then
			table.insert(out, id)
		end
	end
	return out
end

-- Junta as variações: cada cartão é a lista de ids que as setinhas percorrem.
-- Só entram as variações presentes em `ids` (filtro ativo).
function CatalogIndex.cards(index: Index, ids: { string }): { { string } }
	local present: { [string]: boolean } = {}
	for _, id in ids do
		present[id] = true
	end
	local done: { [string]: boolean } = {}
	local out = {}
	for _, id in ids do
		if done[id] then
			continue
		end
		local card = {}
		for _, member in index.families[id] or { id } do
			if present[member] and not done[member] then
				done[member] = true
				table.insert(card, member)
			end
		end
		table.insert(out, card)
	end
	return out
end

function CatalogIndex.count(index: Index, path: string): number
	return #CatalogIndex.cards(index, CatalogIndex.items(index, path))
end

local function push(index: Index, out: { Node }, path: string, label: string, group: string)
	local n = CatalogIndex.count(index, path)
	if n > 0 then
		table.insert(out, { path = path, label = label, group = group, count = n })
	end
end

function CatalogIndex.mains(index: Index): { Node }
	local out = {}
	for _, key in index.config.MAIN do
		push(index, out, key, `cat.{key}`, "type")
	end
	return out
end

-- Próximo nível de um caminho. Lista vazia = mostrar direto as peças.
function CatalogIndex.children(index: Index, path: string): { Node }
	local main, sub, div = parts(path)
	local out: { Node } = {}
	if div then
		return out
	end
	local config = index.config
	if not sub then
		local seen = {}
		for _, id in index.order do
			for _, at in index.tags[id].at do
				local m, s = parts(at)
				if m == main and s then
					seen[s] = true
				end
			end
		end
		for _, s in CatalogIndex.subOrder(index, main) do
			if seen[s] then
				push(index, out, `{main}.{s}`, `cat.{main}.{s}`, "type")
			end
		end
		for _, seg in config.SEGMENT_ORDER do
			if main == "functional" and seg[2] then
				push(index, out, `{main}.seg_{seg[1]}`, `cat.seg.{seg[1]}`, "segment")
			elseif main == "decor" then
				push(index, out, `{main}.amb_{seg[1]}`, `cat.seg.{seg[1]}`, "segment")
			end
		end
		if main == "decor" then
			for _, style in config.STYLE_ORDER do
				push(index, out, `{main}.sty_{style}`, `cat.style.{style}`, "style")
			end
		end
		return out
	end
	local seen: { [string]: boolean } = {}
	if string.match(sub, "^%l%l%l_") then
		for _, id in CatalogIndex.items(index, path) do
			local origin = CatalogIndex.origin(index, id, main)
			if not seen[origin] then
				seen[origin] = true
				push(
					index,
					out,
					`{path}.{origin}`,
					"cat." .. (string.gsub(origin, "_", ".", 1)),
					"type"
				)
			end
		end
	else
		for _, id in index.order do
			for _, at in index.tags[id].at do
				local m, s, d = parts(at)
				if m == main and s == sub and d and not seen[d] then
					seen[d] = true
				end
			end
		end
		for _, d in CatalogIndex.divOrder(index, path) do
			if seen[d] then
				push(index, out, `{path}.{d}`, `cat.{path}.{d}`, "type")
			end
		end
	end
	-- Uma divisão só não é escolha: mostra as peças direto.
	return if #out > 1 then out else {}
end

local function ordered(index: Index, prefix: string, level: number): { string }
	local out = {}
	local function add(path: string)
		if string.sub(path, 1, #prefix + 1) == prefix .. "." then
			local key = string.split(path, ".")[level]
			if key and not table.find(out, key) then
				table.insert(out, key)
			end
		end
	end
	for _, place in index.config.PLACES do
		add(place[1])
	end
	for _, id in index.order do
		for _, at in index.tags[id].at do
			add(at)
		end
	end
	return out
end

function CatalogIndex.subOrder(index: Index, main: string): { string }
	return ordered(index, main, 2)
end

function CatalogIndex.divOrder(index: Index, path: string): { string }
	return ordered(index, path, 3)
end

-- Nome do lugar de uma peça. Divisão única não aparece no menu e não tem nome
-- próprio ("all", por exemplo): vale o da subcategoria.
function CatalogIndex.placeName(at: string, get: (key: string) -> string): string
	local path: string? = at
	while path do
		local key = "cat." .. path
		local name = get(key)
		if name ~= key then
			return name
		end
		path = string.match(path, "^(.+)%.[^%.]+$")
	end
	return ""
end

-- Caminho de onde se volta: "a.b.c" -> "a.b" -> "a" -> nil.
function CatalogIndex.parent(path: string): string?
	return string.match(path, "^(.+)%.[^%.]+$")
end

-- Textos de cada peça para a busca (CatalogFind.new).
function CatalogIndex.docs(
	index: Index,
	get: (key: string, locale: string) -> string
): { { id: string, names: string, extra: string, labels: { string } } }
	local out = {}
	for _, id in index.order do
		local tag = index.tags[id]
		local keys: { [string]: boolean } = {}
		for _, at in tag.at do
			local main, sub, div = parts(at)
			keys[`cat.{main}.{sub}`] = true
			if div ~= "all" then
				keys["cat." .. at] = true
			end
		end
		for _, seg in tag.seg do
			keys["cat.seg." .. seg] = true
		end
		local labels = {}
		for key in keys do
			table.insert(labels, get(key, "pt-br"))
			table.insert(labels, get(key, "en"))
		end
		local name = "item." .. id
		table.insert(out, {
			id = id,
			names = `{id} {get(name, "pt-br")} {get(name, "en")}`,
			extra = tag.words,
			labels = labels,
		})
	end
	return out
end

-- Todas as chaves de texto que a navegação usa (o teste confere em Strings).
function CatalogIndex.labels(index: Index): { string }
	local out = {}
	local function walk(nodes: { Node })
		for _, node in nodes do
			if not table.find(out, node.label) then
				table.insert(out, node.label)
			end
			walk(CatalogIndex.children(index, node.path))
		end
	end
	walk(CatalogIndex.mains(index))
	return out
end

return CatalogIndex
