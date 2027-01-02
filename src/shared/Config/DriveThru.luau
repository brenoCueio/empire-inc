--!strict
--[[
	DriveThru: atendimento sem descer do carro (diretriz de 2027-01-01, seção
	10), ciclo básico. Caminho e fila em Logic/DriveThruLogic, mundo e dinheiro
	em DriveThruService. A comida é a das estações de receita da empresa
	(Store.STATIONS), com o mesmo cardápio, preço e estoque do balcão.
]]

local DriveThru = {}

-- Peças, pela etapa. Totem e janela de retirada são obrigatórios. Sem janela
-- de pagamento, o cliente paga na retirada, e a fila anda mais devagar.
DriveThru.STAGES = table.freeze({
	drive_menu = "order",
	drive_pay = "pay",
	drive_window = "pickup",
}) :: { [string]: string }

DriveThru.ROLE = "drivethru" -- quem atende (Store.STAFF)

-- Distâncias em células, pelo meio da pista.
DriveThru.GAP = 4 -- entre um carro parado e o de trás (16 studs)
DriveThru.QUEUE = 4 -- carros esperando antes do totem
DriveThru.TURN = 3 -- reta mínima para dar meia-volta com duas curvas

DriveThru.SPEED = 16 -- studs por segundo, a do carro de cliente
DriveThru.ORDER_SECONDS = 6
DriveThru.PAY_SECONDS = 3
DriveThru.PREP_SECONDS = 8 -- preparo, contado do pagamento
DriveThru.HAND_SECONDS = 2
DriveThru.HELPER_RATE = 0.4 -- cada atendente além do primeiro no preparo

-- Carros por minuto com MENU_FULL opções no cardápio; com menos, vem menos.
DriveThru.PULL = 2
DriveThru.MENU_FULL = 4

return table.freeze(DriveThru)
