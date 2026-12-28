--[[
	Ícones de texto: o Roblox mostra quadradinho para emojis novos (13+) e
	para o seletor de variação. Só aceitamos os mais antigos da faixa U+1FA70.
]]
local fs = require("@lune/fs")

local ALLOWED = { [0x1FA79] = true, [0x1FA7A] = true, [0x1FA91] = true } -- 🩹 🩺 🪑 (Emoji 12)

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
	t.describe("Ícones que o Roblox consegue mostrar", function()
		t.it("nenhum emoji novo demais nem seletor de variação no código do jogo", function()
			for _, path in luauFiles("src", {}) do
				local source = fs.readFile(path)
				for _, code in utf8.codes(source) do
					if
						code == 0xFE0F
						or (code >= 0x1FA70 and code <= 0x1FAFF and not ALLOWED[code])
					then
						t.truthy(false, `{path}: U+{string.format("%X", code)}`)
					end
				end
			end
		end)
	end)
end
