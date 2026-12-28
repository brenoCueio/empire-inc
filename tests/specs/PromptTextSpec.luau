--[[
	Avisos de interação no idioma de quem olha (QA bloco 6: em inglês vários
	avisos continuavam em português). Texto fixo em ActionText/ObjectText fica
	proibido fora de Logic/PromptText; toda chave usada existe nas duas línguas.
]]
local fs = require("@lune/fs")
local Strings = require("../../src/shared/Localization/Strings")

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
	t.describe("Avisos de interação traduzidos", function()
		t.it("ninguém escreve ActionText/ObjectText direto (só PromptText)", function()
			for _, path in luauFiles("src", {}) do
				if not string.match(path, "PromptText%.luau$") then
					local n = 0
					for line in string.gmatch(fs.readFile(path), "[^\n]+") do
						n += 1
						if
							string.match(line, "%.ActionText%s*=")
							or string.match(line, "%.ObjectText%s*=")
						then
							t.truthy(
								false,
								`{path}:{n} escreve texto de aviso direto: use PromptText.set`
							)
						end
					end
				end
			end
		end)

		t.it("todo ProximityPrompt criado recebe chaves", function()
			for _, path in luauFiles("src", {}) do
				local source = fs.readFile(path)
				local created =
					select(2, string.gsub(source, 'Instance%.new%("ProximityPrompt"%)', ""))
				local keyed = select(2, string.gsub(source, "PromptText%.set%(", ""))
				t.truthy(
					keyed >= created,
					`{path}: {created} avisos criados, {keyed} com PromptText.set`
				)
			end
		end)

		t.it("as chaves literais usadas existem em pt-br e en", function()
			for _, path in luauFiles("src", {}) do
				for a, b in
					string.gmatch(
						fs.readFile(path),
						'PromptText%.set%([%w_]+, "([%w%._]+)", "([%w%._]+)"'
					)
				do
					for _, key in { a, b } do
						t.truthy(
							Strings.TABLES["pt-br"][key] and Strings.TABLES.en[key],
							`{path}: {key}`
						)
					end
				end
			end
		end)
	end)
end
