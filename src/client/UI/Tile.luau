--!strict
--[[
	Tile: indicador (nome pequeno em cima, número grande, detalhe embaixo).
	Mesma peça em Finanças e em Minha empresa.
]]

local Theme = require(script.Parent.Theme)

local Tile = {}

Tile.HEIGHT = 66

export type Tile = {
	frame: Frame,
	set: (name: string, value: string, detail: string?, color: Color3?) -> (),
}

local function line(parent: Instance, name: string, y: number, h: number, size: number, font: any)
	local l = Theme.label(parent, name, size, font, Theme.colors.textMuted)
	l.Position = UDim2.fromOffset(10, y)
	l.Size = UDim2.new(1, -16, 0, h)
	l.TextWrapped = false
	l.TextTruncate = Enum.TextTruncate.AtEnd
	return l
end

-- Uma fileira de `count` indicadores da mesma largura.
function Tile.row(parent: Instance, count: number, y: number): { Tile }
	local out: { Tile } = {}
	for n = 1, count do
		local f = Instance.new("Frame")
		f.Name = `Tile{n}`
		f.BackgroundColor3 = Theme.colors.panel
		f.Position = UDim2.new((n - 1) / count, if n > 1 then 3 else 0, 0, y)
		f.Size = UDim2.new(1 / count, if n > 1 and n < count then -6 else -3, 0, Tile.HEIGHT)
		Theme.corner(f, 10)
		f.Parent = parent
		local name = line(f, "Name", 6, 16, 12, Theme.fonts.body)
		local value = line(f, "Value", 22, 22, 18, Theme.fonts.title)
		-- Saldo de milhões também cabe: a letra encolhe antes de cortar.
		value.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 18
		limit.MinTextSize = 11
		limit.Parent = value
		local detail = line(f, "Detail", 45, 16, 12, Theme.fonts.body)
		table.insert(out, {
			frame = f,
			set = function(title, text, small, color)
				name.Text = title
				value.Text = text
				value.TextColor3 = color or Theme.colors.text
				detail.Text = small or ""
			end,
		})
	end
	return out
end

return Tile
