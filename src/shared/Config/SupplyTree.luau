--!strict
--[[
	SupplyTree: categorias do fornecedor em três níveis (V50).

	  setor -> categoria -> subcategoria   (ex.: market.grocery.rice)

	Cada produto cai em UM lugar. Primeiro pela categoria do produto
	(Products.CATEGORIES); dentro dela, pelo começo do nome em português da
	família ("Molho de tomate" -> molhos). As regras são lidas em ordem e a
	primeira que bater vale; "*palavra" bate em qualquer parte do nome e
	"=id" bate no id da família. O que sobra fica em "other" da categoria de
	saída, então um lote novo nunca some da lista (SupplyTreeSpec acusa).
	Categoria sem produto não aparece. Os nomes ficam em Strings ("supplycat.*").
	Módulo PURO.
]]

local SupplyTree = {}

export type Node = { id: string, subs: { string } }
export type Sector = { id: string, groups: { Node } }

SupplyTree.SECTORS = table.freeze({
	{
		id = "market",
		groups = {
			{
				id = "grocery",
				subs = {
					"rice",
					"beans",
					"pasta",
					"flour",
					"sugar",
					"coffee",
					"tea",
					"spices",
					"oils",
					"sauces",
					"preserves",
					"cereals",
					"canned",
					"spreads",
					"nuts",
					"milk",
					"meals",
					"baby",
					"other",
				},
			},
			{
				id = "drinks",
				subs = {
					"water",
					"soda",
					"juice",
					"energy",
					"sports",
					"tea",
					"dairy",
					"coffee",
					"other",
				},
			},
			{
				id = "chilled",
				subs = { "milk", "cheese", "yogurt", "butter", "deli", "dessert", "other" },
			},
			{
				id = "frozen",
				subs = {
					"icecream",
					"acai",
					"pizza",
					"burger",
					"potato",
					"meals",
					"vegetables",
					"fruit",
					"meat",
					"bakery",
					"other",
				},
			},
			{ id = "produce", subs = { "fruit", "vegetables", "greens", "natural" } },
			{
				id = "bakery",
				subs = { "bread", "cakes", "cookies", "sweets", "savory", "ingredients" },
			},
			{
				id = "personal",
				subs = {
					"soap",
					"shampoo",
					"conditioner",
					"hair",
					"cream",
					"deodorant",
					"oral",
					"shave",
					"makeup",
					"baby",
					"intimate",
					"other",
				},
			},
			{
				id = "cleaning",
				subs = {
					"detergent",
					"laundry",
					"products",
					"sponges",
					"brooms",
					"paper",
					"trash",
					"pests",
				},
			},
			{
				id = "others",
				subs = {
					"home",
					"party",
					"electric",
					"stationery",
					"toys",
					"pets",
					"tools",
					"garden",
					"car",
				},
			},
			{ id = "pharmacy", subs = { "care", "remedies", "vitamins", "devices" } },
		},
	},
	{
		id = "food",
		groups = {
			{ id = "snackbar", subs = { "snack" } },
			{ id = "cafe", subs = { "counter" } },
			{ id = "restaurant", subs = { "dishes" } },
			{ id = "bakery", subs = { "ingredients", "ready" } },
		},
	},
	{
		id = "sweet",
		groups = {
			{ id = "acai", subs = { "base", "cups", "toppings" } },
			{ id = "icecream", subs = { "base", "cups", "toppings" } },
		},
	},
	{ id = "electronics", groups = { { id = "devices", subs = { "devices", "accessories" } } } },
	{ id = "fashion", groups = { { id = "clothes", subs = { "clothes", "shoes" } } } },
	{ id = "jewelry", groups = { { id = "jewels", subs = { "jewels", "gift" } } } },
	{ id = "auto", groups = { { id = "parts", subs = { "parts", "fluids" } } } },
}) :: { Sector }

-- Regras por categoria do produto: { destino, "começo|começo|*palavra|=id" }.
type Rule = { string }
local GROCERY: { Rule } = {
	{
		"market.grocery.meals",
		"=ready_feijoada|=ready_soup|=instant_soup|=stroganoff_can|=canned_chili|=rice_cup_ready|=seasoned_rice|=chickpea_curry|=tropeiro_kit|=instant_porridge|=ramen_kit",
	},
	{ "market.grocery.baby", "papinha|cereal infantil|=baby_cereal" },
	{
		"market.bakery.bread",
		"pao|torrada|bagel|croissant|=english_muffin|=tortillas",
	},
	{
		"market.grocery.preserves",
		"*em conserva|*em calda|azeitona|palmito|alcaparra|tomate seco|pimentao assado|caponata|tapenade|milho em|ervilha em|=black_garlic|=sweet_corn_cream|=chickpea_can|=canned_lentils|=canned_mushrooms",
	},
	{
		"market.grocery.canned",
		"*em lata|*enlatada|atum|sardinha|cavalinha|salmao|ostras|anchova|salada de atum|pate|mousse de figado|camarao seco|carne de sol|charque",
	},
	{
		"market.bakery.ingredients",
		"fermento|mistura|cobertura|confeitos|gotas de|essencia|corante|cacau|nibs|calda|chocolate para|massa de pizza|massa de pastel|massa de acaraje|gelatina|pudim em po|mousse em po|coco ralado|agar|fava de baunilha|leite condensado|creme de leite|creme de coco|leite de coco|farinha para pizza|=panko|=psyllium",
	},
	{ "market.bakery.cakes", "bolo|rocambole|muffins|cupcakes|panetone" },
	{
		"market.grocery.coffee",
		"cafe|capsulas de cafe|cappuccino|filtro de papel|chocolate em po|chocolate quente|bebida de cevada",
	},
	{ "market.grocery.tea", "cha|erva para|matcha|chai" },
	{
		"market.bakery.cookies",
		"biscoito|bolacha|wafer|cookie|rosquinha|pretzel",
	},
	{
		"market.grocery.spreads",
		"mel|geleia|goiabada|doce de leite|creme de avela|pasta de amendoim|pasta de amendoa|pasta de castanha|xarope|nectar|melado|marmelada|bananada|doce de|=dulce",
	},
	{
		"market.grocery.cereals",
		"cereal|aveia|granola|musli|flocos de milho|barra de cereal|caixa de barras|barra de proteina|farelo|quinoa|chia|linhaca|amaranto|painco|cevadinha|trigo-sarraceno|mingau|=corn_flakes",
	},
	{
		"market.bakery.sweets",
		"chocolate|barra de|bombons|bala|pirulito|chiclete|marshmallow|pacoca|pe de moleque|cocada|trufas|torrone|marzipa|alcacuz|brigadeiro|churros|ovinho|pastilha|gomas|frutas cristalizadas|rapadura|amendoim confeitado|amendoa com chocolate|uva-passa com iogurte",
	},
	{
		"market.bakery.savory",
		"batata|pipoca|chips|tortilhas|salgadinho|torresmo|amendoim|snack",
	},
	{
		"market.grocery.nuts",
		"mix de castanhas|mix de frutas|castanha|amendoas|nozes|pistache|macadamia|semente|uva-passa|damasco|figo|tamara|ameixa|goji|cranberry|manga desidratada|banana-passa",
	},
	{ "market.grocery.rice", "arroz|mix de arroz" },
	{
		"market.grocery.beans",
		"feijao|lentilha|grao-de-bico|ervilha|fava seca",
	},
	{
		"market.grocery.pasta",
		"macarrao|espaguete|penne|fusilli|farfalle|nhoque|massa|lamen|udon|rigatoni|talharim|canelone|conchinha|ravioli",
	},
	{
		"market.grocery.flour",
		"farinha|fuba|amido|polvilho|goma|polenta|tapioca|semolina|cuscuz|flocao|farofa|trigo para|sagu|canjica|milho de pipoca",
	},
	{ "market.grocery.sugar", "acucar|adocante|eritritol" },
	{ "market.grocery.oils", "oleo|azeite|vinagre" },
	{
		"market.grocery.sauces",
		"molho|ketchup|maionese|mostarda|extrato|shoyu|pesto|tahine|homus|guacamole|misso|pasta de curry|pasta de alho|suco de limao|tucupi",
	},
	{
		"market.grocery.spices",
		"sal|flor de sal|pimenta|oregano|canela|paprica|cominho|louro|caldo|tempero|curry|curcuma|alho|salsa|chimichurri|cebola|noz-moscada|cravo|anis|mostarda em grao|alecrim|manjericao|lemon|acafrao|gengibre|cardamomo|erva-doce|tomilho|endro|garam|sumagre|zatar|jambu|alga",
	},
	{ "market.grocery.milk", "leite" },
}

local RULES: { [string]: { rules: { Rule }, rest: string } } = {
	grocery = { rules = GROCERY, rest = "market.grocery.other" },
	drinks = {
		rules = {
			{ "market.drinks.energy", "energetico" },
			{
				"market.drinks.sports",
				"isotonico|agua com eletrolitos|bebida eletrolitica|agua proteica",
			},
			{ "market.drinks.water", "agua" },
			{ "market.drinks.soda", "refrigerante|tubaina|cerveja de gengibre|cajuina" },
			{ "market.drinks.coffee", "cafe" },
			{ "market.drinks.tea", "cha|mate|kombucha" },
			{
				"market.drinks.dairy",
				"iogurte|achocolatado|milk-shake|shake|bebida de amendoa|bebida de aveia|bebida de soja|bebida de coco|bebida de castanha|bebida de arroz|bebida proteica",
			},
			{
				"market.drinks.juice",
				"suco|limonada|nectar|refresco|suquinho|caldo de cana|sidra|xarope|bebida de acai|bebida de babosa",
			},
		},
		rest = "market.drinks.other",
	},
	dairy = {
		rules = {
			{ "market.chilled.milk", "leite|achocolatado|bebida lactea|creme de leite" },
			{ "market.chilled.yogurt", "iogurte|kefir|skyr|coalhada|petit" },
			{ "market.chilled.butter", "manteiga|margarina" },
			{ "market.chilled.dessert", "pudim|arroz-doce|curau|chantili" },
			{
				"market.chilled.cheese",
				"queijo|requeijao|mucarela|parmesao|ricota|cottage|provolone|cream cheese|gorgonzola|burrata|mascarpone|pecorino|gruyere|palitos de queijo|pate de queijo|creme azedo",
			},
			{
				"market.chilled.deli",
				"presunto|salame|peito|salsicha|bacon|mortadela|pepperoni|linguica|pate|fiambre|pastrami|copa|bresaola",
			},
		},
		rest = "market.chilled.other",
	},
	frozen = {
		rules = {
			{ "market.frozen.acai", "acai" },
			{
				"market.frozen.icecream",
				"sorvete|picole|casquinha|frozen de|gelato|mochi|sorbet|caixa de picoles|*sorvete",
			},
			{ "market.frozen.pizza", "pizza|minipizza|calzone" },
			{ "market.frozen.burger", "hamburguer" },
			{ "market.frozen.potato", "batata|mandioca|polenta" },
			{
				"market.frozen.bakery",
				"pao|waffle|massa|croissant|bolo|churros|brownie|cheesecake",
			},
			{
				"market.frozen.meat",
				"file|camarao|asinha|salmao|tilapia|lula|peito|frango|carne|lombo|coxinha da asa|almondega|peixe|bacalhau|polvo|costela|linguica|coxa|peru|cordeiro|tiras de frango|costelinha|mexilhao",
			},
			{
				"market.frozen.fruit",
				"polpa|frutas|mix de frutas|manga|abacaxi|cereja|morango|banana|mirtilo|framboesa",
			},
			{
				"market.frozen.vegetables",
				"legumes|brocolis|quiabo|milho|ervilha|espinafre|vagem|couve|cenoura|edamame|selecao",
			},
			{
				"market.frozen.meals",
				"lasanha|prato|empanado|pastel|coxinha|quibe|empanadas|guioza|escondidinho|sopa|risoto|bolinho|esfiha|rolinho|torta|nhoque|macarrao|estrogonofe|crepe|yakisoba|quiche|moqueca|falafel|palitos|aneis|goma|feijoada|burrito",
			},
		},
		rest = "market.frozen.other",
	},
	produce = {
		rules = {
			{ "market.produce.fruit", "banana|maca|laranja" },
			{ "market.produce.vegetables", "tomate|batata|cebola|cenoura" },
			{ "market.produce.greens", "alface|couve|rucula|espinafre" },
		},
		rest = "market.produce.natural",
	},
	personal = {
		rules = {
			{
				"market.personal.baby",
				"fralda|lenco umedecido infantil|locao infantil|mamadeira|chupeta",
			},
			{
				"market.personal.oral",
				"creme dental|escova de dentes|escova interdental|fio dental|fitas clareadoras|limpador de lingua|pastilha para protese",
			},
			{
				"market.personal.conditioner",
				"condicionador|mascara capilar|creme para pentear|creme de pentear",
			},
			{ "market.personal.shampoo", "xampu" },
			{ "market.personal.deodorant", "desodorante|colonia|body splash|talco" },
			{
				"market.personal.shave",
				"aparelho de barbear|espuma de barbear|pos-barba|gel de barbear|laminas|oleo para barba|creme depilatorio|cera depilatoria",
			},
			{
				"market.personal.intimate",
				"absorvente|protetor diario|coletor|sabonete intimo",
			},
			{
				"market.personal.soap",
				"sabonete|bomba de banho|esponja de banho|bucha|touca de banho",
			},
			{
				"market.personal.makeup",
				"esmalte|demaquilante|mascara de cilios|discos|bb cream|batom|esponja de maquiagem|delineador|blush|po compacto|corretivo|pinceis|fixador de maquiagem|gloss|lapis|removedor de esmalte|lixa de unha|cortador|oleo de cuticula|pinca|agua micelar",
			},
			{
				"market.personal.hair",
				"tintura|gel fixador|escova|acessorios de cabelo|oleo capilar|elastico|spray fixador|creme para cachos|tonico capilar|difusor|protetor termico|ampola|pomada modeladora|mousse|pente",
			},
			{
				"market.personal.cream",
				"creme|hidratante|protetor labial|esfoliante|mascara|serum|tonico|oleo corporal|pos-sol|autobronzeador|gel secativo",
			},
		},
		rest = "market.personal.other",
	},
	household = {
		rules = {
			{ "market.cleaning.trash", "saco de lixo" },
			{ "market.cleaning.detergent", "detergente|pastilhas para lava-loucas" },
			{
				"market.cleaning.laundry",
				"sabao|amaciante|lava-roupas|alvejante|goma para|agua de passar|agua para ferro|tira-manchas|prendedor|cesto de roupa|varal|capa de tabua|saco para lavar",
			},
			{
				"market.cleaning.pests",
				"inseticida|espiral|antitraca|isca|gel contra|mata-moscas|ratoeira",
			},
			{
				"market.cleaning.paper",
				"papel higienico|papel toalha|papel-toalha|guardanapos|lenco",
			},
			{
				"market.others.car",
				"xampu automotivo|cera automotiva|pretinho|limpador de para-brisa|aromatizante de carro",
			},
			{
				"market.others.garden",
				"terra adubada|adubo|sementes|vaso|regador",
			},
			{
				"market.cleaning.sponges",
				"esponja|la de aco|pano|luvas de borracha",
			},
			{
				"market.cleaning.brooms",
				"vassoura|refil de mop|balde|rodo|pa de lixo|escova sanitaria|desentupidor|rolo tira-pelos|escova tira-pelos|saco para aspirador",
			},
			{
				"market.cleaning.products",
				"agua sanitaria|limpa|limpador|desinfetante|desengordurante|lustra|cera para|removedor|tira-mofo|pedra sanitaria|aromatizador|difusor|espuma para|graxa|desodorante",
			},
			{
				"market.others.electric",
				"lampada|pilhas|extensao|lanterna|filtro de linha|cabo usb|carregador|fone|luz noturna|detector",
			},
			{
				"market.others.tools",
				"lubrificante|cola|fita|jogo de chaves|martelo|pregos|buchas|trena|rolo de pintura|trincha|lixa|tinta|silicone|cadeado",
			},
			{
				"market.others.party",
				"copos|pratos|talheres|canudos|topo de bolo|baloes|velas|vela|sacola de presente|papel de presente|forminhas|marmitex|palitos|espetos|hashis",
			},
		},
		rest = "market.others.home",
	},
	pet = { rules = {}, rest = "market.others.pets" },
	stationery = { rules = {}, rest = "market.others.stationery" },
	toys = { rules = {}, rest = "market.others.toys" },
	pharmacy = {
		rules = {
			{
				"market.pharmacy.vitamins",
				"vitamina|multivitaminico|polivitaminico|zinco|omega|colageno|magnesio|ferro|probiotico|melatonina|complexo|calcio|fibra|creatina|proteina|biotina|glucosamina",
			},
			{
				"market.pharmacy.devices",
				"termometro|medidor|tiras de|mascara de nebulizacao|oximetro|teste|porta-comprimidos|munhequeira|joelheira|meia de|tala|estojo|oculos|aspirador|copo dosador|seringa|bolsa|pente",
			},
			{
				"market.pharmacy.remedies",
				"analgesico|antiacido|antialergico|antidiarreico|laxante|xarope|spray nasal|spray para|pomada|gotas|colirio|lagrima|creme antifungico|remedio|pastilha|adesivo para dor|goma de nicotina|soro de reidratacao|xampu antipiolho|gel",
			},
		},
		rest = "market.pharmacy.care",
	},
	snack = { rules = {}, rest = "food.snackbar.snack" },
	cafe = { rules = {}, rest = "food.cafe.counter" },
	meals = { rules = {}, rest = "food.restaurant.dishes" },
	bakery = {
		rules = {
			{
				"food.bakery.ingredients",
				"farinha|fermento|manteiga|ovos|acucar|polvilho|chocolate",
			},
		},
		rest = "food.bakery.ready",
	},
	acai = {
		rules = { { "sweet.acai.cups", "copo" }, { "sweet.acai.base", "polpa|creme|balde" } },
		rest = "sweet.acai.toppings",
	},
	icecream = {
		rules = {
			{ "sweet.icecream.cups", "casquinha|copinho" },
			{ "sweet.icecream.base", "pote" },
		},
		rest = "sweet.icecream.toppings",
	},
	electronics = {
		rules = { { "electronics.devices.accessories", "pelicula|capa" } },
		rest = "electronics.devices.devices",
	},
	fashion = {
		rules = { { "fashion.clothes.shoes", "tenis" } },
		rest = "fashion.clothes.clothes",
	},
	jewelry = {
		rules = { { "jewelry.jewels.gift", "estojo" } },
		rest = "jewelry.jewels.jewels",
	},
	autoparts = {
		rules = { { "auto.parts.fluids", "oleo" } },
		rest = "auto.parts.parts",
	},
}

-- `name` já sem acento e em minúsculas.
function SupplyTree.place(category: string, family: string, name: string): string?
	local set = RULES[category]
	if not set then
		return nil
	end
	for _, rule in set.rules do
		for _, raw in string.split(rule[2], "|") do
			local pattern = string.gsub(raw, "%-", " ") -- o nome chega sem hífen
			local mark = string.sub(pattern, 1, 1)
			if mark == "=" then
				if string.sub(pattern, 2) == family then
					return rule[1]
				end
			elseif mark == "*" then
				if string.find(name, string.sub(pattern, 2), 1, true) then
					return rule[1]
				end
			elseif string.sub(name, 1, #pattern) == pattern then
				-- Fim de palavra (ou plural): "sal" não pega "salsicha".
				local after = string.sub(name, #pattern + 1, #pattern + 1)
				if
					not string.match(after, "%a")
					or after == "s"
						and not string.match(string.sub(name, #pattern + 2, #pattern + 2), "%a")
				then
					return rule[1]
				end
			end
		end
	end
	return set.rest
end

return SupplyTree
