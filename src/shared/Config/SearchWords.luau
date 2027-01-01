--!strict
--[[
	SearchWords: palavras que valem a mesma coisa na busca do Construir, em
	português e inglês, sem acento e no singular. Uma linha por assunto.
	Módulo PURO.
]]

return table.freeze({
	-- Palavras que não ajudam a achar nada.
	SKIP = " de da do das dos para com sem e o a os as um uma no na the of for with and to in ",
	GROUPS = {
		"caixa registradora checkout caixote engradado crate box autoatendimento kiosk atm pagamento checkouts",
		"geladeira refrigerador frigorifico freezer fridge refrigerator cooler expositora",
		"luz lampada poste luminaria led light lamp neon abajur lustre holofote refletor spot pendente chandelier iluminacao",
		"vidro glass vitrine janela window envidracada shopfront",
		"carro veiculo automovel car vehicle vaga estacionamento parking garagem pneu tire moto",
		"planta vaso flor vegetacao arvore arbusto plant flower tree jardim garden jardineira planter samambaia palmeira",
		"assento banco bench seat cadeira poltrona chair armchair sofa banqueta stool pufe ottoman",
		"escada stair stairs degrau escalator",
		"porta door portao gate",
		"parede wall muro divisoria divider",
		"piso chao floor assoalho deck laje",
		"mesa table escrivaninha desk",
		"lixo lixeira trash bin garbage reciclagem recycling cacamba dumpster",
		"placa sign letreiro banner fachada totem outdoor billboard",
		"tela tv televisao telao screen monitor video",
		"brinquedo parquinho toy playground escorregador slide balanco swing",
		"dinheiro cofre safe money vault atm banco",
		"banheiro wc toilet restroom sanitario",
		"natal christmas neve snow presente gift",
		"agua fonte chafariz lago water fountain pond piscina pool",
		"prateleira estante gondola shelf shelve bookshelf",
		"roupa moda arara clothe fashion manequim mannequin provador",
		"bicicleta bike bicycle bicicletario",
		"quadro pintura arte picture painting art mural poster",
		"cozinha fogao stove chapa griddle prato pratos feito kitchen_line forno oven kitchen",
		"cafe coffee espresso cafeteira",
		"musica music piano guitarra guitar bateria drum som speaker",
		"jogo game fliperama arcade",
		"academia gym musculacao esteira treadmill peso weight fitness",
		"cama bed quarto room hotel",
		"tapete rug carpete carpet passadeira",
		"asfalto asphalt rua road pista street",
		"seguranca security alarme extintor camera",
		"estatua statue escultura sculpture monumento monument busto",
		"cerca fence grade guarda railing",
		"toldo awning cobertura canopy pergola gazebo",
		"relogio clock",
		"armario cabinet locker arquivo gaveteiro",
		"elevador elevator lift",
		"doca dock palete pallet deposito warehouse carga cargo",
	},
})
