--[[
	Auditoria de vazamentos (fila 31): toda tabela de módulo indexada por
	jogador no servidor ou no cliente precisa ser limpa em algum lugar
	(`tabela[x] = nil`), senão cresce a cada entrada e saída do servidor.
]]
local fs = require("@lune/fs")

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
	t.describe("Vazamentos de memória (auditoria do código)", function()
		t.it("tabelas por jogador são limpas quando ele sai", function()
			local files = luauFiles("src/server", {})
			luauFiles("src/client", files)
			local found = 0
			for _, path in files do
				local source = fs.readFile(path)
				for name in string.gmatch(source, "\nlocal ([%w_]+)%s*:%s*{%s*%[Player%]") do
					found += 1
					local cleared = string.find(source, `{name}%[[%w_]+%]%s*=%s*nil`) ~= nil
					t.truthy(cleared, `{path}: tabela {name} por jogador nunca é limpa`)
				end
			end
			t.truthy(found >= 8, `achou só {found} tabelas por jogador`)
		end)
	end)
end
