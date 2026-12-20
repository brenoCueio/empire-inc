local Environment = require("../../src/shared/Config/Environment")
local Format = require("../../src/shared/Logic/Format")
local RateLimiter = require("../../src/shared/Logic/RateLimiter")
local Strings = require("../../src/shared/Localization/Strings")
local Validate = require("../../src/shared/Logic/Validate")

return function(t)
	t.describe("Validate", function()
		t.it("aceita só inteiros finitos dentro do intervalo", function()
			t.truthy(Validate.integer(5, 1, 10))
			for _, bad in { 0, 11, 1.5, 0 / 0, math.huge, "5", nil, {} } do
				t.falsy(Validate.integer(bad, 1, 10), `valor={tostring(bad)}`)
			end
		end)
		t.it("limita tamanho e formato de texto", function()
			t.truthy(Validate.identifier("shelf_basic-2"))
			t.falsy(Validate.identifier(""))
			t.falsy(Validate.identifier("a b"))
			t.falsy(Validate.identifier(string.rep("a", 65)))
			t.falsy(Validate.string(123, 10))
		end)
		t.it("oneOf só aceita valores da lista", function()
			t.truthy(Validate.oneOf("addCash", { addCash = true }))
			t.falsy(Validate.oneOf("__index", { addCash = true }))
		end)
	end)

	t.describe("RateLimiter", function()
		t.it("permite a rajada e depois bloqueia até recarregar", function()
			local limiter = RateLimiter.new(3, 1)
			t.truthy(limiter:allow("p", 0))
			t.truthy(limiter:allow("p", 0))
			t.truthy(limiter:allow("p", 0))
			t.falsy(limiter:allow("p", 0))
			t.truthy(limiter:allow("p", 1.01))
		end)
		t.it("cada jogador tem o próprio limite", function()
			local limiter = RateLimiter.new(1, 0.1)
			t.truthy(limiter:allow("a", 0))
			t.truthy(limiter:allow("b", 0))
			t.falsy(limiter:allow("a", 0))
		end)
	end)

	t.describe("Environment", function()
		t.it("Studio nunca é produção", function()
			t.eq(Environment.resolve(Environment.PLACE_IDS.prod, true), "dev")
		end)
		t.it("PlaceId desconhecido cai em dev", function()
			t.eq(Environment.resolve(987654321, false), "dev")
		end)
		t.it("nomes de DataStore levam o ambiente", function()
			t.eq(Environment.storeName("dev", "Profiles_v1"), "dev_Profiles_v1")
		end)
		t.it("ferramentas de teste desligadas em produção", function()
			t.falsy(Environment.devToolsAllowed("prod"))
			t.truthy(Environment.devToolsAllowed("dev"))
		end)
	end)

	t.describe("Strings (português e inglês)", function()
		t.it("toda chave existe nos dois idiomas", function()
			local pt, en = Strings.TABLES["pt-br"], Strings.TABLES["en"]
			for key in pt do
				t.truthy(en[key], `falta em en: {key}`)
			end
			for key in en do
				t.truthy(pt[key], `falta em pt-br: {key}`)
			end
		end)
		t.it("os mesmos parâmetros aparecem nos dois idiomas", function()
			local pt, en = Strings.TABLES["pt-br"], Strings.TABLES["en"]
			for key, text in pt do
				for param in string.gmatch(text, "{(%w+)}") do
					t.truthy(string.find(en[key], "{" .. param .. "}", 1, true), `{key}: {param}`)
				end
			end
		end)
		t.it("normaliza idiomas do Roblox", function()
			t.eq(Strings.normalizeLocale("pt-br"), "pt-br")
			t.eq(Strings.normalizeLocale("pt-pt"), "pt-br")
			t.eq(Strings.normalizeLocale("en-us"), "en")
			t.eq(Strings.normalizeLocale("ja-jp"), "en")
			t.eq(Strings.normalizeLocale(nil), "en")
		end)
		t.it("substitui parâmetros", function()
			t.eq(
				Strings.get("notify.cashAdded", "pt-br", { amount = "$1.000,00" }),
				"Você recebeu $1.000,00"
			)
			t.eq(Strings.get("chave.inexistente", "en"), "chave.inexistente")
		end)
	end)

	t.describe("Format", function()
		t.it("formata milhares por idioma", function()
			t.eq(Format.integer(1234567, "pt-br"), "1.234.567")
			t.eq(Format.integer(1234567, "en"), "1,234,567")
			t.eq(Format.integer(999, "en"), "999")
			t.eq(Format.integer(0, "en"), "0")
			t.eq(Format.integer(-1500, "pt-br"), "-1.500")
			t.eq(Format.money(500, "pt-br"), "$500,00")
			t.eq(Format.money(1986324, "pt-br"), "$1.986.324,00")
			t.eq(Format.money(1986324, "en"), "$1,986,324.00")
			t.eq(Format.money(-1500, "pt-br"), "-$1.500,00")
		end)
	end)
end
