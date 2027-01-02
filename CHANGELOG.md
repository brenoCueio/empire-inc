# Changelog

Todas as mudanças relevantes do Empire Tycoon Inc. ficam registradas aqui.
Formato baseado em [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/).
Versões publicadas na experiência pública só existem com autorização do dono.


## 2027-01-02
- Drive-thru: a sacola agora espera no balcão enquanto o carro chega, vai até a janela do motorista e para um instante. Antes passava em 1,2 s e entrava no meio do carro, e ninguém via (teste de tela da 3c8d10b). Gerente do posto: o texto diz que ele compra abaixo de 35%, e o shopping de teste começa com a gasolina perto desse ponto.
- Cartão da retirada: no computador fica à esquerda, ao lado do menu. À direita o "Chamar veículo" não respondia ao clique (teste 322d5b1). No celular não mudou.
- Carrinho do Fornecedor: fica guardado no perfil e volta ao entrar (antes vivia só no aparelho; teste de tela aa9d6de, 0sv). O Modo de teste tem o carrinho dele. Favoritos e filtros também chegam quando o perfil demora a carregar. Chave opcional supply.cart, sem versão nova do perfil.
- Limpeza de terreno grande: quem entra não espera mais (no Studio, 10.000 itens levavam uns 5 minutos). As peças antigas vão para uma pasta à parte; o jogador recebe um território livre e, com o servidor cheio, espera só o que está nas parcelas dele, com a limpeza até 4 vezes mais rápida. Limpezas grandes escrevem "[Limpeza]" no log, com tempo e custo.
- Cliques na faixa direita: se só o soltar do mouse chega ao jogo, o botão de fechar ou de ação embaixo dele responde, e o log de DEV e TESTE mostra "só soltou". Causa ainda sem confirmação.
- Vitrines do Modo de teste: bonecos entre a câmera e a peça somem só naquele aparelho, e o seu também, até você andar. Na vitrine dos equipamentos, o carro vendido volta quando a câmera vai às vagas. No jogo nada mudou: o dono compra cada carro.
- Modo de teste: "Vitrine dos equipamentos" monta as 21 peças da concessionária, oficina, hotel e escritório, com carros, autopeças e equipe, e leva a câmera de frente a cada uma. Roteiro 0sm.
- Finanças: o pão de queijo e o croissant assados na casa contam na Padaria, que pagou padeiro e ingredientes. Antes a receita ia para a Cafeteria e a Padaria mostrava só despesa.
- Funcionários: o repositor e o padeiro usam o depósito mais perto do destino, de preferência no mesmo andar. Antes todos usavam o primeiro depósito, no térreo.
- Shopping de teste: duas estantes de pães e um porta-paletes no 3º piso.
- Máquinas: quando duas vendiam no mesmo instante, a segunda venda era recusada como "duplicate" e o dono não recebia. Cada venda tem agora o seu número. Devolução e melhoria de uma máquina que voltou com "desfazer" também.
- Posto: gerente ($2 por minuto, opcional) compra combustível sozinho quando o tanque baixa e deixa pelo menos $1.000 no saldo. O frentista vende o óleo de motor exposto na loja a 1 em cada 10 motoristas. Simulação em docs/FUEL.md.
- Posto: aspirador de carro ($900, cobra $10 por carro) e placa de conveniência ($600). Com a placa, 35% de quem abastece ou recarrega estaciona o mesmo carro e entra na loja para uma compra rápida. Precisa da loja aberta e de vaga livre. Simulação em docs/FUEL.md, sem despesa fixa nova. Painel do posto mais baixo, para caber no celular.
- Correção: nenhum cliente da loja chegava de carro desde a mudança do limite de itens (c03cb50), em qualquer terreno com vagas, e por isso o estacionamento pago nunca recebia. A loja procurava a vaga numa lista de peças sem o asfalto. Agora usa o terreno completo, com as ruas guardadas até a planta mudar. O painel também mostra quantos carros estão parados agora.
- Correção vista no teste de tela: os avisos "Ver posto", "Ver drive-thru" e "Configurar" do estacionamento não apareciam. O modelo chega ao aparelho antes das partes, e o aviso só tentava uma vez. Agora tenta de novo a cada parte que chega (PiecePrompt), em todo terreno, e alcança 10 studs em vez de 8. O elevador tinha a mesma falha e recebeu a mesma correção. Roteiro 0ps passo 3, 0dt passo 4, 0ep passo 1.
- Posto: etanol e diesel, cada um com tanque ($2.000 e $3.400), preço e pedido próprios, nas mesmas baias e bombas. Etanol vende a $4,00 e custa $3,50 o litro; diesel, $7,00 e $6,20, com menos carros e tanques maiores. O painel escolhe o combustível em abas. A gasolina guardada e os preços dela não mudaram. Simulação em docs/FUEL.md. Roteiro 0pd.
- Campos de texto: o resgate da primeira letra lê o código da tecla quando o Roblox não devolve a letra (no teste em c9cbdf1 ele veio vazio, e o resgate não teria como agir). O log "[Campo]" mostra o nome da primeira tecla.
- Padaria: o padeiro só assa o que tem vitrine (antes, com o depósito cheio, as fornadas sem vitrine travavam os fornos). O painel Produção avisa "sem vitrine livre", o forno sem kits diz "sem kits de pratos" em vez de "vazio", e o shopping de teste começa com ingredientes no depósito.
- Terreno grande (teste no Studio, c9cbdf1): tirar 6.000 itens de uma vez estourava o tempo do servidor e deixava o jogador sem terreno montado. Agora as peças saem em pedaços, como já entravam, também quando um jogador de verdade sai. Quem entra num território ainda em limpeza espera ela acabar. O Modo de teste só devolve o perfil real depois da limpeza. Progresso e formato do salvamento iguais.
- Campos de texto: letras que chegam até 0,15 s antes do clique também voltam ao campo ("banca" ainda virava "anca" às vezes), com uma linha "[Campo]" no log de teste para achar a causa se acontecer de novo.
- Marcas próprias (docs/BRANDS.md): registro central em Config/Brands, com Big Açaí liberado só no Studio. Na TESTE e na produção entra uma marca fictícia, por causa das regras de publicidade do Roblox. A logomarca entra por um id de imagem ainda provisório.
- Big Açaí: 12 peças novas no Construir (balcão, quiosque, freezer, mesa, guarda-sol, letreiro, totem, cardápio digital, banner, painel, placa e copo gigante), 7 produtos especiais e 3 complementos. Lucro bruto simulado de $63 para $67 por minuto.
- Copo de açaí montado em camadas conforme o pedido: no balcão por etapas, na mão do cliente e à mesa. Quem compra açaí senta se sobrar mesa e não a suja; sem mesa, leva na mão.
- Atendente de açaí ($5/min, até 3, um por balcão): monta e entrega o copo atrás do balcão ou dentro do quiosque. Oferece complementos e o produto maior; numa loja de 1 caixa a simulação dá $5,8 a mais por minuto, antes do salário. O balcão segue funcionando sem ele.
- Rótulos: as 19 marcas fictícias têm letra própria, escrita nas mercadorias da frente da prateleira e na miniatura do fornecedor.
- Açaiteria: fachada, parede com papel da marca, moto com caixa térmica, mochila, furgão e caminhão frigorífico no Construir. O veículo do fornecedor leva a marca quando traz mercadoria de açaí. Balde de festa de 10 litros para o freezer ($205, um por cliente, nível 3).
- Franquias: plano e primeiros números em docs/FRANCHISE.md. Nada no jogo ainda.
- Embalagens da açaiteria: sacola da marca com copos tampados para quem compra mais de um, guardanapos e tampas no balcão, caixa de festa no quiosque. O atendente segura o copo pronto e o entrega.
- Modo de teste: "Vitrine das marcas" monta a açaiteria e um expositor por tipo de embalagem e leva a câmera, parada, a 19 conjuntos. Andar devolve a câmera. Depois do teste de tela aa9d6de: caixa visto do alto, ferramentas e autopeças em pontas de gôndola com a câmera perto, moto, furgão e caminhão de lado.
- Embalagens de roupas, calçados, ferramentas e autopeças (Config/Packs), iguais no fornecedor, no expositor, na cesta e na esteira: peça dobrada com cinta, caixa de sapato, cartela com a ferramenta, rolo, pneu, galão e bateria. Marcas fictícias novas só na embalagem: Fio Sereno, Pisaleve e Motorva.
- Araras, painel, mesa e estantes de calçados mostram o estoque de verdade, unidade por unidade, no lugar das peças fixas.
- Uniformes: camiseta como peça nova e a cor "Marca", que põe o logotipo no peito ou no avental e no boné de qualquer função.
- Mercadorias: a cor principal da embalagem é sempre a da marca (19 marcas fictícias), igual no fornecedor, na prateleira, na cesta e no caixa.
- Posto de combustível, segunda parte: recarga elétrica (o carregador que já existia agora funciona numa baia, $1 por kWh), calibrador ($600, $6 por carro) e lavagem automática ($6.500, $25 por carro, com escovas girando e jato). Nenhum dos três precisa de combustível. Cobertura ($2.400, até 15% mais carros) e totem com os preços ($1.200, 10% mais carros). Frentista ($4/min, no máximo 1): abastece no lugar do motorista, traz mais carros e libera a baia antes. Simulação em docs/FUEL.md. O Construir ganhou a categoria "Posto e drive-thru". Roteiro 0px.
- Drive-thru, balanceamento (docs/DRIVE_THRU.md, `lune run tools/drive_sim`): uma estação inteira paga o atendente de $6/min com sobra de $8 a $57 por minuto em todo movimento possível. O segundo atendente nunca se pagava e saiu: o máximo agora é 1, e quem tinha 2 fica com 1. O painel avisa quando o cardápio tem menos de 4 opções.
- Shopping demonstrativo: 4 cadeiras em volta de cada mesa do restaurante e da praça de alimentação (de cima só apareciam as mesas).
- Drive-thru, ciclo básico: totem de pedidos ($2.400), janela de retirada ($3.600) e janela de pagamento opcional ($2.800). O carro entra pela rua, espera na fila, pede no totem, paga, recebe o saquinho na janela e sai pela pista. A pista passa dois blocos à frente das peças, tem 3 blocos de largura e precisa chegar e voltar à rua sem ré; sem isso não funciona, e o painel diz em que trecho parou. Vende o que as estações de lanches, pratos, açaí e sorvete têm, com o mesmo cardápio, preço e ingredientes, e a receita entra no negócio da comida. Precisa do novo atendente do drive-thru ($6/min). Uma volta completa no shopping de teste, na parcela da frente à direita. Roteiro 0dt.
- Finanças: além do lucro (caixa), o "lucro sobre o vendido" por negócio e no total. A mercadoria conta só quando vende, pelo preço de tabela do fornecedor; a comprada e parada fica fora. Campos opcionais cogs e bought em cada negócio, só estatística (o saldo e os preços não mudam). O "?" de Finanças explica a diferença.
- Medidor de Desempenho mostra "filas:" (EmpireLanes: ritmo de cada caixa, tempo escolhendo, portão).
- Padaria com produção própria: o forno industrial e o forno a lenha, que já existiam, agora assam oito receitas (pães, salgados, doces e bolo) com ingredientes do fornecedor. Uma fornada rende uma caixa; sai na mão do jogador ou do padeiro e vai para a vitrine. Função nova Padeiro (categoria Produção, $7 por minuto), painel Produção com custo, preço e lucro por fornada, negócio "Padaria" em Finanças e ajuda própria. O forno industrial continua servindo pratos. Detalhes e simulação: docs/BAKERY.md. Ainda não visto no Roblox; roteiro docs/qa/v50-padaria.
- Açaiteria completa, na estação de açaí que já existia: seis tamanhos (150 ml a 1 litro), nove sabores e dezesseis complementos, com 21 ingredientes novos no fornecedor. O sabor é um creme que entra no lugar do tradicional e soma no preço; cada copo aceita até três complementos. Preços dos tamanhos antigos não mudaram. Faltou ingrediente na hora: o cliente leva outro sabor antes de diminuir o copo.
- Cardápio das estações de receita (açaí, sorvete, chapa e pratos) em painel próprio (RecipeMenuController), por categorias: preço, margem, quanto ainda sai e liga/desliga. Aba de estoque em litros, quilos e unidades, com o rendimento por caixa (10 L de polpa = 28 copos de 500 ml). Abre com E na estação, de mãos vazias.
- Desempenho: quando muitos clientes chegam de carro no mesmo instante (shopping de teste cheio), as ruas do terreno são calculadas uma vez, e não uma por carro. O passo mais lento da loja caiu de cerca de 430 ms para menos de 100 ms no teste do servidor.
- Correção: o repositor nunca levava granola, banana, batata palha, parmesão e outros ingredientes cujo pote é menor que meia caixa. Agora leva, e põe base e embalagem antes de sabores e complementos.
- Ajuda do Fornecedor: botão "?" no painel e respostas reescritas para a compra por unidade, o carrinho, as três formas de receber e a rota no mapa.
- Cartão da retirada: a tecla N faz o passo do botão (chamar veículo, carregar, descarregar).
- Limite de itens por terreno: de 1.500 para 10.000, com um segundo limite de 50.000 peças 3D, que é o que pesa no celular (docs/ITEM_LIMIT.md). O Construir, a loja, o acesso e as vagas deixaram de percorrer o terreno inteiro a cada conta. Progresso e formato do salvamento iguais. Modo de teste ganhou "Montar terreno cheio" (3.000, 6.000 e 10.000 itens) para medir no aparelho. Ainda não visto no Roblox; roteiro docs/qa/v50-limite.
- Fornecedor, teste de tela c4b61f1: "Adicionar" ficou maior, encostado na quantidade, com o valor dentro, e sem quantidade escolhida soma 1 unidade. Os atalhos agora somam (+5, +50, +100). Todos os botões do fornecedor agem ao apertar o mouse e aceitam cliques seguidos; a atualização da tela não perde mais o clique. "Limpar filtros" fica sempre no lugar. Com painel aberto, os avisos aparecem no cabeçalho. O clique se perdia porque uma faixa no lado direito da tela engole cliques em qualquer painel; essa correção é da frente do catálogo.
- Teste de tela adf62c0: a lotação escolhida no Modo de teste não se perde mais ao montar o shopping (ficava em 12). Ritmo medido por caixa; atributo EmpireLanes com ritmo, tempo escolhendo e portão da entrada.
- Restaurante: quem paga no 3º piso senta nas mesas do mesmo andar (antes ia para a praça de alimentação e saía pela escada).
- Shopping de teste: eletrônicos com lacrados no depósito (antes nenhuma venda).
- "Comprar e abastecer empresa demo" recusa quando a área já está ocupada (montava por cima do shopping).

## 2027-01-01
- Fornecedor: botão "Voltar" no canto esquerdo, segunda saída do painel, longe da faixa direita onde o X perde cliques. A tecla P também fecha.
- Painel Dev: botão "Abastecer móveis colocados" enche os expositores, estações, máquinas e tanques que já estão no terreno, com reposição no depósito, sem montar nada. Só DEV e TESTE, conferido no servidor.
- Campos de texto: a letra digitada no mesmo quadro do clique também volta ("banca" virava "anca" com digitação muito rápida).
- Campos de texto: as letras digitadas logo depois do clique são devolvidas mesmo quando o campo demora a receber o teclado ("banca" virava "nca").
- Cliques engolidos na faixa direita da tela: os botões de fechar e as setas de andar respondem mesmo quando o Roblox não entrega o clique ao jogo, e o log de teste registra "engolido". O medidor de desempenho some por inteiro ao ser desligado e sai da frente quando um painel ou o Construir abre; ele passou da direita para a esquerda da tela. O botão do guia da retirada (Chamar veículo) também responde ao clique engolido.
- Painel Dev: botão que prende a lista de jogadores do Roblox ligada ou desligada, para achar quem engole os cliques da faixa direita.
- Avisos no topo da tela: não seguram mais o clique do que está embaixo, e um toque no aviso o dispensa.
- Mercadoria: com pouco estoque, a fila da frente de todas as prateleiras aparece primeiro; a banca e a ilha enchiam só um lado. O interior das peças geladas ficou mais escuro.
- Ferramenta de teste: abastecer a empresa demo também pede bananas e pizza congelada.
- Ficha da peça e prêmios: o modelo abre de frente e balança para os lados; antes dava a volta inteira e o freezer vertical aparecia de costas, como um bloco branco.
- Cena 12 (carro de cliente na rampa): não apareceu na TESTE. Agora o carro tenta outro modelo se um falhar, chega sempre ao aparelho do jogador e a cena escreve no log o resultado ou por que não rodou. Roteiro 0cb.
- Posto de combustível, ciclo básico: baia de abastecimento nova ($1.200), tanque de 1.000 L novo ($2.000) e a bomba retrô, que era decoração e mantém id e preço. O carro entra pela rua, para na baia, o motorista abastece com a mangueira (visor com litros e valor), paga e sai. A gasolina é comprada do fornecedor no painel da bomba (250, 500 ou 1.000 L) e chega em 2 minutos num caminhão-tanque. Vende a $6,00 o litro e custa $5,40. Aparece em Finanças como "Posto de combustível". A baia não conta como vaga. Duas baias no shopping de teste. Roteiro 0ps.
- Estacionamento pago: totem novo (40 carros) e o parquímetro (5 carros) cobram por tempo de parada, com cancela e acesso a pé. O dono escolhe entre grátis, só quem não compra, ou todos. Tarifa tabelada de $6 a $20; cobrar reduz o movimento em 3% ou 8%. O cliente passa no totem antes de voltar ao carro e a receita aparece em Finanças como "Estacionamento". Começa grátis para todos. Roteiro 0ep.
- Empresa, lista de expositores: cada um aparece com o nome da peça (Banca de hortifrúti, Freezer vertical), numerado quando há mais de um igual; antes todos eram "Prateleira".
- Construir: o histórico de desfazer é limpo ao entrar ou sair do Modo de teste, que é outro terreno.
- Equipamentos novos, leva 3 (21 peças). Concessionária: vaga de exposição iluminada e vaga de pátio, com mesa de negociação e painel de cores de cenário. Oficina: box com elevador pantográfico, box de lavagem e estante de autopeças que vende; bancada, balanceadora e scanner de cenário. Hotel: três quartos novos que hospedam, recepção e carrinho de camareira de cenário. Escritório: salas comerciais de dois tamanhos que se alugam a empresas fictícias, com as regras de aluguel do shopping; estação de trabalho, mesas de reunião e de diretoria e rack de servidores de cenário. Variações com o mesmo preço dividem o cartão. Roteiro 0sm.
- Ajuda: botão "?" em Empresa, Construir, Expandir, Mapa, Finanças, Bônus e Diagnóstico, com perguntas e respostas curtas do tema daquela tela, em português e inglês. São 10 temas (Config/Help), todos também em Ajustes, aba Geral. O tema Fornecedor está pronto; o botão entra com a reforma daquele painel.
- Interface limpa: F2 (ou Ajustes, aba Geral) esconde tudo, inclusive os avisos de interação, para observar, fotografar e gravar; o menu da esquerda recolhe por uma seta; e o minimapa pode ser desligado, normal ou grande. As escolhas ficam salvas (chave opcional settings.ui).
- Missões fora da tela. Viraram Bônus e Conquistas, no botão Bônus, com as abas Diário, Sequência, Objetivos, Desafios, Conquistas, Eventos e Códigos. Os 28 objetivos são opcionais, contam ao mesmo tempo e pagam sozinhos, uma vez só; os 21 antigos mantêm progresso e prêmio já pago. O jogador pode escolher um para acompanhar na tela, e por padrão nenhum aparece. Prêmio só em dinheiro do jogo, nunca diamantes.
- Mapa completo com a largura do mapa e da lista: o "Fechar" saiu do canto direito da tela, onde o clique do teste não chegava ao jogo. No Construir, as setas de andar foram para o lado das ferramentas (o aviso de problemas cobria a de descer), respondem ao apertar o mouse, e o teclado numérico também troca de andar.
- Todo botão de fechar também aceita o clique até 16 pontos ao lado. Em DEV e TESTE o log "[Painel] clique" vale para todo clique e diz onde o botão de fechar está.
- Fornecedor refeito (ainda não visto no Roblox; roteiro docs/qa/v50-fornecedor). Lista vertical por categorias e subcategorias, com busca, ordem e filtros guardados no perfil; compra por unidade (5, 50, 100 ou o número digitado) com caixas montadas sozinhas e pagamento só do que foi pedido; carrinho com listas salvas, repetir pedido e completar estoque; ficha com "Onde posso vender?" que abre a peça no Construir.
- Três formas de receber no mesmo pedido: entrega do fornecedor, motorista da frota e "Eu busco". Pedido numerado, com andamento na aba Pedidos. A retirada tem guia passo a passo com rota pelas ruas no minimapa, destaque do veículo, da área de carga e da doca. O caminhão do pedido anda pela cidade e no mapa de quem comprou.
- Entretenimento por ficha, na base das máquinas automáticas: 13 peças que eram decoração passam a cobrar pelo uso (fliperama, pebolim, pingue-pongue, cesta de basquete, teste de força, carrinho de moedinha, foguete de mola, carro de bombeiro, jukebox, cabine de fotos, poltrona de massagem, binóculo e carregador de celular). Mesmo id e preço: quem comprou ganha a função. Sem estoque, sem sorteio e sem prêmio; a renda aparece em Finanças como Entretenimento. A máquina de pelúcia vende a pelúcia escolhida, com entrega certa. Cliente senta na poltrona; brinquedos balançam, luzes piscam, bolas voam e a cabine dispara o flash.
- Autoatendimento: caixa novo (`self_checkout`, $1.800), em que o cliente passa, paga e ensaca sozinho, e o totem de autoatendimento, que era decoração, vira totem de pedidos de comida. Funcionam sem funcionário, mas são mais lentos que o caixa comum e recusam o que não cabe: até 6 unidades de prateleira no caixa, só comida feita na hora no totem. Cliente recusado sai dizendo o motivo, e o gerente avisa.
- Máquinas automáticas de venda, com base única (Config/Machines, Logic/MachineLogic, MachineService, MachineController). Funcionam 11: refrigerantes, água, sucos, energéticos, salgadinhos, chocolates, doces, café, chicletes, pipoca e brinquedos. A de bebidas, a de chicletes e o carrinho de pipoca já existiam como decoração: mesmo id e preço, modelo novo, e quem comprou ganha a função. Vendem sem caixa e com a empresa fechada; o cliente chega, olha, paga, espera e leva. Estoque por produto, caixa da mão ou repositor, 5 níveis, painel por máquina (E ou clique) e lista por categoria da mais lucrativa para a menos. Energia e manutenção só na simulação (docs/MACHINES.md).
- Fogão de pratos (kitchen_line): estação de receita do restaurante. Prato feito, frango grelhado e macarrão ao sugo montados com arroz, feijão, bife, frango, massa, molho e salada; farofa e parmesão como adicionais. Sem prato descartável não sai. Um no restaurante do shopping, abastecido.
- Painel de funcionários por categoria: Atendimento (caixa, bilheteiro, recepcionista, vendedor), Estoque e reposição, Limpeza e manutenção (Store.STAFF_CATEGORIES).
- Modo de teste: três cenas da rampa (carro de cliente, picape e caminhão). Picape e caminhão sobem e descem sozinhos pelo mesmo código da direção e o jogo avisa se passou ou qual foi o defeito. Roteiro 0ca.
- Restaurante do shopping vendendo: forno industrial, bufê e fritadeira com pratos, e dois caixas próprios no salão. Quem comprou no andar paga no caixa do andar (não desce ao supermercado) e, como vai comer, aceita esperar mais na fila (Store.DINE_PATIENCE). Até 6 caixas por empresa (eram 4).
- Shopping demonstrativo: café, moda, joalheria, eletrônicos e restaurante montados com produtos (antes ficavam vazios e só davam custo em Finanças).
- Botões: o clique que o Roblox perde (peça invisível de outra tela por cima, ou jogo lento) agora chega pelo lugar do mouse em todo botão de fechar e sair, não só nos painéis (Logic/ClickReach). A prévia ganhou um robô que aperta todos os botões visíveis das telas e acusa botão sem ação. Nas 44 telas, nenhum ficou sem ação.
- Construir, Funcionalidades: categorias novas pela função do equipamento (Máquinas automáticas, Autoatendimento, Alimentação, Entretenimento, Serviços, Automotivo, Tecnologia, Administração, Logística, Publicidade, Utilidades, Hotelaria, Energia), além das que já existiam. Categoria sem peça não aparece.
- Ficha da peça: o modelo que gira cabe inteiro na janela (saía cortado) e a categoria mostra o nome, sem a chave interna "cat.functional.cooling.all".
- Cliente que sai satisfeito (5 estrelas) acena para o caixa (animação de tchau do próprio Roblox).
- Fila lenta (maior motivo de desistência no teste de tela): o caixa agora mede quanto tempo leva cada atendimento, com a caminhada até o balcão, e a fila de cada caixa aceita só quem ele atende dentro da paciência do cliente (Store.QUEUE_WAIT_SHARE). Quem não caberia nem entra.
- Ilha de congelados com vidro alto na frente e atrás, e freezer vertical com moldura nas portas; os dois com fundo escuro, porque na prévia pareciam brancos e opacos. Nas miniaturas do Construir, peça de vidro usa plástico liso com a mesma transparência. Contador de modelos do cartão (1/2) ganhou fundo escuro.
- Painéis: o X confere o lugar do clique e fecha mesmo com uma peça invisível de outra tela por cima (proteção; a causa do X de Finanças que não fecha ainda está em investigação). Medidor de desempenho fica embaixo dos painéis, ao lado das setas de andar no Construir, com dois valores por linha.
- Correções do reteste 0fx, ainda não confirmadas na tela. Com a câmera em primeira pessoa o Roblox prende o mouse no centro e nenhum botão de painel recebia clique: agora qualquer painel aberto (e o elevador) solta o mouse, e o Construir também. Campo de texto recupera as letras apertadas no mesmo instante do clique (Logic/LostKeys). Trocar de andar no Construir tem prioridade sobre outros scripts e ganhou as teclas U e J. Em DEV e TESTE, cada clique com painel aberto escreve no log onde caiu ("[Painel] clique").
- Equipamentos novos, leva 2 (18 peças). Cafeteria: balcões de café clássico e moderno. Sorveteria: estação de açaí de madeira e vitrine de sorvetes. Roupas: painel de roupas, mesa de dobrados, parede de calçados e provador moderno. Joalheria: vitrines de mármore e moderna e torre de joias. Eletrônicos: mesas de celulares e de computadores e estante de acessórios. De cenário: moedor com silos, liquidificadores, porta-copos e bancada de assistência técnica. Roteiro 0sl.
- Repositor faz barulho de caixa ao pôr a mercadoria na prateleira (só perto da câmera, sem somar quando vários trabalham juntos).
- Clientes mais variados: crianças (cerca de 1 em 10, menores e sem bolsa), pessoas mais velhas (cabelo grisalho ou branco) e óculos. Os adultos de antes continuam com o mesmo visual.
- Clientes sentam à mesa para comer (animação de sentar do Roblox), virados para o meio da mesa, e levantam ao ir embora. Restaurante do shopping com cozinha de inox (coifas, bancada, pia, lava-louças).
- Equipamentos novos para negócios que já existem, leva 1 (Config/SegmentKits, 25 peças). Supermercado: ponta de gôndola, banca de hortifrúti (madeira e metal), ilha de congelados, freezer vertical, balcão de açougue, balcão de frios e estante de pães. Restaurante: forno, fritadeira e buffet que preparam pratos; bancada (inox, madeira e mármore), pia, lava-louças e coifa de cenário. Banco: guichês de mármore e moderno que atendem; mesa do gerente, contadora e totem de senhas de cenário. Balcão com caixa em madeira, mármore e vidro, no mesmo cartão do balcão. Roteiro 0sk.
- Banana, maçã, tomate, ovo e outras seis mercadorias apareciam na prateleira com cor sorteada; agora têm a cor do alimento.
- tools/model-preview: folha com a forma dos itens do Construir, sem abrir o Roblox.
- Finanças: salários e custo de funcionamento divididos por negócio. Cada função paga para o negócio em que trabalha e cada expositor para o negócio do que ele expõe; antes tudo caía no Varejo (que aparecia com -$332 no teste). Ou paga tudo, ou nada.
- Shopping demonstrativo, parte 3: praça de alimentação no 2º piso, restaurante e cinema no 3º, academia e escritório no 4º e terraço na cobertura. Escadas no saguão ligam todos os andares, e o cinema tem bilheteiro na equipe do botão.

## 2026-12-29
- Escada rolante: a base maciça do chão até o andar de cima virou uma viga inclinada com um pilar, e o vão embaixo fica aberto (quadro ME do átrio).
- Correções do teste na tela (docs/qa/v50-tela-4de6fda): botões de fechar agem ao apertar (Theme.onPress) e o painel fecha pelo relógio, sem depender do aviso da animação; Finanças refaz as listas no máximo uma vez por segundo; campos de texto recebem o teclado ao apertar (Theme.quickFocus). Construir abre no andar em que o personagem está, avisa quando há andares transparentes acima e quando não há andar liberado para subir. Roteiro 0fx.
- Veículos nas rampas: as sete rampas de carro ganharam barra de altura nas duas bocas, que segura só o caminhão (picape, van, jogador e clientes passam); a industrial continua livre. O veículo dirigido inclina com o chão e sobe devagar, em vez de ficar nivelado com a traseira no ar. O motorista do caminhão recebe um aviso perto da barra. Roteiro 0cr.
- Depois do teste de 30 min no shopping (13% compravam, fila cheia dominava): só entra quem os caixas conseguem atender (Store.ENTRY_GATE), cada caixa tem a sua fila, a fila não entra mais na gôndola da frente, gôndolas do meio do mercado viradas para a entrada, manequins da moda nos cantos e a cena "compra de um cliente" devolve a multidão ao terminar.
- Mapa: lista de destinos ao lado do desenho, com distância e donos dos terrenos; no celular dá para escolher sem acertar os prédios pequenos. Roteiro 0mp.
- Pastas de favoritos no Construir: o jogador cria, renomeia e apaga até 12 pastas de 60 peças, salvas no perfil (chave opcional `settings.folders`, sem versão nova). O nome passa pelo filtro do Roblox no servidor (FolderService).
- Ficha da peça (botão "i" no cartão): modelo 3D que gira ao arrastar, descrição, capacidade, variedades, espaço que precisa ficar livre, negócios, categoria e pastas. Os dados vêm das tabelas do servidor (Logic/ItemFacts). Roteiro 0fp.
- Construir com catálogo novo em níveis: 14 categorias, subcategorias e divisões; Funcionalidades também por negócio e Decoração por ambiente e estilo. Peças de mesmo preço, tamanho e função dividem um cartão com setinhas (letreiros, asfaltos, janelas), e pisos e paredes têm desenhos prontos (madeira: original, carvalho, nogueira e deck). Recentes, Tudo, catálogo que recolhe, posição de rolagem guardada por categoria. Só os cartões visíveis existem e as miniaturas nascem aos poucos. Etiquetas em Config/CatalogTags; nenhum id mudou. Roteiro 0ct.
- Busca do Construir em português e inglês, com plural, sinônimos, categoria, negócio e erro de digitação; resultados separados por assunto. Filtros que combinam: preço, tamanho, característica e vários negócios.
- Câmera livre no Construir e no Expandir, como a do personagem: segurar o botão direito e arrastar gira e inclina (até olhar para cima), roda aproxima até 6 studs, WASD ou botão do meio move. Causa da câmera travada: o Roblox só informa o movimento do mouse com ele preso, e o jogo não prendia. No celular, um dedo gira, dois movem e a pinça aproxima; vender, pintar e mover só agem no toque curto (antes, começar a arrastar já vendia a peça embaixo do dedo). O Construir abre onde o personagem está. Roteiro 0cm.
- Retirar uma peça do mapa devolve tudo o que foi pago, a qualquer momento (antes, metade depois de 60 segundos). Presente volta para a lista de presentes, vaga fica guardada e peça montada pela ferramenta de teste não vale dinheiro. Trocar parede por peça mais barata devolve a diferença. Retirar não conta como dinheiro ganho, para não aumentar o limite do empréstimo.
- Ícones próprios também nas ferramentas do Construir (mover, girar, duplicar, pintar, vender), no saldo, nos diamantes e na engrenagem do topo. Som ambiente dos eventos na praça escolhido (o mesmo movimento distante do shopping, mais baixo; falta ouvir). Diretriz da reestruturação do Construir guardada em docs/prompts/DIRETRIZ_2026-12-29_CONSTRUIR.md.
- Subsolo, regras prontas e desligadas (Estate.BASEMENT_FLOORS = 0): piso obrigatório, vão no térreo, poço do elevador, acesso e limites do servidor. Falta o chão recortado, a interface e o perfil v12 (docs/BASEMENT_PLAN.md).
- Expandir território: comprar andar agora pede confirmação, e dois toques seguidos não compram dois andares. A confirmação mostra medidas, área e saldo depois da compra; parcela, andar e Game Pass aparecem no terreno como um volume 3D. Se o preço mudou depois da confirmação, nada é cobrado. O botão do Game Pass leva à loja premium (cobrança continua desligada). O painel administrativo conta parcelas e andares comprados por dia. Roteiro 0et.
- Construir no celular: categorias em duas colunas altas, busca que não fica mais espremida, dez cores maiores, painel de acabamentos com linhas de 40 px que não cobre o Sair, segurar uma cor salva a remove (antes só o botão direito do mouse) e sem letras de atalho. Títulos com acento deixaram de sair com maiúscula quebrada.
- Revisão da interface: Finanças refeita (quatro indicadores, gráfico das últimas 4 horas com escala e valor ao tocar na barra, resultado por negócio do maior para o menor, movimentações e empréstimo na mesma tela); Minha empresa com cinco indicadores no lugar do texto corrido, quatro abas de altura de toque e o aviso do que falta para abrir só quando falta algo; Fornecedor com contrato, prazo e motorista em botões de 40 px (eram 18) e botões da retirada sem sobreposição. Ícones próprios no menu lateral (UI/Icon), iguais em qualquer aparelho. Todo painel abre com a mesma animação (Modal). Botão dourado sempre com letra escura. Fornecedor fechado não redesenha mais a cada atualização. Roteiro 0if.
- Shopping demonstrativo com faixas de pedestre, lombadas, setas, cancela no pé da rampa, espelho, placas e luz embaixo do segundo piso (24 itens; limite das partes 1 e 2 passou a 1.040).
- Preparação do subsolo: a rota dos carros aceita andar negativo (com teste) e docs/BASEMENT_PLAN.md lista o que falta. Construir abaixo do térreo continua recusado.
- Sinalização de garagem na aba Ruas (9 itens): faixa de pedestre, seta reta e de curva, lombada, cancela que sobe sozinha com carro ou pessoa perto, espelho convexo, placa P, placa de saída e luz de garagem acesa de dia e de noite. Pinturas, lombada e cancela não fecham o caminho dos carros; a cancela também não conta como porta da loja. Roteiro 0rs.
- Rota de reserva a pé (Logic/AccessRoute e AccessService.route): caminho pela planta com portas, escadas e doca, para quando o PathfindingService falhar. Ainda não ligada nos personagens.
- Diagnóstico da empresa avisa quando um andar em uso só tem escada (cadeira de rodas e carrinho de carga não sobem). É só aviso; um elevador com a frente livre resolve.
- Shopping demonstrativo com 40 vagas (antes 36): segundo piso de estacionamento sobre a rua lateral, com 9 vagas, rampa de carro, escada, colunas e guarda-corpo. Item novo na aba Ruas: mureta de garagem (3 células). Fica em 998 itens, dentro do limite combinado para as partes 1 e 2.
- Painel administrativo (Ajustes, Geral, só contas de Config/Admins, só DEV e TESTE): programa prêmios futuros do calendário, eventos, códigos e campanhas, envia prêmios a um jogador mesmo fora do jogo, mostra o registro de cada ação e os números dos últimos 14 dias. O servidor confere e registra cada pedido antes de valer. Diamantes não cabem no calendário nem em eventos. Roteiro 0ad.
- Aba Códigos do painel do presente mostra os presentes de campanha e o histórico de diamantes.
- Eventos sazonais (Config/Events): sete por ano, ligados e desligados pela data, com banner, presente, três missões, produtos em alta, movimento extra dentro do teto da divulgação e enfeites só na praça pública. Roteiro 0ev.
- Códigos oficiais (PromoService): validade, total de resgates contado entre servidores e limite por jogador. Ainda não existe nenhum código criado.
- Diamantes: GemLogic é o único lugar que soma, só com origem compra, administrador, código ou campanha, e guarda histórico em profile.gems. Um teste barra qualquer outro arquivo que mexa no saldo.
- Loja premium em simulação: 11 abas, botão "+" ao lado do dinheiro e dos diamantes, arte 3D dos pacotes, detalhes com área e prévia das expansões, compra em dois toques e comemoração com o dinheiro indo para o saldo. No Modo de teste a compra é simulada e passa pelo mesmo processador de recibos das compras de verdade. Fora dele nada é vendido: Premium.REAL_PURCHASES é false e nenhum produto existe. Quando falta dinheiro, um aviso diz quanto falta e abre a loja se tocado, no máximo a cada 2 minutos. Roteiro 0lj.
- Pacotes fixos de dinheiro com estudo de impacto em docs/CASH_PACKS.md, com a regra oficial do Breno: valores fixos, liberados para qualquer nível, por 99, 190, 290, 490, 790 e 1.490 Robux (ajustáveis). Cobrança desligada.
- Textos das expansões premium corrigidos: laterais (8 parcelas) e fundo (5 parcelas).
- Ajustes refeitos (🔧 ou F1) em três abas. Gráficos: Automático, Econômico, Baixo, Médio, Alto e Ultra, com oito opções trocáveis (distância, produtos, clientes, efeitos, partículas, sombras, decorações, luzes). Som: volume geral e por canal. A escolha fica salva e só muda o que o aparelho mostra; o servidor não a usa em nenhuma conta. Automático mede os quadros por segundo e troca um nível por vez. O medidor 📈 mostra o nível em uso (gfx=). Roteiro 0gx.
- Segmentos sem acesso param de verdade: quarto de hotel, aparelho de academia, fileira de cinema, box da oficina, carro da concessionária, caixa eletrônico, guichê e loja do shopping cercados não recebem gente nova. Quem já estava em atendimento termina, a placa mostra "Sem acesso" e tudo volta sozinho com o caminho aberto. Banco sem nenhum terminal nem guichê deixou de ganhar tarifa.
- Carro sai pela rampa de descida quando a de subida é de mão única, e só anda de ré até a primeira curva.
- Recompensas P2 (painel do presente): botão 🎁 no menu com ponto discreto, abas Diário, Sequência, Eventos e Códigos, calendário do mês com itens em 3D, próximos prêmios e contagem até a virada do dia. Resgate com a caixa abrindo, brilho, item girando e notas voando até o saldo, que agora corre até o valor novo. Construir mostra "Grátis" nos itens ganhos e tem a lista 🎁. O painel nunca abre sozinho. Roteiro 0rw.
- Menu lateral em duas colunas quando a tela é baixa (celular deitado): antes ele cobria o saldo.
- Prévia da interface sem Roblox (tools/ui-preview): monta as telas reais, tira imagens em PC, celular e tablet e lista textos cortados.
- Recompensas P1 (só servidor, sem painel ainda): calendário mensal, sequência de 7 dias, inventário de presentes com colocação grátis, entregas sem taxa e impulso de movimento. Resgate único por dia, datas simuladas só no Modo de teste e nenhum diamante. Valores em Config/Rewards.
- Rampas veiculares e vagas em qualquer andar: 8 rampas na aba Ruas (reta, subida, descida, larga de mão dupla, industrial, curvas de 90° e 180° e helicoidal). O mesmo traçado (Logic/RampPath) desenha a rampa e guia o carro, que sobe de verdade. A laje de cima abre sozinha. Rampa de mão única respeita o sentido: vaga em que o carro entra e não consegue sair fica parada com aviso. Rampa solta entra no Diagnóstico.
- Regra de acesso dos objetos (Logic/Access, Config/AccessNeeds, AccessService): expositor, caixa, estação, depósito, vaga e outros objetos funcionais precisam de espaço de uso e de caminho até a rua. Sem isso param de atender e voltam sozinhos quando o acesso é refeito. ⚠ em cima do objeto e botão com o total de problemas, que abre o Diagnóstico da empresa: lista por tipo, motivo, solução e câmera até o local. Só o andar alterado é recalculado. Balcão sem espaço para o operador, doca e elevador bloqueados só avisam.
- Compra das vagas (perfil v11): cada vaga é um direito permanente comprado pela curva aprovada (Config/ParkingSpots: $1.000 a $14.000.000 na 40ª, depois 10% a mais por vaga, sem limite de quantidade). Guardar, mover e recolocar é grátis; vaga não se vende, não duplica ao desfazer e não é comprada em cópia. O jogador confirma o preço com um segundo toque e o servidor só cobra esse valor. Vagas que já existiam viram direitos sem cobrança e seguem valendo onde estão.
- Ruas e Infraestrutura (parte 1): aba "Ruas" no Construir com 10 pavimentos em 4 tamanhos e propriedades por material (Config/Infra); vaga só sobre asfalto e com 3 blocos de manobra livres, que as vagas podem dividir; vaga sem ligação com a rua pode ser posta e fica inoperante; holograma da vaga com blocos, carro, setas e caminho até a rua (UI/ParkingGuide); Parking.survey dá o estado e o motivo de cada vaga; paredes agora fecham a passagem dos carros; estacionamento do shopping refeito (36 vagas, todas ligadas à avenida)
- Realismo R1: montagem da mercadoria em Build/GoodsBuild (usada pelo jogo e pelos quadros GA-GE de QA, docs/qa/v50-goods); geladeira própria aberta por dentro com 4 prateleiras, porta de vidro clara e puxador.
- Realismo R1 (parte 1): mercadoria física nos expositores (GoodsController + GoodsLayout): uma peça por unidade até a capacidade, nas prateleiras reconhecidas do móvel ou do asset; 11 formas por família (lata, garrafa, caixa de leite, pote, pacote, saco, caixa, vidro, pão, fruta, bola) com cor da marca fictícia; a última unidade some ao vender e volta ao repor; só a até 70 studs da câmera, sem colisão nem sombra. O expositor continua uma peça de construção. Placas de loja com letra até a borda (QA 0bo). Roteiro 0bp.
- Peças do shopping: escada rolante (special stairs, degraus andam no cliente no modo "slide"), 12 placas de loja com nome do segmento no idioma de quem olha (TextKey), luminária de embutir e linear numa camada nova de teto ("ceiling", não ocupa o chão). Robô com olhos e botões maiores e facho no chão (QA 0bm). Roteiro 0bo.
- Modo de teste: botão "Clientes ao mesmo tempo" (12, 20, 30, 40; só no perfil de teste, sai sozinho ao deixar o modo) que abre o medidor de fps (roteiro 0bn). NPCs mais baratos: estados que não usam desligados, corpo sem toque nem raio, caminhos repetidos reaproveitados por 20 s. Plano do shopping demonstrativo em docs/DEMO_MALL_PLAN.md (meta de até 1.350 itens, folga de 150 no limite de 1.500).
- Decorações D19 (305 no total): baú do tesouro, balão de ar quente, estátua de robô, família de pinguins, caminhão de bombeiros, trator antigo, pedalinho de cisne e ampulheta gigante. Proa do barco floreira em ponta com cunhas (QA 0bj). Roteiro 0bm, quadros BW a BZ.
- Sons da Creator Store ligados (Pro Sound Effects, ainda não ouvidos; roteiro 0bl): ambiente de loja, aviso, café, bola de sorvete (começo cortado com Sounds.offset) e laços 3D presos às decorações (água em chafariz, laguinho, vulcão e roda d'água; rangido em roda-gigante, balanços, cavalinho e moinho), só a até 60 studs da câmera.
- Sons: os 24 áudios já escolhidos passam a tocar todos. Motor com tom pela velocidade, freada e bipe de ré na direção; chapa, liquidificador, cafeteria, pipoca, academia, sino do hotel e chave da oficina tocam no lugar do item (aviso fx.sound, 3D, só o dono). Lista curta do que falta em docs/qa/ROTEIRO_ASSETS.md (5a).
- Decorações animadas no cliente (DecorAnimController, tag EmpireSpin com pivô/eixo/modo gravados na peça): roda-gigante e roda d'água giram (cabines de pé), cata-ventos, carrossel, moinho e xícara giram, balanços, balanço de pneu, cavalinho e biruta balançam; só perto da câmera, 30 quadros por segundo. Placa "#EMPIRE" do muro de flores com o texto na placa toda; barco floreira 45% maior. Teste novo: pivô e eixo coerentes em todo item animado.
- Lotes L07 a L12: 5.025 produtos no total (meta de 5.000 da V50).
- Nomes dos produtos em inglês: rótulos de tamanho e sabor traduzidos (Config/SizeLabels; teste barra rótulo em português sem tradução).
- Perfil: cores salvas e pedido de retirada validados antes de salvar.
- Testes de tela 0ao/0ar/0as corrigidos: cinema do Modo de teste em sala fechada e câmera virada para a tela; entardecer com sol baixo e imagem mais quente; lojas do shopping com teto e câmera de frente; Modo de teste monta hotel, concessionária e estação de açaí abastecida; recepcionista, vendedor, bilheteiro e mecânico só podem ser contratados com onde trabalhar. Testes novos: tamanho desligado nunca é vendido, sem hotel a contratação é recusada.
- Conta do Breno como administradora só na TESTE privada (ferramentas 🧪 pelo app). Fora do Studio, as ferramentas exigem o PlaceId da TESTE: um lugar desconhecido (que pode ser a produção sem PlaceId preenchido) não libera nada, e o botão 🧪 só aparece para quem pode usar.
- Decorações D18 (297 no total): pirulitos gigantes, biruta, cadeira gigante, cavalinho de balanço, árvore das lanternas, canhão, locomotiva decorativa, carroça de feno. Lava do vulcão em degraus e barco floreira maior (QA 0bf).
- Decorações D17 (289 no total): colmeias, boliche gigante, balanço de pneu, barco floreira, fonte vulcão, obelisco, bomba de gasolina retrô, iglu.
- Decorações D16 (281 no total): torre do relógio, píer de pesca, lápis gigante, par de flamingos, torre de salva-vidas, castelo de areia, violão gigante, trailer de camping. Sino do teste de força aceso à noite (QA 0bd).
- Decorações D15 (273 no total): barraca de limonada, roda d'água, teste de força, arco de entrada, casa na árvore, cogumelos gigantes, cata-ventos, xícara gigante. X e O do jogo da velha em peças (QA 0bc).
- Decorações D14 (265 no total): veleiro, quiosque de praia, dados gigantes, canteiro de abóboras, biombo de bambu, jogo da velha gigante, miniobservatório, âncora. Binóculo maior e placa da parede de flores legível (QA 0bb).
- Decorações D13 (257 no total): farol, balão de ar quente, roda-gigante, cabana de praia, parede de flores, binóculo de mirante, minilabirinto, espantalho. Correções do QA 0ba: teto da tenda branco (pirâmide de cunhas), granulado aceso da casquinha, coração maior.
- Decorações D12 (249 no total): casinha de brinquedo, tenda de feira, coração para fotos, casquinha gigante, carrinho de milho, ponte de jardim, parklet, circuito canino. Casinha de ferramentas em cores claras e contrastadas (QA 0az).
- Decorações D11 (241 no total): laranjeira em vaso, casinha de ferramentas, estufa, minibiblioteca de rua, asas de neon, pista de patinação, poste de fiação, pebolim. QA 0ay: buracos do painel de fotos visíveis; piscina bem iluminada à noite.
- Decorações D10 (233 no total): árvore de Natal, boneco de neve, forno a lenha, mesa de barril, piscina pequena, jardim de cactos, painel de fotos recortado, triciclo de sorvete. Estátua de leão refeita (sentado, maior, juba volumosa).
- Decorações D9 (225 no total): guarita de segurança, porta de cofre, estátua de leão, tapete vermelho, púlpito de manobrista, caixa d'água em torre, ducha externa, caixa de energia.
- Decorações D8 (217 no total): condensadora de ar, quiosque de bebidas, bicicletário coberto, escada horizontal, muro com mural, bilheteria, carrinho de bagagem, elevador automotivo. QA 0av: números da amarelinha de pé para quem olha da frente.
- Decorações D7 (209 no total): amarelinha, relógio floral, domo de escalada, xadrez gigante, árvore solar, letreiro EMPIRE, rampa de skate, caçamba de lixo.
- Decorações D6 (201 no total): fonte de jatos, banco-balanço, carrossel infantil, telão de LED, sofá de paletes, pingue-pongue, cesta de basquete, cama elástica. QA 0at: guarda-sol do carrinho de café preso e listrado; luzes noturnas mais fortes na moldura para fotos e no food truck.
- Decorações D5 (193 no total): food truck, toldo tensionado, moldura para fotos com a marca, academia ao ar livre, poste com estandartes, carrinho de café, gangorra, estação de conserto de bike. QA 0ap: bandeirinhas maiores e em curva; conjunto bistrô em escala com ombrelone.
- Equipe: mecânico (fica no box da oficina, serviço 1,5× mais rápido; gerente avisa fila sem mecânico).
- Equipe: recepcionista do hotel (+25% check-ins cada), vendedor da concessionária (+15 pontos na chance de fechar, teto 95%) e bilheteiro do cinema (fila 25% mais rápida, quase ninguém desiste de pagar). Opcionais: sem eles tudo segue como antes.
- Personalização no balcão: cardápio das estações de açaí, sorvete e lanches (liga/desliga tamanhos e adicionais; clientes só pedem o que está ligado).
- Leva D3 de decorações (177); placa do outdoor e letreiros brilham à noite; prateleira em postes.
- Cena piloto "loja de esquina ao entardecer" no Modo de teste.
- Porta de doca com lâmina animada e luz de sinal.
- Modo de teste: 7 atalhos de cena (semáforo, shopping, doca, cinema em sessão, picape carregando, geladeiras, esquina ao entardecer); shopping pequeno montado no sandbox.
- Construir: "Selecionar vários" na barra de cima; "Salvar cor" confirma com aviso; conta-gotas usa a cor do catálogo quando o item não tem cor própria.
- Picape chamada aparece na rua em frente à doca.
- Depósito endereçado: etiqueta por rack (corredor/rack, produtos, zonas, caixa aberta); depósito cheio manda a caixa para a área de recebimento da doca.
- Leva D4 de decorações (185): estação de bicicletas, totem de LED, conjunto bistrô, barraca de feira, bebedouro para pets, árvore com grade, parquímetro, bandeirinhas. Outdoor com painel iluminado já no modelo; floreira em degraus com flores em tufos.
- Construir: seleção de vários itens por toque.
- Pincel: conta-gotas e cores salvas.
- Retirada no centro: pedidos maiores que a caçamba em viagens parciais, sem cobrar de novo.
- Leva D2 de decorações (169), outdoor iluminado de frente, foguete maior; picape e van com carroceria auditada sobre o chassi.
## [Não lançado]

### V50 — fila 04, 05, 09, 13, 14 (2026-12-25)

- Correções do Construir (aviso falso de ocupado, câmera que andava sozinha, busca, valor gasto junto do item), candidatos sem repetir a equipe, 8 decorações refeitas e modo de teste com negócios prontos (só DEV/TESTE, não salva).
- Uniformes da equipe por função: peça, cor, boné e crachá com símbolo.
- Shopping: áreas comuns (bancos, lixeiras, plantas, banheiro, totem, água) dão conforto, que aumenta vendas e aluguel dos lojistas; manutenção cobrada por minuto. Banheiros acessíveis novos.
- Semáforos nos cruzamentos da cidade: carros param no vermelho, fazem fila e não se cruzam no meio.
- 8 decorações novas: banca de jornal, floreira, arandela, fonte de parede, planta pendente, potes de doces, quadro de cardápio e foguete de mola.
- Poltrona de massagem e gazebo redesenhados; revisteiro de frente; luzes decorativas (seta de neon, outdoor, ponto de ônibus, churrasqueira) acesas só à noite.
- Motoristas da frota: um veículo que você não está usando busca um produto sozinho no CD, pelo preço de tabela.
- Gôndola larga com 2 seções: dois produtos diferentes na mesma peça.
- Construir: toda recusa diz o motivo (ex.: "Fora do seu território", "Já tem algo nesse lugar").
- Fogueira acende só à noite; bebedouro de coluna redesenhado; identificação da versão no topo da tela.
- Construir: copiar o grupo selecionado (tecla V ou botão Copiar), pagando cada item uma vez.
- Equipe com nome: escolha entre 3 candidatos (iniciante, experiente, veterano), com velocidade e salário diferentes.
- Banco: carro-forte repõe sozinho os terminais com pouco dinheiro ou papel, usando o cofre, com taxa fixa avisada.
- Visitantes com perfis (com lista, só olhando, retirada rápida, habitual); quem sai sem comprar diz o motivo num balão, e o gerente avisa quando vários saem pelo mesmo motivo.
- Tutorial dos primeiros 30 minutos: 9 passos guiados do primeiro item à primeira contratação, reconhece o que você já fez, pode ser pulado e retomado em Ajustes.
- Gerente avisa o gargalo da empresa em linguagem simples (ex.: "2 expositores vazios com 8 caixas no depósito. Falta um repositor."), no máximo a cada 45 s e sem repetir o mesmo aviso por 5 min.
- QA visual v50-a e v50-b (28/12/2026) com prints em docs/qa.
- Relatório do roteiro único (28/12/2026): Studio até 629d94f e app nas revisões 61 e 62, com prints, em docs/qa/RELATORIO_UNICO.md.
- Creator Store, leva 1 (28/12/2026): freezer, caixa eletrônico, porta-palete, palete com caixas, baia de carrinhos, toldo e vaso de planta com modelos gratuitos auditados. O vaso passou a ser usado em Planta e Planta grande; a Árvore em vaso voltou ao modelo próprio.
- Nome oficial **Empire Tycoon Inc.** no jogo e nos documentos. Chaves de dados, IDs e nomes das experiências publicadas não mudam.
- O canto do HUD mostra nome, ambiente e revisão publicada (`rev.` = versão do lugar), para conferir se o TESTE é o mais novo.
- Cliente só paga quando chega ao balcão (o dinheiro não entra antes).
- Caixa aberta: a sobra volta ao depósito como caixa parcial, nunca some.
- Trocar parede por janela/porta direto em cima dela, pagando só a diferença.
- Acabamentos: botão 🎨 no Construir com 23 acabamentos prontos (concreto aparente, tijolo à vista, carvalho, aço escovado, inox, vidro fumê, mármore, porcelanato…), 27 materiais e 32 cores. Vidro fica translúcido.
- Personagem não nasce mais preso na vitrine: procura um lugar livre na calçada.
- Avisos "Repor (E)" somem no modo Construir.
- Estoquista e repositor: a caixa só muda de lugar quando o funcionário chega ao destino. Se o caminho estiver bloqueado ou a caixa sumir no meio (o dono pegou), a tarefa é cancelada sem mover nada (fila 07, cenários A03/A06).
- Cliente só começa a escolher depois que o boneco chega às prateleiras (espera com marca própria, para não soltar a espera do balcão).
- Portas de vidro automáticas nas portas de parede: deslizam quando jogador ou NPC chega perto e não colidem, então nunca prendem ninguém.
- Construir: desfazer/refazer (botões ↶ ↷ e Ctrl+Z / Ctrl+Y) para colocar, mover, pintar e vender; tudo passa pelo servidor com as mesmas regras de preço.
- Construir: arrastar piso preenche um retângulo (até 36 peças por arrasto); paredes continuam em linha.
- **54 módulos estruturais** (fila 14): paredes de concreto, madeira, azulejo, reboco e pedra; meio-fio; janelas alta, basculante, tripla, com vidro alto, em tijolo e madeira; vitrines; porta tripla e porta em tijolo automáticas; vãos sem porta; guarda-corpos de aço e vidro; cercas; pilares quadrado, redondo e de aço; pisos porcelanato, granito, epóxi, grama, emborrachado, deck, calçada e pedra portuguesa. Teste automático conta os módulos.
- Correção de balanceamento: com centenas de SKUs, o cliente sorteava produtos do catálogo inteiro e quase nunca achava (nota despencava). Agora procura o que a loja expõe; 15% procuram algo que falta (Store.WANT_UNSTOCKED_CHANCE). Teste cobre nota média ≥ 3,5 com 2 produtos expostos. Banco atende também com a loja fechada.
- Um painel grande por vez; correções do bloco 5 (estoquista prioriza peças, prazo exato, idioma nas placas, mapa com nomes curtos).
- Academia: alunos visíveis indo e voltando dos aparelhos.
- 17 decorações novas com modelo próprio.
- Gestos dos funcionários (passar item, abastecer, limpar) e poeira com som na entrega da doca.
- Hóspedes do hotel, visitantes do shopping e interessados da concessionária visíveis; caixa eletrônico na fachada sem atravessar a loja.
- Mais 40 decorações com modelo próprio (153 no total).
- 40 decorações novas com modelo próprio (113 no total).
- 20 decorações novas com modelo próprio (73 no total).
- QA bloco 7: espectadores no cinema, alunos no pátio sem atravessar a loja, menu lateral com painel aberto, rótulo Escola no mapa, contador de sons.
- QA bloco 6: NPCs desviam de passagens estreitas e replanejam ao travar, aviso de caminho bloqueado com marca no mundo, peças em falta no letreiro da oficina, peças das ordens ficam no depósito, avisos de interação no idioma de quem olha.
- Funcionários com reserva de destino (sem dois no mesmo expositor ou caixa), prioridade para produto procurado, ronda quando ociosos; brilho na venda e confete ao subir de nível.
- Sons do jogo por chave (Config/Sounds) com reserva embutida, liga e desliga nas Configurações; lista de assets da Creator Store (docs/qa/ROTEIRO_ASSETS.md); painéis sem onHide voltam a fechar (reteste 0g).
- Lote L06: 1.636 SKUs no total.
- Lote L05: 1.277 SKUs no total.
- Correções do QA (bloco 4): estoquista em caminho longo entrega a caixa, céu de entardecer com sol, mapa sem tarjas cobrindo terrenos.
- Correções do QA (blocos 2 e 3): nível da empresa destrava van/rádio/produtos, painéis com rolagem, letreiros da marca, caixa cercado não vende, mapa legível, placa de rua fora do poste.
- Lote L04 (902 SKUs). Correções do teste no Studio: textos pelo lado certo, contraste do totem, sem nome interno no cliente do banco, ícones que o Roblox mostra, entardecer dourado.
- Fila 32: matriz do Apêndice A (docs/qa/APENDICE_A.md) e teste da última unidade disputada.
- Fila 31: teste de carga das lojas e auditoria automática de vazamentos por jogador.
- Fila 30: simulação de economia de longo prazo roda no CI (lucro/h, ritmo de nível, efeito da divulgação).
- Fila 29 (multijogador): auditoria automática de remotes e do código de teste; teste confirma que ninguém mexe no terreno alheio.
- Fila 28 (NPCs): clientes com cabelo, chapéu, bolsa e corpos variados; funcionários com boné do uniforme.
- Fila 28 (ajustes): escolha de idioma pelo jogador, atalhos de teclado e painel de ajustes com a lista de atalhos.
- Fila 24 (trânsito): carros andando nas avenidas, iguais para todos os jogadores, sem custo de rede.
- Fila 27 (objetivos): 12 missões novas de progressão, até o nível 10 e $100 mil de lucro.
- Fila 27 (falência recuperável): empréstimo de emergência do Banco Central com parcelas automáticas que nunca zeram o saldo.
- Fila 27 (finanças): gráfico de entradas e saídas das últimas 4 horas no painel Finanças.
- Fila 25 (iluminação e paisagismo): 7 itens novos de decoração; luminárias e luzes construídas acendem só ao entardecer.
- Fila 25 (divulgação): campanhas de panfletos, rádio e TV com efeito por tempo; outdoor iluminado; letreiros e outdoors somam clientes (com teto).
- Fila 25 (marca): nome da empresa com filtro do Roblox, cor da marca, letreiro e totem com o nome, placa do terreno com a marca.
- Fila 24 (bairros e pontos de interesse): 8 bairros com nome e placas de boas-vindas, hospital, escola, delegacia, bombeiros e mercado municipal, placas de rua, endereço nos prédios públicos e no mapa.
- Fila 23 (contrato com prazo): 12 entregas por +2%, fim automático, multa de rescisão de 10% do restante cobrada uma vez.
- Fila 23 (frota): van de carga e caminhão baú compráveis no painel do fornecedor (mais caixas, mais lentos); trocar de veículo chama o novo na rua; compra cobrada uma vez; botão "Chamar veículo".
- Fila 23 (docas): cada porta de doca extra reduz o tempo de entrega em 15%, até a metade; o aviso do pedido mostra o prazo real.
- Fila 26 (lote L03): 27 famílias novas em papelaria e livros, brinquedos e esporte, farmácia, mercearia e bebidas; 462 SKUs no catálogo (validador sem erros, nenhuma família duplicada).
- Fila 23 (contratos de fornecimento): botão "Contratar" no fornecedor faz o mesmo pedido a cada 10 min com acréscimo de 5%; sem saldo ou espaço o ciclo é pulado sem cobrar e 3 falhas seguidas suspendem o contrato.
- Fila 22 (academia): esteira, bicicleta, banco de supino e armários; lotação pelos armários, entrada paga (diária ou plano), um aluno por aparelho, aparelho sujo até higienizar (faxineiro ou "Higienizar"); relatório "Academia".
- Fila 22 (hotel): quartos de solteiro, duplo e suíte com placa de status; hóspedes reservam o menor quarto livre e limpo, recebem cartão novo e pagam as diárias na entrada; a saída invalida a chave e o quarto fica sujo até o faxineiro ou o dono arrumar; relatório "Hotel".
- Fila 22 (cinema): tela com painel de sessões e fileiras de poltronas; grupos reservam lugares lado a lado (exclusivo), pagam ou deixam expirar, às vezes cancelam antes do início com reembolso; sessão exibe, limpa e abre a próxima; relatório "Cinema".
- Fila 22 (eletrônicos): mesa de demonstração (o aparelho exposto continua na mesa); a venda tira uma unidade lacrada do depósito, com película e capa às vezes; sem lacrado o cliente sai sem o mostruário; relatório "Eletrônicos".
- Fila 22 (joalheria): vitrine de joias iluminada; corrente, pingente, brincos, anel, relógio e estojo; kits presente e relógio reservam todas as peças ou nenhuma, baixam cada uma uma única vez no pagamento e devolvem tudo na desistência; relatório "Joalheria".
- Fila 22 (moda): arara de roupas, estante de calçados e provador; 12 SKUs por modelo e tamanho; clientes com roupa no cesto esperam provador livre, experimentam e levam ou devolvem (a devolvida volta à arara, sem baixa); relatório "Moda".
- Fila 22 (oficina e autopeças): box de serviço com elevador e placa; clientes com carro aceitam orçamento tabelado; peças saem do depósito no aceite (salvas na ordem), sem peça a ordem espera e o box atende outro; cancelar devolve as peças e não cobra; relatório "Oficina". Autopeças também vendem avulsas na prateleira.
- Fila 22 (concessionária): vaga de exposição com carro estilizado e placa; segurar E compra o modelo escolhido (R troca) para o pátio; compradores fictícios comparam dois modelos por orçamento/lugares/carga, reservam (exclusivo), fazem test-drive e compram (uma vez, desconto por desgaste) ou desistem; relatório "Concessionária".
- Fila 22 (sorveteria e lanchonete): freezer de cubas e chapa de lanches reaproveitam as estações de receita; 16 ingredientes no fornecedor (categorias Sorveteria e Lanchonete), 6 itens montados, remoções de ingrediente sem desconto, relatórios por negócio.
- Fila 22 (açaiteria, estação): estação de açaí construível; ingredientes (polpa, creme, copos 300/500/700, granola, banana, leite condensado, paçoca) vendidos pelo fornecedor e guardados na estação em ml/g/copos; clientes pedem copos e a montagem baixa o estoque no pagamento (sem ingrediente, tamanho menor ou "faltou"); relatório próprio "Açaiteria"; repositor abastece a estação; etiqueta mostra quantos copos ainda saem. Correção: etiquetas dos expositores agora atualizam quando o repositor repõe (antes só na venda seguinte).
- Fila 22 (açaiteria, regras): RecipeLogic monta por receita (copo, base em ml, adicionais em g com limite), atômica; última porção disputada monta uma vez e oferece outro tamanho; falta de copo avisada antes de pagar; custo e margem por montagem. Integração com a estação e os clientes vem a seguir.
- Fila 21 (shopping, 1ª parte): MallLogic com contratos de lojistas fictícios (aluguel por área + participação nas vendas, prazo, renomear, encerrar, diretório). Loja de shopping, quiosque e totem "Você está aqui" no catálogo; "Alugar" e "Encerrar contrato" (E) na unidade; letreiro com o nome do lojista; aluguel pago por minuto no relatório Shopping; o dono nunca recebe o faturamento inteiro do lojista.
- Fila 26: lote L02 de SKUs (limpeza, higiene, padaria, pet, frios e mais mercearia): 260 gerados, 280 no total; 4 categorias novas; abas do fornecedor roláveis. Banco: boneco do cliente vai até o caixa eletrônico.
- Fila 20 (banco, 1ª parte): BankLogic com custódia separada do saldo do dono (cofre + terminais + saques confirmando = obrigações), saque em duas fases (cancelar devolve uma vez), terminal sem dinheiro/papel/cheio indica o que ainda funciona. Caixa eletrônico e guichê no catálogo; clientes do banco a cada 12 s com a empresa aberta; só a tarifa ($5 depósito, $3 saque) vira receita do Banco; "Reabastecer (E)" leva $5.000 do cofre ao terminal. Perfil valida shop.bank.
- Fila 19 (restaurante, 1ª parte): faxineiro (🧹, $4/min) que vai até a mesa suja e limpa. fogão industrial (expositor "kitchen") e 4 pratos (segmento Restaurante, relatório próprio). Prato tem preparo 3x maior no balcão; quem compra prato come numa mesa livre (4 lugares) e depois a mesa fica suja com louça e o aviso "Limpar mesa (E)" (segurar 1 s, só o dono). Mesa suja ou cheia: o cliente leva para viagem e dá uma estrela a menos.
- Fila 17: botão 🌇 Entardecer no painel de teste (cena piloto com as luzes acesas). Medidor de desempenho no painel de teste (📊: FPS, tempo de quadro mediano e p95, memória, rede, peças e bonecos; "Registrar" imprime [Perf] no console). Teste de orçamento: supermercado demo com 587 peças (limite 1.200).
- Reteste v50-a/v50-b: elevador com animação estável (posição de descanso guardada com chave forte), visitante usa o elevador do território e entra na fila da cabine do dono, jogador sobe junto com a cabine, aviso de desembarque ao pôr objeto na frente; cliente com parede no caminho desiste (sem compra nem pagamento através da parede); painel de acabamentos montado no idioma do jogador; aviso de posição quebra linha; botão Largar caixa some no Construir; ícone de Vender 💰; Finanças nomeia cada movimentação; compra de produto da cafeteria conta como despesa da Cafeteria.
- Salvamento: ao desligar o servidor, o BindToClose espera também os saves de saída já em andamento (antes fechava no meio e perdia o que veio depois do último autosave). Teste de integração com DataStore lento reproduz e cobre o caso. Prazo no Studio subiu de 3 para 10 s.
- Lotes de SKUs (Config/ProductLots): 144 SKUs novos por família × tamanho × marca fictícia (160 no total), nomes gerados em pt/en e validador de lote nos testes. Fornecedor com busca, abas de categoria e cartões criados sob demanda; estado só manda preço do que o negócio tem.
- Elevador com cabine e fila (ElevatorLogic): espera a vez, embarca na parada, leva até o andar e solta quem saiu de perto; recusa destino com desembarque bloqueado ou sem piso; portas, cabine e mostrador animados; holograma de desembarque no modo construção.
- Andares: clientes e funcionários só usam expositores de andares com escada até eles (o elevador é só do jogador).
- Painel financeiro mostra uma linha por negócio (Varejo, Cafeteria) quando há mais de um.
- Correções do QA v50-a:
  - Desfazer uma troca (janela no lugar de paredes) recoloca as paredes antigas e devolve só a diferença paga.
  - Desfazer uma venda devolve a peça pelo mesmo valor recebido (RestoreItem), sem perda nem ganho; duas vezes não cobra duas vezes.
  - Venda só no balcão: se o cliente não chega a 5 studs do caixa (caminho bloqueado ou 20 s), ele desiste sem pagar e as unidades voltam ao expositor.
  - Avisos "Repor (E)" e etiquetas dos expositores/porta-paletes voltam quando a peça chega pelo streaming.
  - Botões Desfazer/Refazer e Fechar com texto (os ícones viravam quadrado); ícone de Circulação trocado; painel de acabamentos e busca no idioma do jogador; só 2 fileiras de cores no detalhe (o resto no 🎨); "Largar caixa" encolhe o texto em vez de estourar.
- **Cafeteria junto do varejo** (fila 18, primeira combinação): máquina de café e vitrine de salgados no Construir; espresso, cappuccino, pão de queijo e croissant no fornecedor. O cliente paga tudo uma vez no mesmo balcão; o faturamento entra no mesmo saldo, mas o relatório separa varejo (minimarket) e cafeteria (cafe). Café preparado na hora deixa o atendimento 2 s mais longo por dose.
- Produto fixo por expositor (Minha empresa → Expositores → "Produto: …"): o repositor só traz o produto escolhido, e a mão recusa outro. "Livre" volta ao automático (fila 16, contrato por equipamento).
- Favoritos no catálogo: ☆ em cada cartão, ★ ao lado da busca mostra só os favoritos (salvos no perfil, até 40).
- Busca no catálogo do Construir (nome em português ou inglês, sem acento).
- Setas não mexem a câmera enquanto há um grupo selecionado.
- Pintura por canal: no painel 🎨, "Pintar: só detalhes" muda pés, molduras e bases sem mexer no corpo (cenário A11). Desfazer volta a cor anterior de verdade (as peças guardam C/M/A).
- Hologramas do Construir com rótulo (Cliente, Fila, Operador, Recebimento, Vaga) e aviso específico, por exemplo "O operador ficou sem passagem. Gire com R ou deixe uma célula livre."
- Construir → Mover: Shift+clique ou Shift+arrastar seleciona várias peças; setas (ou botões no celular) movem o grupo inteiro. O servidor valida tudo antes: ou o grupo vai junto, ou nada muda (MoveItems).
- Construir: segurar e arrastar com Pintar ou Vender age em várias peças seguidas (dá para desfazer).
- Funcionários NPC carregando caixa seguram com os dois braços.

- TESTE: acesso por asfalto, vagas de clientes, carros da biblioteca, caminhada R15, saldo e venda animados, som de caixa, etiquetas e seis decorações.

### Corrigido — QA do TESTE: navegação, funcionários e preço de servidor (2026-12-21)

- Fornecedor no HUD e destino do pátio de carga ao chamar a picape ou marcar o fornecedor.
- Tabela de preços somente para consulta; o servidor ignora ajustes legados e rejeita alterações do cliente.
- Funcionários nascem separados na calçada, sem colisão entre NPCs, caminham até áreas de uso e não reiniciam uma viagem enquanto outra está em andamento. QA visual no Roblox pendente.
- Planejada a revisão de expositores multi-SKU, mercadorias visíveis, uniformes, animações e identidade visual.

### Adicionado — Picape e carga física (V0.3b) (2026-12-21)

- **Picape** (12 caixas): botão "🛻 Chamar picape" no painel do fornecedor; ela aparece na rua em frente ao terreno. Só o dono dirige (teclado, controle ou analógico do celular); outros jogadores são tirados do banco.
- **Pátio amarelo do centro de distribuição**: aviso "Comprar carga" abre o painel no modo 🛻 Picape, com **preço de tabela** (sem os +15% da entrega). O servidor confere picape e jogador no pátio, caçamba, espaço no depósito e caixa da loja.
- **Descarga na doca**: aviso "Descarregar" na caçamba (ou botão no painel) com a picape perto de uma doca da loja; as caixas entram no estoque (o que couber), uma vez só. Caixas visíveis na caçamba.
- Carga salva no perfil (**perfil v9**, `shop.cargo`): sair do jogo não perde mercadoria paga. Carga na picape reserva espaço no depósito também para pedidos do fornecedor.
- Painel do fornecedor: alternar Entrega/Picape, linha "Na picape: X/12".

### Adicionado — Missões de introdução (2026-12-21)

- 9 missões em sequência, do primeiro pedido até nota ★4,5 (recompensas de $250 a $5.000 na carteira), mostradas embaixo no centro da tela com progresso. Pagas com id estável por missão (nunca duas vezes). Perfil v8.
- iPhone: painéis da loja e do fornecedor respeitam a barra do Roblox (título não fica mais atrás dela).

### Corrigido — QA da loja (5f68593) (2026-12-21)

- Custo por minuto parava de ser cobrado: o laço da loja passou a usar o tempo real decorrido (no Studio uma volta podia levar bem mais de 1 s), então custos e clientes seguem o relógio; aviso se uma volta demorar mais de 0,5 s; erro numa loja não derruba o laço.
- Avisos (pedido recusado, sem caixa, depósito cheio) ficavam escondidos atrás do painel aberto: agora ficam numa camada acima de tudo.
- Celular: painéis da loja e do fornecedor com letra maior (escala mínima 0,8) e tamanho ajustado à tela; o minimapa some enquanto um painel está aberto.

### Adicionado — Preços, nível da loja e demo abastecida (2026-12-21)

- **Preço por produto** (aba Preços em 🏪): −20% a +40% em passos de 5%. Preço alto reduz a chance de compra e a nota; desconto traz mais clientes.
- **Nível da loja** com XP por venda (100·n^1,6 por nível); cada nível dá +5% de clientes; aviso ao subir.
- **Perfil v7** (preços, XP e nível).
- **Custos de funcionamento:** com a loja aberta, a cada minuto saem do caixa da loja $4 + $1 por expositor (IPTU, energia, manutenção); sem caixa, a loja fecha com aviso. Mostrado no painel.
- **Hortifrúti estraga:** banana, maçã e tomate expostos perdem 10% a cada 10 minutos.
- Botão de teste "Montar e abastecer supermercado demo": monta a loja e faz pedidos reais de 6 produtos, entrega e repõe, para jogar na hora.

### Adicionado — Loja funcionando: prateleiras, clientes, vendas e lucro (2026-12-21)

- **🏪 Minha loja** (novo botão do menu; o fornecedor 🚚 virou atalho dentro dele): abrir/fechar, o que falta para abrir (porta, caixa, produto exposto), nota ★, clientes agora e fila, chegadas por minuto, vendas, unidades, desistências, faturamento, despesas, lucro e caixa da loja; lista dos expositores com produto e unidades.
- **Expositores:** prateleira (48 un.), prateleira larga (96), mesa expositora (40) e geladeira (60, bebidas e congelados). Repor pelo toque (prompt "Repor" em cada expositor, com etiqueta de produto e unidades) ou "Repor tudo"; caixas inteiras saem do depósito.
- **Clientes (NPCs):** chegam conforme a variedade exposta e a nota, entram pela porta, pegam produtos, fazem fila no caixa (5 por caixa), pagam e avaliam (1 a 5 estrelas). Sem o que queriam, fila longa ou sem caixa: desistem e dão nota baixa. Até 12 clientes por loja. Bonecos R15 andam com pathfinding; a regra roda no servidor sem depender deles.
- **Venda real:** cada pagamento vira faturamento no caixa da loja (livro-caixa); as unidades só saem da prateleira no pagamento, então servidor caindo ou dono saindo nunca some com mercadoria. Lucro = faturamento − despesas.
- **Perfil v6** (prateleiras, loja aberta, nota, estatísticas). Expositor vendido devolve as caixas inteiras ao depósito.
- Testes: `ShopLogicSpec` (11) e 7 verificações novas na integração (repor, abrir, 400 s de clientes, unidades vendidas = unidades que saíram, faturamento = unidades × preço, nota).

### Adicionado — V0.3a: mercadorias e centro de distribuição (2026-12-21)

- **12 mercadorias** em 4 categorias (`Config/Products.luau`), vendidas em caixas com unidades fixas e preço tabelado (margem ~30% no preço de referência).
- **Pedido ao centro de distribuição** pelo botão 🚚 Fornecedor: entrega do fornecedor (+15%) chega à doca em 5 minutos. Exige doca de carga e porta-paletes/paletes com espaço; lotes a caminho reservam espaço; no máximo 8 lotes.
- **Caixa da loja separado da carteira** (`business:minimarket`): aporte (+$1.000 / +$10.000) e retirada no painel; pedidos são despesa da loja.
- **Estoque físico:** a mercadoria só entra no depósito quando o lote chega (uma vez só, `StockLogic.deliverDue`), inclusive se chegou enquanto o jogador estava fora; as caixas aparecem nos porta-paletes e paletes.
- **Perfil v5** (migração só acrescenta `shop` e o caixa do minimercado). Botão de teste "Entregar pedidos agora".
- Rótulo "Ambiente" com fundo escuro, legível sobre qualquer cenário.
- Testes: `StockLogicSpec` (13), migração v4 → v5, e 11 verificações novas na integração do servidor (pedido sem caixa, valores forjados, depósito cheio, entrega única, visual, aporte e retirada).

### V0.2 fechada e TESTE privado (2026-12-21)

- **Correções do QA r2 (176f4e2):** a trava de sessão não expulsa mais o jogador ao parar e dar Play de novo no Studio; botões de teste recolhidos num botão 🧪 ao lado do saldo (não cobrem mais "Meu território"); ferramentas do Construir presas no alto e em 2 colunas no celular (acima do catálogo e longe do botão do Roblox); botão Sair fixo no painel do Expandir; guarda-corpo em todas as bordas abertas do mezanino do supermercado demo (212 itens); janelas com pilares maciços nas pontas (sem fresta no canto); nomes na borda do mapa em duas linhas sem corte; avisos longos ficam mais tempo na tela.
- **Publicação em TESTE:** o workflow automático agora publica só a partir da branch `test` (versões aprovadas), nunca do `main`.
- **Continuidade:** `docs/HANDOFF.md` (como assumir o projeto), `docs/KNOWN_ISSUES.md` e `docs/V0.3_PLAN.md` (primeira operação comercial).

### Mudado — Revisão arquitetônica: frente para a rua, escala, paredes, logística (2026-12-20)

- **Território com frente para a rua:** coordenadas locais por território (`City.localToWorld`/`worldToLocal`/`yaw`); a parcela inicial é a do meio da frente, ligada à rua; 11 parcelas por $ crescem para os lados e fundos; 13 premium nas laterais (Expansão I) e no fundo (Expansão II), nunca na frente do meio.
- **Perfil v4:** migração recomeça o território na frente e devolve à carteira todo o $ gasto em parcelas e itens da V0.2 (preços congelados na migração); andares continuam; passes são reentregues.
- **Padrão dimensional** (`Config/Dimensions.luau`, `docs/DIMENSIONS.md`) com o personagem como régua; balcões, mesas, prateleiras, geladeiras, portas, janelas e escadas ajustados.
- **Paredes nas bordas das células** (camada `edge`): cantos fecham sem fresta, móveis encostam na parede na mesma célula, porta dupla de 2 células.
- **Escadas** 2×4 células, 16 degraus de 0,75, rampa invisível para subir andando, corrimão (opção sem corrimão e de madeira).
- **Logística (infraestrutura):** categoria nova com doca de carga, vaga de estacionamento, porta-paletes e palete; GDD/ROADMAP com o fluxo centro de distribuição → transporte → doca → estoque → prateleiras.
- **Supermercado de demonstração (DEV/TESTE):** botão de teste monta 191 peças (estacionamento, fachada de vidro, caixas, gôndolas, geladeiras, depósito, doca lateral, escada e mezanino com escritório); validado por teste de unidade e pela integração.
- **Expandir:** rótulos deitados em cada parcela (não se amontoam mais).

### Corrigido — QA do PC (commit 3cb98e9)

- Modelos importados deitados/achatados: encaixe por caixa alinhada ao mundo (`ItemModel.worldBounds`/`fitAsset`), escala pela altura do padrão dimensional; geladeiras viram conjunto 3×1.
- Carros estacionados não apareciam (condição nunca verdadeira); carros perdem eventos, sons, prompts e restrições, e os bancos ficam desativados.
- Miniaturas enquadram pela caixa alinhada ao mundo.
- Grade com linhas escuras (aparece no térreo claro); arrastar preenche todas as células entre um quadro e outro; limite do PlaceItem 40 + 20/s.
- Celular: joystick e pulo somem nos modos de edição, escala mínima maior no toque, minimapa sobe para o topo, botões de teste saem de cima do joystick.
- Mapa aberto esconde HUD e lista de jogadores; diamantes sem corte; placa do território com postes laterais; névoa mais leve de dia e escura à noite.

### Mudado — Revisão R1: construção, HUD e catálogo (2026-12-20)

- Modo Construir refeito no padrão "tycoon de loja": barra do topo (modo, andar, saldo, itens, Sair), trilho de ferramentas com atalhos (Colocar 1, Mover M, Girar R, Duplicar F, Pintar C, Vender X), seletor de andar à direita e painel de baixo com abas por categoria, cartões com miniatura 3D, nome e preço, e detalhe do item (miniatura, descrição, tamanho, preço, cores e material).
- Ferramenta **Mover** (validada no servidor, grátis, mantém cor/material) e **Duplicar** (copia item, giro, cor e material).
- Grade visível nas parcelas compradas, no andar atual; andares acima do atual ficam quase invisíveis durante a edição.
- Pisos e paredes: segurar e arrastar coloca vários.
- HUD novo: saldo e diamantes em destaque, menu em trilho de ícones à esquerda (some nos modos de edição), minimapa no canto de baixo à direita; toda a interface escala com a tela (UIScale) para celular e monitor.
- Catálogo com 6 categorias (Pisos, Paredes, Escadas, Loja, Móveis, Decoração), 30 itens, todos com descrição em PT/EN. Prateleira, gôndola, balcão, caixa e geladeira usam os modelos auditados da Creator Store (com o desenho próprio como reserva).
- Iluminação Future, atmosfera, bloom, correção de cor e raios de sol (default.project.json).
- Cidade usa os assets auditados: casas A/B/C nos bairros, bancos e arbustos na praça, arbustos e pedras nos bosques, ~38 carros estacionados nas ruas (procedural continua como reserva).
- Testes: mover (unidade + 8 verificações novas na integração do servidor), toda peça ≤ 2048 studs, placas frente e verso, descrição obrigatória para todo item.

### Adicionado — primeiro pacote de assets (2026-12-20)

- 13 modelos auditados da Creator Store em `assets/` (2 árvores, arbusto, pedra, poste, banco, casa C, 3 carros, prateleira, balcão, geladeira), registrados em `Config/Assets.luau`. 14 scripts removidos do carro A. Casas A e B: trocados os candidatos pesados por Small House (167 peças) e Low Poly House 1 (276 peças); pacote completo com 15 modelos.
- `AssetLibrary.place` volta ao modelo procedural se o ambiente não suportar `GetBoundingBox`/`ScaleTo` (testes no Lune).

### Corrigido — V0.2 hotfix após teste no Studio (2026-12-20)

- Câmera do modo Construir/Expandir travava esperando o `PlayerModule` para sempre; agora não espera, congela o personagem durante a edição e devolve a câmera ao personagem ao sair.
- Mapa completo abria como painel escuro vazio (camadas da interface); todas as telas usam `ZIndexBehavior.Sibling`.
- Símbolos que a fonte não tem (⟳, ✕) apareciam como quadrados.
- Itens da construção agora têm miniatura 3D, nome e preço em cartões.
- Lista de jogadores mostra o dinheiro ("$") e some nos modos de edição.
- Chão da cidade dividido em ladrilhos: peças acima de 2048 studs eram cortadas pelo Roblox (teste novo garante o limite).
- Placas com texto dos dois lados e reescritas quando o texto chega depois pelo streaming.

### Adicionado — V0.2: Empire City, território por parcelas e construção (2026-12-20)

- Empire City orgânica em código: ruas curvas com nomes, calçadas, faixas, obras nas pontas para expansão, montanhas e colinas no Terrain, praça central, prefeitura, banco, loja, garagem, posto, centro de distribuição, parque, bairros residenciais, postes que acendem à noite e ciclo de dia e noite.
- 10 territórios de 400 × 400 studs com endereço, placa localizada e acesso pela rua.
- Território em 5 × 5 parcelas de 80 studs: centro grátis, 8 parcelas por $ (vizinhas, preço crescente), 16 premium por dois Game Passes; até 10 andares (2–7 por $, 8–10 por Game Pass).
- Construção em grade validada no servidor: 20 itens (pisos, lajes 4×4, paredes, janelas, portas, escadas, elevador, móveis, decoração), girar, vender (50%, ou 100% em 60 s), pintar com 16 cores e 12 materiais.
- Interface: modo Construir com câmera livre (PC e celular), modo Expandir, HUD novo, últimas movimentações nas Finanças, minimapa, mapa completo com donos e destino, seletor de andar do elevador.
- Moeda "$" com formato brasileiro ($1.986.324,00) e inglês ($1,986,324.00).
- Perfil versão 3 com migração automática (terrenos da V0.1 viram território).
- Biblioteca de assets: pasta `assets/` no Rojo, registro com origem e licença, teste que recusa scripts, guia `docs/ASSETS.md` com script de importação auditada.
- `StreamingEnabled` ligado; o território do jogador fica sempre carregado para ele.
- Testes: especificações de território, construção, catálogo, cidade e desempenho (10 territórios cheios); integração do servidor reescrita (66 verificações).

### Removido — V0.2

- Terrenos pequenos da V0.1 (escrituras, `PlotService`, reivindicação por placa).

### Alterado — monetização e lotação (2026-12-20)

- Monetização passa a ser comercial: Game Passes, Developer Products e assinatura com vantagens econômicas, multiplicadores somados por categoria com teto, painel de multiplicadores ativos, catálogo admin e métricas de conversão (GDD e ROADMAP; código a partir da V0.3).
- Limite inicial de 10 jogadores por servidor (`GameConfig.MAX_PLAYERS`), com teste que garante terrenos livres de sobra.

### Adicionado — V0.1: primeira versão jogável (2026-12-20)

- Cidade original 3x3: ruas com faixas, calçadas, postes, árvores, praça central com fonte, bancos e totem EMPIRE INC.
- 32 terrenos em 4 bairros (Centro, Comercial, Residencial, Industrial) com placas localizadas em PT/EN.
- Reivindicação de terreno validada no servidor (distância, limite, ocupação, saldo); primeiro terreno grátis.
- Escrituras salvas no perfil e materializadas em qualquer servidor; o jogador nasce na frente do próprio terreno.
- Botão "Meu terreno", painel de Finanças (patrimônio pessoal, caixa das empresas, faturamento, despesas, lucro) e avisos na tela.
- Tutorial de introdução com seta dourada até o terreno livre mais próximo.
- Perfil versão 2 com migração automática da versão 1.
- Teste de integração do servidor (`tests/integration/ServerSmoke.luau`) rodando os serviços reais com dois servidores simulados; incluído no CI.
- Publicação na experiência de TESTE (`scripts/publish-test.ps1` e workflow do GitHub), que nunca publica na produção.
- ROADMAP com versões V0.1 a V1.0, economia central, progressão de longo prazo e referências de mecânica.

### Adicionado — Etapa 0: base técnica (2026-12-20)

- Projeto Rojo com estrutura `shared` / `server` / `client` e inicialização de serviços em ordem fixa.
- Ferramentas com versões fixas em `rokit.toml` (Rojo 7.8.1, Selene 0.33.0, StyLua 2.7.0, Lune 0.11.2, Wally 0.3.2).
- `DataService` com trava de sessão, autosave escalonado, salvamento na saída e no desligamento, migrações de esquema, backup diário e recusa de perfis inválidos.
- Livro-caixa (`Ledger`) com contas separadas: patrimônio pessoal e caixa de cada empresa, faturamento, despesas, lucro calculado, auditoria e ids de transação únicos.
- `ReceiptProcessor`: compras com Robux entregues uma única vez, com livro permanente de compras.
- `SecurityService` com validação de argumentos e limite de taxa por remote; catálogo único de RemoteEvents.
- Ambientes dev / teste / produção com prefixo nos DataStores; Studio nunca usa produção; ferramentas de teste desligadas em produção.
- Textos em português e inglês com teste de cobertura das duas línguas.
- HUD mínima (patrimônio, diamantes, ambiente e botão de teste).
- 49 testes automáticos com Lune; CI no GitHub (formatação, lint, testes e build).
- Configuração automática no Windows (`setup.cmd`, `scripts/*.ps1`) e guia em `docs/SETUP_WINDOWS.md`.
- Documentação: `GDD.md`, `ROADMAP.md`, `STATUS.md`, `AGENTS.md`.
