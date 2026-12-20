--[[
	Biblioteca de assets: todo .rbxm em assets/ precisa estar registrado em
	Config/Assets com origem e licença, e não pode ter nenhum script.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Assets = require("../../src/shared/Config/Assets")

local function listFiles(dir: string, out: { string })
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			listFiles(path, out)
		elseif string.match(name, "%.rbxm$") or string.match(name, "%.rbxmx$") then
			table.insert(out, path)
		end
	end
end

return function(t)
	t.describe("Biblioteca de assets", function()
		local files = {}
		if fs.isDir("assets") then
			listFiles("assets", files)
		end

		t.it("cada categoria tem uma pasta em assets/", function()
			for _, category in Assets.CATEGORIES do
				t.truthy(fs.isDir(`assets/{category}`), `falta assets/{category}`)
			end
		end)

		t.it("registro completo: origem aceita, licença, revisão e chave única", function()
			local keys = {}
			local slots = {}
			for _, s in Assets.SLOTS do
				slots[s] = true
			end
			for _, e in Assets.ENTRIES do
				t.falsy(keys[e.key], `chave repetida {e.key}`)
				keys[e.key] = true
				t.truthy(Assets.SOURCES[e.source], `{e.key}: origem {e.source}`)
				t.truthy(type(e.license) == "string" and #e.license > 3, `{e.key}: sem licença`)
				t.truthy(
					type(e.reviewedBy) == "string" and #e.reviewedBy > 0,
					`{e.key}: sem revisor`
				)
				t.truthy(
					string.match(e.reviewedAt or "", "^%d%d%d%d%-%d%d%-%d%d$"),
					`{e.key}: data`
				)
				t.truthy(table.find(Assets.CATEGORIES, e.category), `{e.key}: categoria`)
				if e.source ~= "own" then
					t.truthy(type(e.assetId) == "number" and e.assetId > 0, `{e.key}: assetId`)
				end
				t.truthy(
					fs.isFile(`assets/{e.category}/{e.name}.rbxm`),
					`{e.key}: arquivo não está no repositório`
				)
			end
		end)

		t.it("todo arquivo .rbxm está registrado", function()
			for _, path in files do
				local category, name = string.match(path, "^assets/([^/]+)/([^/]+)%.rbxmx?$")
				local found = false
				for _, e in Assets.ENTRIES do
					if e.category == category and e.name == name then
						found = true
					end
				end
				t.truthy(found, `{path} sem registro em Config/Assets.luau`)
			end
		end)

		t.it("nenhum asset tem script (Script, LocalScript ou ModuleScript)", function()
			for _, path in files do
				local ok, instances = pcall(roblox.deserializeModel, fs.readFile(path))
				t.truthy(ok, `{path} não abre: {instances}`)
				if ok then
					for _, root in instances do
						local all = root:GetDescendants()
						table.insert(all, root)
						for _, d in all do
							t.falsy(
								d:IsA("LuaSourceContainer"),
								`{path}: script {d:GetFullName()} ({d.ClassName}); remova antes de salvar`
							)
						end
					end
				end
			end
			print(`       ({#files} arquivos de asset auditados)`)
		end)
	end)
end
