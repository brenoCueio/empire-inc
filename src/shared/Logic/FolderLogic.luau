--!strict
--[[
	FolderLogic: pastas de favoritos do Construir, sem Roblox.

	Salvas em profile.settings.folders = { { n = nome, i = { [itemId] = true } } }.
	Chave opcional: perfil antigo não tem e vale lista vazia. O nome é único
	(sem diferenciar maiúsculas) e serve de endereço nos pedidos do cliente.
	O filtro de texto do Roblox fica no servidor (FolderService).
]]

local FolderLogic = {}

FolderLogic.MAX = 12
FolderLogic.NAME_MAX = 24
FolderLogic.ITEMS_MAX = 60

export type Folder = { n: string, i: { [string]: boolean } }

-- Nome limpo, ou nil e o motivo.
function FolderLogic.clean(raw: any): (string?, string?)
	if type(raw) ~= "string" or #raw > 120 or string.find(raw, "[%c]") then
		return nil, "invalid"
	end
	local name = string.gsub(string.gsub(raw, "^%s+", ""), "%s+$", "")
	name = string.gsub(name, "%s%s+", " ")
	local len = utf8.len(name)
	if len == nil then
		return nil, "invalid"
	end
	if len < 1 or len > FolderLogic.NAME_MAX then
		return nil, "length"
	end
	return name, nil
end

function FolderLogic.find(folders: { Folder }, name: string): number?
	for n, f in folders do
		if f.n == name then
			return n
		end
	end
	return nil
end

-- Já existe outra pasta com esse nome? `except` = a que está mudando de nome.
function FolderLogic.taken(folders: { Folder }, name: string, except: string?): boolean
	for _, f in folders do
		if f.n ~= except and string.lower(f.n) == string.lower(name) then
			return true
		end
	end
	return false
end

-- Cria ou renomeia (`old`). Devolve nil se deu certo, ou o motivo.
function FolderLogic.save(folders: { Folder }, old: string?, name: string): string?
	if FolderLogic.taken(folders, name, old) then
		return "taken"
	end
	if old then
		local at = FolderLogic.find(folders, old)
		if not at then
			return "missing"
		end
		folders[at].n = name
		return nil
	end
	if #folders >= FolderLogic.MAX then
		return "full"
	end
	table.insert(folders, { n = name, i = {} })
	return nil
end

function FolderLogic.remove(folders: { Folder }, name: string): boolean
	local at = FolderLogic.find(folders, name)
	if at then
		table.remove(folders, at)
	end
	return at ~= nil
end

-- Põe ou tira a peça da pasta. Devolve nil se deu certo, ou o motivo.
function FolderLogic.toggle(folders: { Folder }, name: string, itemId: string): string?
	local at = FolderLogic.find(folders, name)
	if not at then
		return "missing"
	end
	local items = folders[at].i
	if items[itemId] then
		items[itemId] = nil
		return nil
	end
	local n = 0
	for _ in items do
		n += 1
	end
	if n >= FolderLogic.ITEMS_MAX then
		return "itemsFull"
	end
	items[itemId] = true
	return nil
end

function FolderLogic.isValid(folders: any): boolean
	if type(folders) ~= "table" then
		return false
	end
	local count, seen = 0, {}
	for key, f in folders do
		count += 1
		if type(key) ~= "number" or type(f) ~= "table" or type(f.i) ~= "table" then
			return false
		end
		local name = FolderLogic.clean(f.n)
		if name == nil or name ~= f.n or seen[string.lower(name)] then
			return false
		end
		seen[string.lower(name)] = true
		local n = 0
		for id, on in f.i do
			n += 1
			if type(id) ~= "string" or #id > 40 or on ~= true then
				return false
			end
		end
		if n > FolderLogic.ITEMS_MAX then
			return false
		end
	end
	return count == #folders and count <= FolderLogic.MAX
end

return FolderLogic
