--[[
	Auditoria estática de segurança multijogador (fila 29): todo remote do
	cliente para o servidor passa pelo SecurityService (limite de taxa +
	validação), nenhum serviço escuta remotes por fora, e o código de teste
	de dinheiro não aparece em nada que o cliente recebe.
]]
local fs = require("@lune/fs")
local Remotes = require("../../src/shared/Net/Remotes")

local function luauFiles(dir: string, out: { string })
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			luauFiles(path, out)
		elseif string.match(name, "%.luau$") then
			table.insert(out, path)
		end
	end
	return out
end

return function(t)
	t.describe("Segurança multijogador (auditoria do código)", function()
		local server = luauFiles("src/server", {})

		t.it("todo remote cliente -> servidor tem um único ouvinte com validação", function()
			local listened: { [string]: number } = {}
			for _, path in server do
				local source = fs.readFile(path)
				for name in string.gmatch(source, 'SecurityService%.listen%(%s*"([%w_]+)"') do
					listened[name] = (listened[name] or 0) + 1
				end
			end
			for name, direction in Remotes do
				if direction == "toServer" then
					t.eq(listened[name], 1, `remote {name} sem ouvinte único no servidor`)
				end
			end
		end)

		t.it("nenhum serviço escuta remotes sem passar pelo SecurityService", function()
			for _, path in server do
				if not string.find(path, "SecurityService") then
					local source = fs.readFile(path)
					t.falsy(
						string.find(source, "OnServerEvent", 1, true),
						`{path} usa OnServerEvent`
					)
					t.falsy(
						string.find(source, "OnServerInvoke", 1, true),
						`{path} usa OnServerInvoke`
					)
				end
			end
		end)

		t.it("o código de dinheiro de teste não chega ao cliente", function()
			local shipped = luauFiles("src/client", {})
			luauFiles("src/shared", shipped)
			for _, path in shipped do
				local source = fs.readFile(path)
				t.falsy(string.find(source, "DINHEIROTESTE", 1, true), `{path} contém o código`)
				t.falsy(string.find(source, "AdminCodes", 1, true), `{path} referencia AdminCodes`)
			end
		end)
	end)
end
