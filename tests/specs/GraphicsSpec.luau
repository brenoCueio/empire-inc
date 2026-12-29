--[[
	Menu de gráficos (V50): níveis completos, escolha validada, Automático e
	a regra de que nada disso chega à economia.
]]
local fs = require("@lune/fs")
local Graphics = require("../../src/shared/Config/Graphics")
local Logic = require("../../src/shared/Logic/GraphicsLogic")
local Sounds = require("../../src/shared/Config/Sounds")
local Strings = require("../../src/shared/Localization/Strings")

return function(kit)
	kit.describe("Menu de gráficos", function()
		kit.it("todo nível define um degrau válido para cada opção, com texto", function()
			for _, name in Graphics.LEVELS do
				local count = 0
				for _, option in Graphics.OPTIONS do
					local step = Graphics.PRESETS[name][option.id]
					kit.eq(option.values[step] ~= nil, true)
					kit.eq(#option.values, #option.labels)
					count += 1
				end
				for _ in Graphics.PRESETS[name] do
					count -= 1
				end
				kit.eq(count, 0)
			end
			for _, locale in { "pt-br", "en" } do
				for _, option in Graphics.OPTIONS do
					local key = "gfx.opt." .. option.id
					kit.eq(Strings.get(key, locale) ~= key, true)
					for _, label in option.labels do
						local step = "gfx.step." .. label
						kit.eq(Strings.get(step, locale) ~= step, true)
					end
				end
				for _, id in Graphics.VOLUMES do
					local key = "gfx.vol." .. id
					kit.eq(Strings.get(key, locale) ~= key, true)
				end
			end
		end)

		kit.it("ajuste à mão vale mais que o nível; inválido é recusado", function()
			local c = Logic.new()
			kit.eq(Logic.isValid(c), true)
			kit.eq(Logic.value(c, "products", 4), 1) -- alto = jogo de sempre
			c.p = "economy"
			kit.eq(Logic.value(c, "shadows", 4), 0)
			c.o.shadows = 2
			kit.eq(Logic.value(c, "shadows", 4), 1)
			kit.eq(Logic.isValid({ p = "x", o = {}, v = {} }), false)
			kit.eq(Logic.isValid({ p = "auto", o = { cash = 1 }, v = {} }), false)
			kit.eq(Logic.isValid({ p = "auto", o = { shadows = 0 / 0 }, v = {} }), false)
			kit.eq(Logic.isValid({ p = "auto", o = {}, v = { master = 11 } }), false)
			kit.eq(Logic.isValid({ p = "auto", o = {} }), false)
		end)

		kit.it("volume geral multiplica os canais; todo som tem canal", function()
			local c = Logic.new()
			c.v = { master = 5, sfx = 4 }
			kit.eq(math.abs(Logic.volume(c, "sfx") - 0.2) < 1e-6, true)
			c.v.master = 0
			kit.eq(Logic.volume(c, "ambient"), 0)
			for key in Sounds.LIST do
				kit.eq(table.find(Graphics.VOLUMES, Sounds.channel(key)) ~= nil, true)
			end
		end)

		kit.it("Automático desce com pouca fluidez e não fica subindo e descendo", function()
			local auto = Logic.autoNew(false)
			local start = auto.level
			kit.eq(Logic.autoSample(auto, 30, false), false) -- uma medida só
			kit.eq(Logic.autoSample(auto, 30, false), true)
			kit.eq(auto.level, start - 1)
			for _ = 1, 20 do
				kit.eq(Logic.autoSample(auto, 60, false), false) -- espera
			end
			local rose = false
			for _ = 1, 20 do
				rose = Logic.autoSample(auto, 60, false) or rose
			end
			kit.eq(rose, true)
			local phone = Logic.autoNew(true)
			for _ = 1, 200 do
				Logic.autoSample(phone, 60, true)
			end
			kit.eq(phone.level, Graphics.AUTO.MAX_TOUCH)
			for _ = 1, 200 do
				Logic.autoSample(phone, 5, true)
			end
			kit.eq(phone.level, 1)
		end)

		kit.it("no servidor, só o perfil e o estado conhecem a escolha", function()
			local allowed = { ["StateService.luau"] = true, ["ProfileSchema.luau"] = true }
			for _, dir in { "src/server/Services", "src/server/Core" } do
				for _, file in fs.readDir(dir) do
					if string.match(file, "%.luau$") and not allowed[file] then
						local source = fs.readFile(`{dir}/{file}`)
						kit.eq(string.find(source, "GraphicsLogic", 1, true), nil)
						kit.eq(string.find(source, "settings.gfx", 1, true), nil)
					end
				end
			end
		end)
	end)
end
