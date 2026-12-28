--!strict
local CatalogSearch = require("../../src/shared/Logic/CatalogSearch")
local Catalog = require("../../src/shared/Config/Catalog")
local Strings = require("../../src/shared/Localization/Strings")

return function(t: any)
	t.describe("CatalogSearch (busca do Construir)", function()
		local function find(query: string): { string }
			local out = {}
			for _, item in Catalog.all() do
				local hay = `{item.id} {Strings.get("item." .. item.id, "pt-br")} {Strings.get(
					"item." .. item.id,
					"en"
				)}`
				if CatalogSearch.matches(query, hay) then
					table.insert(out, item.id)
				end
			end
			return out
		end
		t.it(
			"acha a fogueira por nome inteiro, parte, maiúsculas, acento e palavras soltas",
			function()
				for _, q in
					{
						"fogueira",
						"fog",
						"Fogueira",
						"FOGUEIRA DE PÁTIO",
						" fogueira  ",
						"fogueira patio",
						"patio fogueira",
						"fire pit",
						"fire_pit",
					}
				do
					t.truthy(table.find(find(q), "fire_pit") ~= nil, `"{q}"`)
				end
			end
		)
		t.it("busca vazia não lista nada; palavra que não existe não acha", function()
			t.eq(#find(""), 0)
			t.eq(#find("   "), 0)
			t.eq(#find("fogueira xyzzy"), 0)
		end)
	end)
end
