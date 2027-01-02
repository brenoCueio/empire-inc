--!strict
--[[
	Remotes: catálogo ÚNICO de RemoteEvents do jogo.

	O servidor cria todos na pasta ReplicatedStorage.Remotes ao iniciar; o
	cliente só usa os nomes daqui. Regra: o cliente envia INTENÇÕES
	("quero colocar o item X na célula Y"), nunca valores ("me dê $500").
	Todo remote do cliente passa pelo SecurityService (tipo, limite, taxa).
]]

export type Direction = "toServer" | "toClient"

return table.freeze({
	-- servidor -> cliente: estado do jogador (saldos, ambiente, idioma)
	StateSync = "toClient" :: Direction,
	-- servidor -> cliente: aviso curto na tela (chave de texto + parâmetros)
	Notify = "toClient" :: Direction,
	-- cliente -> servidor: pede o estado completo (ao abrir a interface)
	RequestState = "toServer" :: Direction,
	-- cliente -> servidor: ir para o próprio território
	GoHome = "toServer" :: Direction,
	-- cliente -> servidor: comprar parcela com $ (px, pz)
	BuyParcel = "toServer" :: Direction,
	-- cliente -> servidor: liberar o próximo andar com $
	BuyFloor = "toServer" :: Direction,
	-- cliente -> servidor: construir (itemId, x, z, andar, rotação, cor?, material?)
	PlaceItem = "toServer" :: Direction,
	-- cliente -> servidor: vender/desfazer um item (pid)
	RemoveItem = "toServer" :: Direction,
	-- cliente -> servidor: mudar cor/material de um item (pid, cor?, material?)
	PaintItem = "toServer" :: Direction,
	MoveItem = "toServer" :: Direction,
	MoveItems = "toServer" :: Direction,
	CopyItems = "toServer" :: Direction,
	RestoreItem = "toServer" :: Direction,
	ToggleFavorite = "toServer" :: Direction,
	SaveFolder = "toServer" :: Direction, -- pasta de favoritos (nome, nome antigo?)
	RemoveFolder = "toServer" :: Direction,
	ToggleFolderItem = "toServer" :: Direction, -- (pasta, itemId)
	SaveSwatch = "toServer" :: Direction,
	CollectPickup = "toServer" :: Direction,
	RemoveSwatch = "toServer" :: Direction,
	SetDisplayProduct = "toServer" :: Direction,
	SetMenuItem = "toServer" :: Direction,
	-- máquina de venda (pid, ação, espaço ou repositor?, produto?)
	MachineAction = "toServer" :: Direction,
	-- forno da padaria (pid, ação: start, take, on ou off, receita)
	BakeryAction = "toServer" :: Direction,
	PaintAccent = "toServer" :: Direction,
	-- cliente -> servidor: usar elevador (pid, andar)
	UseElevator = "toServer" :: Direction,
	-- cliente -> servidor: "OK" num passo do tutorial (id do passo)
	TutorialAck = "toServer" :: Direction,
	-- cliente -> servidor: pular o tutorial / retomar de onde faltava
	TutorialSkip = "toServer" :: Direction,
	TutorialResume = "toServer" :: Direction,
	-- cliente -> servidor: objetivo para acompanhar na tela ("" tira)
	TrackGoal = "toServer" :: Direction,
	-- cliente -> servidor: comandos de teste (só admins, nunca em produção)
	DevCommand = "toServer" :: Direction,
	-- servidor -> cliente (só DEV/TESTE): aponta a câmera para uma cena de teste
	DevCamera = "toClient" :: Direction,
	SupplyBuy = "toServer" :: Direction,
	SetContract = "toServer" :: Direction,
	-- cliente -> servidor: motorista da frota busca este produto (liga/desliga)
	SetDriver = "toServer" :: Direction,
	-- caixas físicas: pegar (doca|depósito, produto, pid?), guardar (pid),
	-- repor expositor (pid), largar; contratar/demitir (função, +1|-1)
	TakeBox = "toServer" :: Direction,
	StoreBox = "toServer" :: Direction,
	FillShelf = "toServer" :: Direction,
	DropBox = "toServer" :: Direction,
	HireStaff = "toServer" :: Direction,
	SetUniform = "toServer" :: Direction,
	-- estacionamento pago: quem paga ("free" | "buyers" | "all")
	SetParkingMode = "toServer" :: Direction,
	-- posto: compra de gasolina do fornecedor (litros)
	DriveThruOpen = "toServer" :: Direction, -- drive-thru: abre ou fecha
	BuyFuel = "toServer" :: Direction,
	ShopOpen = "toServer" :: Direction,
	SetPrice = "toServer" :: Direction,
	-- V0.3b picape: chamar, comprar carga no centro (produto, caixas), descarregar
	CallVehicle = "toServer" :: Direction,
	-- cliente -> servidor: resgatar código (texto digitado; validado só no servidor)
	RedeemCode = "toServer" :: Direction,
	LoadCargo = "toServer" :: Direction,
	UnloadCargo = "toServer" :: Direction,
	BuyVehicle = "toServer" :: Direction,
	SelectVehicle = "toServer" :: Direction,
	SetBrand = "toServer" :: Direction,
	StartCampaign = "toServer" :: Direction,
	TakeLoan = "toServer" :: Direction,
	SetLocale = "toServer" :: Direction,
	SetUi = "toServer" :: Direction, -- minimapa (0 a 2) e menu recolhido (só guarda)
	SetGraphics = "toServer" :: Direction, -- nível, opções e volumes (só guarda)
	RepayLoan = "toServer" :: Direction,
	-- servidor -> cliente: objetos sem acesso (lista de Access.Issue, total)
	AccessSync = "toClient" :: Direction,
	-- Recompensas: pede o painel; resgata ("daily" | "streak"). O servidor
	-- decide o dia e o prêmio.
	RequestRewards = "toServer" :: Direction,
	ClaimReward = "toServer" :: Direction,
	ClaimEvent = "toServer" :: Direction,
	ClaimCampaign = "toServer" :: Direction,
	-- Painel administrativo (AdminService confere a conta em cada pedido).
	AdminRequest = "toServer" :: Direction,
	AdminAction = "toServer" :: Direction,
	AdminSync = "toClient" :: Direction,
	-- servidor -> cliente: mês, sequência e histórico / prêmios recém-entregues
	RewardsSync = "toClient" :: Direction,
	RewardGranted = "toClient" :: Direction,
	-- Loja premium: pede uma oferta pelo id / oferta entregue (id, simulada)
	PremiumBuy = "toServer" :: Direction,
	PremiumGranted = "toClient" :: Direction,
	-- Fornecedor (V50): pedido do carrinho (modo, { { p = produto, u = un. } }),
	-- caderno de compras (favoritos, listas, filtros) e resposta do pedido.
	PlaceOrder = "toServer" :: Direction,
	RequestSupply = "toServer" :: Direction,
	SupplyFavorite = "toServer" :: Direction,
	SaveSupplyList = "toServer" :: Direction,
	RemoveSupplyList = "toServer" :: Direction,
	SaveSupplyView = "toServer" :: Direction,
	SaveSupplyCart = "toServer" :: Direction,
	SupplySync = "toClient" :: Direction,
	OrderPlaced = "toClient" :: Direction,
})
