--!strict
--[[
	Help: temas da ajuda e quantas perguntas cada um tem. Os textos ficam em
	Strings: "help.<tema>", "help.<tema>.q<n>" e "help.<tema>.a<n>". Cada menu
	abre no seu tema pelo botão "?" (UI/HelpButton).
]]

return table.freeze({
	TOPICS = table.freeze({
		table.freeze({ id = "supplier", icon = "🚚", count = 6 }),
		table.freeze({ id = "staff", icon = "👥", count = 5 }),
		table.freeze({ id = "company", icon = "🏪", count = 5 }),
		table.freeze({ id = "build", icon = "🔨", count = 6 }),
		table.freeze({ id = "parking", icon = "🚗", count = 4 }),
		table.freeze({ id = "land", icon = "📐", count = 3 }),
		table.freeze({ id = "finance", icon = "📊", count = 4 }),
		table.freeze({ id = "map", icon = "🧭", count = 3 }),
		table.freeze({ id = "bonus", icon = "🎁", count = 4 }),
		table.freeze({ id = "screen", icon = "🔧", count = 4 }),
		table.freeze({ id = "bakery", icon = "🍞", count = 5 }),
	}),
})
