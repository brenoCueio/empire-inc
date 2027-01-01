--!strict
--[[
	HelpButton: o "?" dos menus. Abre a ajuda no tema da tela, por cima dela,
	sem fechar nada. O HelpController liga `open`.
]]

local Theme = require(script.Parent.Theme)

local HelpButton = {}

HelpButton.open = nil :: ((topic: string) -> ())?

function HelpButton.new(parent: Instance, topic: string): TextButton
	local b = Theme.button(parent, "Help", Theme.colors.panelLight)
	b.Size = UDim2.fromOffset(Theme.TOUCH_MIN, Theme.TOUCH_MIN)
	b.TextSize = 20
	b.Text = "?"
	b.TextColor3 = Theme.colors.gold
	b.Activated:Connect(function()
		if HelpButton.open then
			HelpButton.open(topic)
		end
	end)
	return b
end

return HelpButton
