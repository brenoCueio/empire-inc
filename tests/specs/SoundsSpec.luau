--[[
	Sons, animações e vagas de assets: tudo o que a lista de importação
	(docs/qa/ROTEIRO_ASSETS.md) manda preencher existe e tem plano B.
]]
local Sounds = require("../../src/shared/Config/Sounds")
local Assets = require("../../src/shared/Config/Assets")
local Catalog = require("../../src/shared/Config/Catalog")
local Graphics = require("../../src/shared/Config/Graphics")
local Strings = require("../../src/shared/Localization/Strings")

return function(t)
	t.describe("Sons e vagas de assets", function()
		t.it(
			"cada som tem volume, grupo e, se for efeito curto com id 0, um som embutido",
			function()
				for key, s in Sounds.LIST do
					-- Áudios gravados baixos precisam de ganho (o Roblox aceita até 10); acima de 5 é erro de digitação.
					t.truthy(s.volume > 0 and s.volume <= 5, `{key}: volume`)
					t.truthy(s.group == "Sfx" or s.group == "Ambient", `{key}: grupo`)
					t.truthy(s.id >= 0 and s.id == math.floor(s.id), `{key}: id`)
					if s.id > 0 then
						t.eq(Sounds.source(key), `rbxassetid://{s.id}`)
					else
						t.eq(Sounds.source(key), s.fallback)
					end
					if s.fallback then
						t.truthy(
							string.match(s.fallback, "^rbxasset://sounds/"),
							`{key}: fallback embutido`
						)
					end
				end
			end
		)

		t.it("os sons de interface e da venda nunca ficam mudos", function()
			for _, key in
				{
					"sale",
					"scan",
					"money",
					"click",
					"open",
					"error",
					"notify",
					"levelUp",
					"place",
					"sell",
				}
			do
				t.truthy(Sounds.source(key), `{key} sem som`)
			end
		end)

		t.it("avisos apontam para sons que existem e para textos que existem", function()
			for notifyKey, soundKey in Sounds.NOTIFY do
				t.truthy(Sounds.LIST[soundKey], `{notifyKey} → {soundKey}`)
				t.truthy(Strings.TABLES["pt-br"][notifyKey], `texto {notifyKey}`)
			end
		end)

		t.it("animações: inteiros, e andar/parado definidos", function()
			for key, id in Sounds.ANIMATIONS do
				t.truthy(id >= 0 and id == math.floor(id), `{key}`)
			end
			t.truthy(Sounds.ANIMATIONS.idle > 0 and Sounds.ANIMATIONS.walk > 0, "idle/walk")
		end)

		t.it("todo item do catálogo com asset usa uma vaga conhecida", function()
			local slots = {}
			for _, s in Assets.SLOTS do
				slots[s] = true
			end
			for _, item in Catalog.all() do
				if item.asset then
					t.truthy(slots[item.asset], `{item.id}: vaga {item.asset}`)
				end
			end
		end)

		-- Os botões ligar/desligar viraram volume por canal nos Ajustes.
		t.it("textos dos volumes nas duas línguas", function()
			for _, id in Graphics.VOLUMES do
				local k = `gfx.vol.{id}`
				t.truthy(Strings.TABLES["pt-br"][k] and Strings.TABLES.en[k], k)
			end
		end)
	end)
end
