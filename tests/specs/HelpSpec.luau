--!strict
local fs = require("@lune/fs")
local Help = require("../../src/shared/Config/Help")
local Strings = require("../../src/shared/Localization/Strings")

return function(t)
	t.describe("Ajuda dos menus", function()
		t.it("todo tema tem título, perguntas e respostas nos dois idiomas", function()
			for _, locale in { "pt-br", "en" } do
				local texts = Strings.TABLES[locale]
				for _, topic in Help.TOPICS do
					t.truthy(texts["help." .. topic.id], `{locale} {topic.id}`)
					for n = 1, topic.count do
						t.truthy(texts[`help.{topic.id}.q{n}`], `{locale} {topic.id} q{n}`)
						t.truthy(texts[`help.{topic.id}.a{n}`], `{locale} {topic.id} a{n}`)
					end
					t.falsy(texts[`help.{topic.id}.q{topic.count + 1}`], `{topic.id} sobrando`)
				end
			end
		end)

		t.it("os menus abrem num tema que existe", function()
			local known = {}
			for _, topic in Help.TOPICS do
				known[topic.id] = true
			end
			local used = 0
			for _, dir in { "src/client/Controllers", "src/client/UI" } do
				for _, name in fs.readDir(dir) do
					local source = fs.readFile(`{dir}/{name}`)
					for id in string.gmatch(source, 'HelpButton%.new%([%w]+, "(%w+)"%)') do
						used += 1
						t.truthy(known[id], `{name}: {id}`)
					end
					for id in string.gmatch(source, '\n\t\thelp = "(%w+)"') do
						used += 1
						t.truthy(known[id], `{name}: {id}`)
					end
				end
			end
			t.truthy(used >= 7, `{used} menus com ajuda`)
		end)
	end)
end
