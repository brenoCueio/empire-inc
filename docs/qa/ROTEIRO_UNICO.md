# Roteiro único de QA no Studio / app (TESTE)

Este é o roteiro vivo: a versão mais nova fica na branch `test`. Os itens estão
em ordem de importância. Os roteiros antigos (v50-a … v50-e) continuam valendo
como detalhe, mas o PC segue este arquivo.

Ambiente: experiência privada Empire Tycoon Inc. [TESTE] (place 79122430274799).
Antes de começar, anote a revisão mostrada no HUD (rev.) e o commit da branch `test`.
Relatório: docs/qa/RELATORIO_UNICO.md, com OK / FALHA / ressalva e print por passo.
Saldo: use o código BRENODINHEIROTESTE (só a conta do Breno, +$100.000 por resgate).

## 1. Cena da loja de esquina ao entardecer (prioridade máxima)

0ca. Cenas da rampa (Studio ou TESTE, Modo de teste com o shopping; uns 2 minutos; só cliques, ninguém dirige). Fazer ANTES do 0cr e do 0rv 3.
  1. Botão de teste > "Cena: picape na rampa". O jogador vai para o volante e a picape sobe, para em cima e desce de ré sozinha (uns 12 s), com a câmera ao lado. No fim aparece "Rampa: passou" ou "Rampa: FALHOU" com o motivo, e o log escreve uma linha "[Rampa] pickup: ...". Copiar a linha e tirar um print no meio da subida.
  2. "Cena: caminhão na rampa": esperado "passou, o caminhão parou na barra". Copiar a linha e tirar um print do caminhão na barra.
  3. "Cena: carro de cliente na rampa": o carro vem da rua, sobe, estaciona em cima, espera 4 s e volta. Conferir: cancela abre, o carro inclina, não atravessa a laje nem flutua. Print na rampa e em cima.
  Se 1 e 2 passarem, do 0cr só falta dirigir com o teclado em volta do quarteirão (passo 2).

0cb. Carro de cliente na rampa, de novo (Modo de teste, botão da cena 12; 2 minutos). Na TESTE c4b61f1 nenhum carro apareceu. Agora copie do log todas as linhas "[Rampa] car" (servidor) e "[Cena]" (F9, aba do cliente). Certo: "saiu da rua", uns 40 s depois o carro em cima, e "ok subiu 13.0 de 13.0, voltou a 0.0" quando ele volta.

0dt. Drive-thru (Modo de teste, montar o shopping de novo; uns 5 minutos; dá para fazer junto com 0ps e 0ep).
  1. Parcela da frente, bem à direita, depois do posto: pista em volta completa, totem vermelho com cardápio aceso e duas janelas com toldo listrado. Um atendente de vermelho atrás da janela com o saquinho na placa. Print de cima.
  2. Seguir um carro: entra pela rua, para em frente ao totem uns 6 segundos, para na janela da moeda, para na janela do saquinho e sai pela pista até a rua. Não atravessa peça nem outro carro. Print no totem.
  2b. A sacola (refeita depois da 3c8d10b, em que passava rápido demais): ficar parado de frente para a segunda janela, entre ela e a rua, a uns 15 studs. Quando o carro sai da janela da moeda, uma sacola parda com faixa vermelha aparece no balcão, fica ali uns 5 segundos ou mais, vai até o vidro do carro, para um instante e some. Tirar prints seguidos desde que o carro sai da janela da moeda, sem intervalo de 3 segundos.
  3. Com vários carros, eles esperam um atrás do outro antes do totem.
  4. Chegar no totem: aviso "Ver drive-thru". O painel diz "Aberto e recebendo carros", o cardápio e as vendas. Tocar em "Parar de receber carros" e depois em "Voltar a receber carros".
  5. No Construir, tirar um trecho da pista depois das janelas: o painel diz que os carros não voltam à rua, e nenhum carro novo entra. Desfazer.
  6. Finanças: no extrato aparece "Venda do drive-thru".

0pe. Etanol e diesel (Modo de teste, montar o shopping de novo; uns 3 minutos; junto com 0ps).
  1. Atrás das baias, três tanques brancos: faixa vermelha (gasolina), verde (etanol) e azul (diesel). Print.
  2. "Ver posto": três abas em cima. Trocar de aba muda o tanque, o preço e os três botões de compra. Print de uma aba.
  3. Esperar uns 5 minutos: Finanças mostra "Venda de etanol" e "Venda de diesel".
  4. Na aba Diesel, comprar 250 L: o aviso diz o combustível e o caminhão-tanque vem.

0pg. Gerente do posto e óleo (Modo de teste, montar o shopping de novo; uns 5 minutos; junto com 0pv).
  1. Ao lado do tanque da gasolina, o gerente de camisa vermelha com prancheta no crachá. Ele fica fora da rua e não está dentro de outra peça. Print.
  2. O gerente só compra abaixo de 35% (350 de 1.000 L): com 843 L, não comprar era o certo. O shopping novo agora começa com 400 L de gasolina, então ele compra depois de uns 3 carros, em cerca de 3 minutos. Aviso "Gerente do posto: ... L comprados" e o caminhão-tanque chega. Print do aviso.
  3. "Ver posto": a linha "Óleo" aparece depois da primeira venda (até uns 8 minutos). O painel inteiro cabe na tela.
  4. Empresa, Equipe: demitir o gerente. O tanque baixa e ninguém compra. Isso também permite refazer a compra à mão do 0ps.

0pv. Aspirador e conveniência (Modo de teste, montar o shopping de novo; loja aberta; uns 5 minutos; junto com 0ps).
  1. Ao lado do carregador branco, uma baia com o aspirador laranja no fundo. O motorista desce, a mangueira liga no carro e o visor mostra $10. Print.
  2. Atrás do posto, placa verde e branca com copo e sacola. Print.
  3. Ficar olhando as bombas: cerca de 1 em cada 3 carros, depois de pagar, vai da baia para uma vaga em vez de ir embora (no shopping ele encosta na calçada entre as duas entradas e volta para dentro). Ele não atravessa outras peças e não gira no lugar. O motorista desce e entra na loja. Print do trajeto.
  4. "Ver posto": a linha "Conveniência" conta os motoristas, e o painel inteiro cabe na tela.
  5. O drive-thru continua andando: a baia nova fica ao lado da pista dele.

0px. Posto, segunda parte (Modo de teste, montar o shopping de novo; uns 5 minutos; junto com 0ps e 0dt).
  1. Sobre as duas baias de gasolina, cobertura vermelha e branca com dois pilares no fundo; atrás, totem escuro com três preços legíveis. Os pilares não atravessam carro nem bomba. Print de dia e, se der, à noite com a cobertura acesa.
  2. Frentista de macacão vermelho: quando um carro para, ele vai até lá e abastece. Nenhum motorista desce na gasolina. Ele não fica preso nem parado na frente do carro. Print.
  3. Mais à direita, na mesma rua: uma baia com carregador branco. O motorista desce, o cabo liga no carro e o visor conta kWh.
  4. No canto direito, a lavagem azul: o carro para dentro do arco, as escovas giram e cai água por uns 18 segundos. A escova não atravessa o carro. Print durante a lavagem.
  5. "Ver posto" no totem ou na lavagem: o painel mostra recarga, lavagem e "20% mais carros" ou perto disso.
  6. Construir, Ruas, "Posto e drive-thru": as peças aparecem juntas. Comprar um calibrador e encostar numa baia nova ligada à rua: o carro para e paga $6.

0ps. Posto de combustível (Modo de teste com o shopping; uns 5 minutos; dá para fazer junto com o 0ep).
  1. Canto da frente do terreno, à direita: duas baias cinza com faixa amarela, uma bomba vermelha no fundo de cada uma e o tanque branco atrás. Print.
  2. Esperar um carro: entra pela rua da frente, para dentro da baia sem atravessar a bomba. O frentista vai até o carro (sem frentista, o motorista desce), a mangueira liga a bomba ao carro e o visor sobe litros e valor. Depois a mangueira some e o carro sai de ré. Print durante o abastecimento, de perto.
  3. Chegar na bomba: aviso "Ver posto". O painel mostra tanque, baias 4 de 4 (duas de gasolina, recarga e lavagem), preço e as três compras. Com o tanque quase cheio, comprar 1.000 L deve avisar que não cabe.
  4. Depois de vender mais de 250 L (uns 6 minutos), comprar 250 L. Em 2 minutos o caminhão-tanque vermelho e branco entra, para perto das baias, espera e sai de ré. O aviso diz quantos litros chegaram. Print do caminhão.
  5. Finanças mostra "Posto de combustível" com receita e despesa.
  6. No Construir, tirar a bomba de uma baia: o painel passa a mostrar 3 de 4.

0ep. Estacionamento pago (Modo de teste com o shopping e clientes em 60 ou mais; uns 3 minutos; só cliques, pode ser durante outro teste).
  1. Totem azul com "P" no corredor de pedestres, entre as vagas e a porta. Chegar perto: aviso "Configurar". Abrir: tarifa, vagas, três opções e a escolhida em azul. Tocar em "Todos pagam": o botão muda e aparece o aviso do movimento.
  2. Ver um cliente sair, parar na frente do totem e voltar ao carro. Ninguém fica preso ali.
  3. Depois de 3 minutos, Finanças mostra "Estacionamento" com receita, e o painel do totem conta os carros.
  3b. Refazer 2 e 3: em bff8b9c nenhum carro de cliente aparecia, por defeito já corrigido. Carros devem entrar pela rua e estacionar em menos de 1 minuto, e o painel mostra "Estacionados agora". Anotar o fps com 100 clientes, porque as medidas de 2027-01-02 foram feitas sem nenhum carro.
  4. Tirar a cancela no Construir e escolher "Todos pagam" de novo: o painel diz que falta a cancela.

0rv. Rampas, vagas no 2º piso e Diagnóstico (Studio, Play, Modo de teste com o shopping montado; precisa de tela; uns 10 minutos). Tirar um print por passo.
  1. Quadros das 8 rampas, pelo script de quadros:
    { "RA", false, { "ramp_straight", "ramp_up", "ramp_down", "ramp_wide" } },
    { "RB", false, { "ramp_truck", "ramp_curve_90", "ramp_curve_180", "ramp_helix" } },
    { "RC", false, { "parking_parapet", "parking_spot" } },
  Conferir: pista contínua, sem degrau nem buraco nas emendas; guarda-corpo dos dois lados; setas no sentido certo na subida e na descida.
  2. Shopping, lateral esquerda: segundo piso com 9 vagas sobre a rua lateral, colunas, mureta e guarda-corpo em toda beirada, escada ao lado da rampa. O caminhão ainda passa por baixo até a doca.
  3. Abrir a loja com 40 clientes e esperar um carro subir. Conferir: sobe pela rampa sem atravessar a laje nem flutuar, entra na vaga de cima, o cliente desce a pé (escada ou rampa) e volta ao mesmo carro, e o carro desce de novo. Se nenhum subir em 5 minutos, tirar as vagas da frente no Construir.
  4. Mão única: num canto vazio, montar ramp_up e ramp_down lado a lado com asfalto e uma vaga em cima. O carro sobe por uma e desce pela outra, e só anda de ré até sair da vaga. Tirar a ramp_down: a vaga fica com ⚠ "O veículo não consegue sair desta vaga."
  5. Diagnóstico: fechar um caixa com paredes. Em até 2 s aparece ⚠ em cima dele e o botão de problemas à direita. Abrir o painel, tocar no problema: a câmera vai até o caixa, com o espaço de uso em amarelo e o obstáculo em vermelho. Tirar as paredes: tudo some sozinho.
  6. Cercar um quarto de hotel e um aparelho da academia: a placa do quarto mostra "Sem acesso" e ninguém novo entra.
  7. Repetir 5 no emulador de celular deitado: o botão e o painel não cobrem o saldo nem o menu.

0et. Expandir território (computador e celular deitado; uns 5 minutos, no Modo de teste).
  1. Tocar numa parcela verde: aparece uma caixa verde translúcida em cima dela, com a altura dos andares liberados, e a confirmação com preço, medidas e saldo depois da compra. Confirmar: a parcela vira piso, árvores e arbustos somem e a caixa some.
  2. Botão do próximo andar: a caixa mostra só o andar novo em cima de todas as parcelas. Confirmar com dois toques rápidos: só um andar é comprado.
  3. Parcela roxa e botões "Ver no terreno": todas as parcelas do passe ficam destacadas; no Arranha-céu, os andares 8 a 10. "Ver na loja" fecha o Expandir e abre a oferta certa.
  4. Parcela cinza: explica que é preciso comprar uma vizinha antes.
  5. No celular a confirmação não cobre o painel da direita nem o Sair.

0cr. Veículos na rampa (Studio, Play, Modo de teste com o shopping; uns 6 minutos; precisa de teclado para dirigir).
  1. Picape: chamar, dirigir até a rampa do segundo piso (abrir a cancela no caminho) e subir. Conferir: a picape inclina junto com a rampa, as quatro rodas perto do chão, sobe devagar, não salta no topo, volta a ficar reta em cima. Descer de frente e de ré.
  2. Meio-fio e rua: dirigir em volta do quarteirão. A direção continua como antes, sem tremer nem tombar.
  3. Descer do banco no meio da rampa: a picape fica parada, sem escorregar.
  4. Caminhão (comprar ou liberar no Modo de teste): na mesma rampa ele para na barra amarela e aparece "Altura máxima". O jogador a pé e a picape passam pela barra.
  5. Num canto vazio, montar ramp_truck com asfalto nas pontas: o caminhão sobe e desce.
  6. Quadro da barra: { "RF", false, { "ramp_straight", "ramp_wide", "ramp_truck" } }.
  Se a direção piorar em 2, avisar: a correção de inclinação pode ser desligada com TiltLogic.GAIN = 0.

0rs. Sinalização de garagem (junto com o 0rv; uns 3 minutos).
  1. Quadros:
    { "RD", false, { "crosswalk", "road_arrow", "road_arrow_turn", "speed_bump" } },
    { "RE", false, { "parking_gate", "convex_mirror", "parking_sign", "exit_sign" } },
  Conferir: pintura visível sobre o asfalto, sem piscar; ponta das setas inteira; P e SAÍDA (EXIT em inglês) legíveis dos dois lados.
  2. No shopping há uma cancela no pé da rampa do segundo piso (se nenhum carro subir, pôr outra na pista das vagas). O braço sobe girando no totem, sem se soltar, quando chega um carro de cliente, a picape ou o jogador, e desce depois. A luz do totem vai de vermelha a verde. As vagas continuam sem ⚠.
  3. Luz de garagem embaixo do segundo piso: acesa de dia, colada na laje. Faixas no corredor de pedestres, lombadas na rua interna e setas de mão direita na rua lateral.

0g. (Reteste com a correção dos painéis sem onHide.) Sons: venda no balcão tem bipe + caixa registradora vindo do balcão; porta de vidro faz som ao abrir; clicar botões, abrir painel, construir e vender item fazem som; Configurações tem "Efeitos" e "Ambiente" que desligam o som na hora.
0k2. Reteste do 0k: (1) sobre os ladrilhos claros lisos (parcela própria sem piso) tentar colocar 1 decoração; se recusar, anotar o TEXTO VERMELHO que aparece acima do painel (é o motivo); passar o mouse para fora do terreno deve mostrar "Fora do seu território". (2) Piano num vão de 1 célula: texto do motivo. (3) "Empire Tycoon Inc. · DEV · rev. N" no topo ao centro, legível, e some no Construir. (4) Bebedouro de coluna parece bebedouro. (5) Fogueira apagada de dia, acesa ao entardecer.
0u. Gôndola larga com 2 produtos: pegue uma caixa de um produto e use Repor na gôndola larga (vai para a metade esquerda); pegue outro produto e Repor de novo (vai para a outra metade). A placa mostra "Produto A · N | Produto B · N". Clientes param na frente da metade certa. Conferir que a placa maior não corta texto.
0w. QA 0k, refeitos (rodar o script de quadros da thread do PC, `docs/qa/v50-0k-lineup/lineup.luau.txt`): poltrona de massagem (concha escura nas laterais e atrás, estofado claro, encosto reclinado com rolos, apoio de pernas inclinado na frente, controle no braço direito), gazebo (deque redondo, 6 colunas com vigas, telhado em 6 degraus redondos com pináculo, sem placas cruzadas; abertura e degrau na frente), revisteiro (3 prateleiras em degrau, a de baixo mais à frente, capas para a seta), bebedouro de coluna (bica e botão do lado da seta). Quadro de noite: seta de neon, outdoor, mapa do ponto de ônibus e brasa da churrasqueira acendem; de dia ficam apagados e foscos (a churrasqueira não solta mais fumaça).
0y. Semáforos: ir até onde a Rua das Montanhas sai da Avenida Central Norte (e a Rua do Porto da Central Sul). Há 3 postes com 3 luzes cada, virados para quem chega. Ciclo de 32 s: a avenida tem verde 11 s, amarelo 3 s; 2 s de vermelho geral; depois a rua lateral. Carros param na faixa antes do cruzamento no vermelho, fazem fila sem encostar, saem acelerando no verde, e nunca há carro das duas vias no meio do cruzamento. Conferir se o poste não fica no meio da calçada de um terreno e se dá para ler as cores de longe e à noite.
0z. Áreas comuns do shopping: 2 quiosques alugados e um totem de mapa. O totem mostra, abaixo das lojas, "Conforto N%" e "Falta: bancos, lixeiras, plantas". Construir 1 banco, 1 lixeira e 1 planta: em até 2 s o totem passa a 100%. Com 3 unidades pede "banheiro": construir Banheiros acessíveis (aba Loja; 2 portas com placas azuis na frente). Aviso "Áreas comuns do shopping: falta ..." no máximo a cada 10 min. Finanças mostra "Manutenção das áreas comuns" a cada minuto (lixeira, planta e totem $1/min, chafariz $3, banheiro $6). Conferir se as placas do banheiro ficam do lado do corredor nos 4 giros.
0aa. Uniformes (13.6): Minha empresa > Contratar mostra, em cada função, "Uniforme: colete", um botão de cor e "Com boné". Cada toque muda na hora os funcionários em campo: avental, colete, camisa social (gravata) ou macacão (pernas da cor), 8 cores, boné opcional. Crachá branco no peito com símbolo diferente por função: moeda dourada (caixa), caixinha marrom (estoquista), seta (repositor), gota azul (faxineiro). Conferir se as peças ficam presas ao andar e se o crachá aparece de frente.
0ab. Modo de teste (DEV no Studio; no TESTE publicado só para UserIds em Config/Admins, hoje vazio): botão de teste "Modo de teste (negócios prontos)". O terreno vira um perfil novo, só em memória: loja demo abastecida, 2 boxes de oficina com peças no depósito (parcela à esquerda da loja), cinema com tela e 3 fileiras (à direita) e academia com armários e 3 aparelhos (atrás, à esquerda). Topo mostra "MODO DE TESTE (não salva)". Testar ali o 0j 1-2 e o 0i 2-4 (trocar para inglês em Ajustes). "Sair do modo de teste" devolve o terreno de antes, com o mesmo saldo. Sair do jogo no meio também devolve tudo na próxima entrada.
0ac. Reteste dos defeitos do 0k2: (1) colocar um item e deixar o mouse parado em cima: não aparece mais "Já tem algo nesse lugar"; (2) com o painel Saída aberto, o holograma segue o cursor; (3) câmera do Construir parada entre cliques (inclusive depois de clicar fora da janela do jogo); (4) busca "fogueira", "Fogueira de pátio" e "patio fogueira" acham a fogueira; (5) "-$" aparece junto do ponteiro; (6) quem foi contratado não aparece como candidato. Decorações refeitas pelo script de quadros: poltrona de massagem (bege), outdoor de noite (luz no painel), brasa da churrasqueira, gnomo (maior), pufe, tela de projeção (branca), rede (lona larga com travesseiro), DJ (frente fosca de dia).
0ad. Frota com carroceria da Creator Store: chamar a picape (e depois selecionar a van) no pátio. Aparece a carroceria do kit do Roblox (picape azul, van branca) no lugar do modelo de blocos, com a frente para onde ela anda. Dirigir, subir meio-fio, carregar 12 caixas no CD e descarregar na doca funcionam como antes. Conferir: carroceria alinhada ao chão (sem flutuar nem afundar), caixas aparecendo na caçamba da picape (podem ficar acima ou abaixo do piso do modelo: anotar), aviso Descarregar perto da traseira. Caminhão baú continua com o modelo próprio até ter asset.
0ak. Reteste do QA 0ac:
  1. Colocar a fogueira com o mouse parado: o aviso "Já tem algo nesse lugar." não aparece mais na célula que acabou de receber o item (a recusa era "blocked", não "occupied").
  2. Modo de teste, parcela de trás à direita: sala de cinema com carpete, tela centrada no fundo virada para a plateia e 3 fileiras uma atrás da outra.
  3. Clientes, funcionários e público não tropeçam nem ficam deitados no chão (estados de queda desligados).
  4. "Selecionar vários": cada clique alterna o texto ("Selecionando: toque nos itens") e a cor azul; com ele ligado, clicar em itens marca/desmarca.
  5. Assets da leva 2: no Construir (Loja) aparecem "Geladeira de bebidas", "Geladeira de laticínios", "Gôndola de loja" e "Prateleira de mercearia"; as etiquetas do asset mostram "$0,99". A pilha de cestas usa o modelo de cestas coloridas (na loja demo perto da porta e na loja de esquina). O caminhão baú da frota usa a carroceria do caminhão da Creator Store sobre o chassi (dirigir, carregar e descarregar iguais).
  Observação: as garrafas e pacotes que vêm dentro desses modelos são cenário fixo; o estoque real continua na placa acima do expositor.
0al. Geladeira de bebidas / gôndola de loja (modelos da Creator Store): vazias, não mostram garrafas nem pacotes; ao repor, os produtos aparecem de baixo para cima na proporção do estoque; vendendo, somem de cima para baixo até sumir tudo no zero. Conferir que vidro, prateleiras e etiquetas de preço nunca somem.
0am. Carga no centro: cada caixa nova "cai" na caçamba com um quique e som de caixa; ao descarregar na doca toca o som de pegar. Com asset de van/caminhão (carroceria fechada) só o som aparece.
0bp. Mercadoria unidade por unidade (R1, parte 1; precisa de tela): no Modo de teste, ir à loja demo e chegar perto (menos de 70 studs) de uma gôndola, geladeira e vitrine de padaria abastecidas. Conferir: (1) os produtos do asset somem e aparecem os nossos, um por unidade, sentados nas prateleiras do móvel (sem flutuar nem atravessar vidro); (2) formas coerentes (latas, garrafas com tampa, caixas de leite, sacos, pacotes com faixa, potes, pães, frutas); (3) contar: com 48 no aviso, 48 peças; um cliente leva 1 e some exatamente uma (encolhe e some); repor faz voltar; com 0 a prateleira fica vazia; (4) gôndola de 2 produtos: cada metade com o seu; (5) ao se afastar além de 70 studs a mercadoria some e volta ao chegar; (6) medir fps com 0bn em 20 e 40 clientes perto das gôndolas. Se uma prateleira do asset não for reconhecida, a mercadoria usa 4 níveis pela altura do móvel: anotar qual expositor. Sem tela, pelo script docs/qa/v50-goods/goods.luau.txt (modelos próprios dos expositores, sem os assets): quadros GA (cheio), GB (metade), GC (1 unidade), GD (vazio) e GE (cheio, de perto), cada um com 11 expositores, um por formato: lata (cola), garrafa (água), saco (arroz), pacote (biscoito), caixa (sucrilhos), vidro (geleia), pão (vitrine da padaria), fruta (tomate), caixa de leite e pote (geladeira nova, aberta por dentro com prateleiras e porta de vidro clara), bola e lata (gôndola larga de 2 seções). Conferir: tudo sentado nas prateleiras, nada atravessando laterais, fundo ou vidro; metade visivelmente pela metade; GC com uma peça só em cada seção; GD vazio.

0bo. Peças do shopping (Studio, Construir; precisa de tela): (1) escada rolante (Circulação) entre o térreo e o 2º andar: degraus andando para cima sem salto visível, dá para subir andando, vidro e corrimão alinhados, patamar de cima no nível do piso; (2) placas de loja (Decoração, 12 segmentos): nome no idioma do jogador ocupando a placa, filete aceso à noite, placa encostada na parede de trás da célula; (3) luminária de embutir e linear: ficam no teto do andar e deixam pôr prateleira embaixo (camada de teto nova), acendem ao entardecer; (4) robô (QA 0bm): olhos e botões visíveis à noite e facho azul no chão. Prévia: /mnt/project-files/qa/shopping-pecas-previa.png. Sem tela, pelo script de quadros:
    { "CA", false, { "escalator", "store_sign_fashion", "store_sign_market", "ceiling_light_linear" } },
    { "CB", true, { "robot_statue", "store_sign_cafe", "ceiling_light", "escalator" } },
  Conferir em CA: degraus subindo na rampa entre os patamares, vidro e corrimão paralelos à subida, nome "MODA" e "SUPERMERCADO" ocupando a placa; luminária linear no alto (teto do andar). Em CB (noite): olhos e botões do robô acesos com facho azul no chão, filete da placa e difusores das luminárias acesos.

0bn. Lotação e fps (PC, precisa de tela; a medição decide quantos clientes o shopping demonstrativo pode ter): entrar no Modo de teste, abrir a loja e tocar "Clientes ao mesmo tempo" para passar por 12, 20, 30 e 40 (o medidor de fps abre junto). Em cada passo, esperar 2 minutos com a loja enchendo, ficar parado dentro da loja olhando o salão e anotar fps, tempo mediano, p95, memória e número de bonecos ("Registrar" imprime a linha no console F9). Repetir 30 e 40 andando pela loja. Fora do Modo de teste a loja continua com 12 (sair do modo volta ao normal sozinho). Barateado nesta rodada: NPC sem estados de nadar, escalar, pular e levantar, corpo sem toque nem raio, e caminhos repetidos reaproveitados por 20 s.

0bm. Leva D19 (8 decorações novas, 305 no total) + proa do barco, pelo script de quadros:
    { "BW", false, { "treasure_chest", "hot_air_balloon", "robot_statue", "penguin_family" } },
    { "BX", false, { "fire_truck_ride", "tractor_display", "swan_boat", "giant_hourglass" } },
    { "BY", false, { "rowboat_planter", "swan_boat", "treasure_chest", "fire_truck_ride" } },
    { "BZ", true, { "treasure_chest", "hot_air_balloon", "robot_statue", "fire_truck_ride" } },
  Ajuste: proa do barco floreira em ponta com duas cunhas e faixa branca acompanhando (QA 0bj). Novas: baú do tesouro aberto (ouro e pedras, brilha à noite), balão de ar quente com cesto e estacas (queimador aceso à noite), estátua de robô retrô (olhos, botões e antena acesos à noite), família de pinguins no gelo, caminhão de bombeiros de brinquedo (escada, mangueira, giroflex e faróis à noite), trator antigo, pedalinho de cisne sobre água e ampulheta gigante. Conferir: proa pontuda em BY, faixas do balão visíveis em volta do envelope, nada flutua além do balão, frente do lado da seta, BZ à noite. Prévia: /mnt/project-files/qa/d19-previa-geometria.png.

0bl. Ouvir os 3 sons novos (precisa de som; nenhum foi ouvido ainda): dentro da empresa, ambiente de loja em laço (ambStore 9112820612; alternativas 9112821242 e 9112744423), qualquer aviso no canto da tela (notify 9113866991; alternativas 9113867372 e 9125447056) e venda de café (espresso 9119625937). Anotar se o volume está bom, se o laço emenda sem estalo e se algum não carregou (o aviso volta ao bipe embutido sozinho). Também: chegar perto de um chafariz, laguinho, vulcão ou roda d'água (água em laço, water 9120557306; alternativa 9120557629) e da roda-gigante, balanço, balanço de pneu, cavalinho ou moinho (rangido, creak 9118714001; alternativas 9120830761 e 9120829478); os dois somem a mais de 60 studs. Vender sorvete (bola de sorvete, scoop 9125610697 começando em 0,6 s; alternativa 9125610944).

0bk. Sons em uso (Studio ou app; precisa de som ligado): dirigir a picape e ouvir o motor subir de tom, frear forte (chiado) e dar ré (bipe). Vender açaí ou lanche e ouvir liquidificador ou chapa junto do caixa; hotel com hóspede chegando (sino no quarto), academia (peso), cinema vendendo ingresso (pipoca), oficina terminando serviço (chave). Contadores em SoundService (atributos Played_engine, Played_fry...) confirmam sem precisar ouvir.

0bj. Animações das decorações, placa de flores e barco (Studio, Play; precisa de tela): colocar roda-gigante, roda d'água, jardim de cata-ventos, carrossel, moinho, balanço, balanço de pneu, cavalinho de balanço, biruta e xícara gigante. Conferir que giram ou balançam suave, sem peça se soltar (cabines da roda-gigante ficam de pé), que param de mexer longe (mais de 160 studs) e voltam ao chegar perto, e que mover o item com Mover não deixa peça no lugar antigo. Conferir também o texto "#EMPIRE" ocupando a placa do muro de flores e o barco floreira maior (quadro BT). Prévia: /mnt/project-files/qa/animacoes-previa.png.

0bi. Correções dos testes de tela 0ao/0ar/0as (Studio, Play, Modo de teste; precisa de tela):
  1. Cena 4 (cinema): sala fechada com paredes, porta no fundo e teto; a câmera fica atrás do jogador, olhando para a tela. Conferir: escuro dentro e filme visível.
  2. Cena 7 (entardecer): às 18:12 do jogo o céu fica em 17:30 (sol baixo e alaranjado) e a imagem fica mais quente e um pouco mais escura. Conferir no print.
  3. Cena 2 (shopping): câmera de frente para as vitrines; as lojas têm teto, luminárias (acendem à noite) e prateleira no fundo.
  4. Modo de teste: hotel (quarto simples e duplo) e concessionária (dois expositores) na parcela 2,1, atrás do supermercado; estação de açaí abastecida dentro do supermercado. Contratar recepcionista e vendedor: os dois saem da calçada até o quarto e o expositor.
  5. Jogo normal sem hotel: contratar recepcionista mostra "Para contratar Recepcionista, coloque antes um quarto de hotel no terreno." (vale também para vendedor, bilheteiro e mecânico).
0bh. Administrador da TESTE pelo app (precisa de tela; quando o Breno puder): entrar na TESTE privada pelo app Roblox com a conta do Breno e ver o botão 🧪 ao lado do saldo; usar "+$1.000" e o modo de teste. Com outra conta, o botão 🧪 não aparece e os comandos são recusados. No Studio continua liberado para todos; em produção, para ninguém.
0bg. Leva D18 (8 decorações novas, 297 no total) + ajustes do QA 0bf, pelo script de quadros:
    { "BS", false, { "volcano_fountain", "rowboat_planter", "lollipop_trees", "windsock_pole" } },
    { "BT", false, { "giant_chair", "rocking_horse", "lantern_tree", "cannon_display" } },
    { "BU", false, { "mini_locomotive", "hay_wagon", "rowboat_planter", "giant_chair" } },
    { "BV", true, { "volcano_fountain", "windsock_pole", "lantern_tree", "mini_locomotive" } },
  Ajustes: lava do vulcão refeita em degraus (faixa colada na lateral de cada anel e poça no patamar), três rios, nada inclinado; barco floreira maior (comprimento todo, costados abertos com faixa branca, proa em ponta com roda de proa alta, flores altas, hera nos lados). Novas: pirulitos gigantes, biruta (farol vermelho aceso à noite), cadeira gigante, cavalinho de balanço (de perfil, cabeça para a direita), árvore das lanternas (6 lanternas acesas à noite), canhão de exposição, locomotiva decorativa (farol na frente, à direita) e carroça de feno. Conferir: lava colada à encosta em BS e BV, barco reconhecível de longe, nada flutua.
0bf. Leva D17 (8 decorações novas, 289 no total), pelo script de quadros (3 quadros, sem repetição):
    { "BP", false, { "bee_hives", "giant_bowling", "tire_swing", "rowboat_planter" } },
    { "BQ", false, { "volcano_fountain", "obelisk", "gas_pump", "igloo" } },
    { "BR", true, { "volcano_fountain", "obelisk", "gas_pump", "igloo" } },
  Novas: colmeias com flores e girassol, boliche gigante (bola com furos na frente), balanço de pneu, barco floreira com remo, fonte vulcão (cratera e rios de lava acendem à noite), obelisco (ponta dourada, luz de chão), bomba de gasolina retrô (globo aceso à noite) e iglu (túnel na frente, luz azulada, pinguim). Conferir: nada flutua além do pneu pendurado na corda, frente do lado da seta, BR à noite.
0be. Leva D16 (8 decorações novas, 281 no total) + sino do teste de força, pelo script de quadros:
    { "BL", false, { "clock_tower_mini", "fishing_pier", "giant_pencil", "flamingo_pair" } },
    { "BM", false, { "lifeguard_tower", "sand_castle", "giant_guitar", "camping_trailer" } },
    { "BN", false, { "strength_tester", "camping_trailer", "fishing_pier", "lifeguard_tower" } },
    { "BO", true, { "strength_tester", "clock_tower_mini", "fishing_pier", "camping_trailer" } },
  Ajuste: sino do teste de força dourado claro, maior, e acende à noite (NightGlow). Novas: torre do relógio (mostradores na frente e atrás acendem à noite), píer de pesca (vara, linha, balde, poste aceso na ponta), lápis gigante sextavado, par de flamingos de perfil, torre de salva-vidas (escada na frente, boia na lateral esquerda), castelo de areia, violão gigante no suporte e trailer de camping (toldo, luz na porta, duas cadeiras). Conferir: sino aceso em BO, nada flutua, frente do lado da seta.
0bd. Leva D15 (8 decorações novas, 273 no total) + X/O do jogo da velha, pelo script de quadros:
    { "BH", false, { "tic_tac_toe", "lemonade_stand", "water_wheel", "strength_tester" } },
    { "BI", false, { "entrance_arch", "tree_house", "mushroom_cluster", "pinwheel_garden" } },
    { "BJ", false, { "giant_teacup", "tic_tac_toe", "tree_house", "entrance_arch" } },
    { "BK", true, { "strength_tester", "entrance_arch", "mushroom_cluster", "tree_house" } },
  Ajuste: X e O do jogo da velha agora são peças na face da frente (X vermelho em duas barras, O azul em anel), sem texto. Novas: barraca de limonada (toldo listrado, limão pintado na frente), roda d'água sobre canal, teste de força (luzes do verde ao vermelho, sino acende à noite), arco de entrada iluminado com faixa pendurada, casa na árvore (escada na frente), cogumelos gigantes (pintas acendem à noite), cata-ventos e xícara gigante (alça à direita). Conferir: X/O visíveis de longe, faixa do arco presa por dois cabos, nada flutua, BK à noite.
0bc. Leva D14 (8 decorações novas, 265 no total) + observações do QA 0bb, pelo script de quadros:
    { "BD", false, { "coin_binoculars", "flower_wall", "sailboat_display", "beach_bar" } },
    { "BE", false, { "giant_dice", "pumpkin_patch", "bamboo_screen", "tic_tac_toe" } },
    { "BF", false, { "observatory_dome", "anchor_display", "sailboat_display", "beach_bar" } },
    { "BG", true, { "pumpkin_patch", "beach_bar", "observatory_dome", "flower_wall" } },
  Ajustes: binóculo maior (corpo 1,9 de largura, lentes 0,85, h 6); placa da parede de flores maior (5,8 × 1,4) com fonte grossa, para ler "#EMPIRE". Novas: veleiro em berço (vela em cunha, proa em ponta), quiosque de praia (teto de palha, garrafas, banquetas, lanterna acesa), dados gigantes, canteiro de abóboras (rosto da abóbora grande acende à noite), biombo de bambu, jogo da velha gigante (X vermelho, O azul na frente), miniobservatório (cúpula com fenda e luneta, luz na porta) e âncora em pedestal. Conferir: vela do lado da proa (direita do barco), X/O legíveis de frente, nada flutua, BG à noite.
0bb. Leva D13 (8 decorações novas, 257 no total) + correções do QA 0ba, pelo script de quadros:
    { "AZ", false, { "food_tent", "heart_sculpture", "mini_lighthouse", "balloon_display" } },
    { "BA", false, { "ferris_wheel", "beach_cabana", "flower_wall", "coin_binoculars" } },
    { "BB", false, { "hedge_maze", "scarecrow", "ferris_wheel", "beach_cabana" } },
    { "BC", true, { "giant_cone", "heart_sculpture", "mini_lighthouse", "ferris_wheel" } },
  Correções: teto da tenda refeito em 8 cunhas finas (pirâmide branca, sem placas cruzadas); casquinha com granulado colorido e luz rosa à noite; coração maior (h 11), alto num poste, com contorno branco atrás. Novas: farol listrado (lanterna acesa à noite), balão de ar quente (queimador aceso), roda-gigante (cabines na frente, lâmpadas no aro), cabana de praia listrada, parede de flores (placa #EMPIRE), binóculo de mirante (lentes para a frente), minilabirinto (arco na entrada da frente, bola dourada acesa) e espantalho. Conferir: teto da tenda branco de dia, granulado e coração visíveis em BC à noite, nada flutua, frente do lado da seta.
0ba. Leva D12 (8 decorações novas, 249 no total) + casinha recolorida, pelo script de quadros:
    { "AV", false, { "garden_shed", "playhouse", "food_tent", "heart_sculpture" } },
    { "AW", false, { "giant_cone", "corn_cart", "garden_bridge", "parklet" } },
    { "AX", false, { "dog_agility", "playhouse", "parklet", "garden_shed" } },
    { "AY", true, { "food_tent", "heart_sculpture", "giant_cone", "playhouse" } },
  Casinha de ferramentas (QA 0az): paredes verde-claro, porta creme com travessas escuras, telhado terracota. Novas: casinha de brinquedo elevada (oitões em cunha, escada na frente, escorregador à direita), tenda de feira (teto branco em pirâmide, saia vermelha, placa acesa à noite), coração para fotos (cadeados, luzes rosa à noite), casquinha gigante (granulado acende à noite), carrinho de milho, ponte de jardim em arco sobre riacho, parklet e circuito canino. Conferir: nada flutua, frente do lado da seta, teto da tenda fechado, AY à noite.
0az. Leva D11 (8 decorações novas, 241 no total) + correções do QA 0ay, pelo script de quadros:
    { "AR", false, { "photo_cutout", "fruit_tree", "garden_shed", "greenhouse" } },
    { "AS", false, { "little_library", "neon_wings", "ice_rink", "foosball" } },
    { "AT", false, { "utility_pole", "photo_cutout", "garden_shed", "ice_rink" } },
    { "AU", true, { "small_pool", "neon_wings", "ice_rink", "utility_pole" } },
  Painel de fotos: dois buracos escuros com aro claro bem visíveis na frente. Piscina à noite (AU): o fundo inteiro acende em azul e a água fica claramente iluminada. Novas: laranjeira em vaso, casinha de ferramentas (oitões fechados por cunhas: conferir que o triângulo sob o telhado fica fechado e não invertido), estufa de vidro com bancadas, minibiblioteca de rua, asas de neon (6 penas por asa, acendem à noite), pista de patinação (postes acesos à noite), poste de fiação (luminária acesa à noite) e pebolim. Conferir: nada flutua, frente do lado da seta.
0ay. Leva D10 (8 decorações novas, 233 no total) + leão refeito, pelo script de quadros:
    { "AN", false, { "lion_statue", "christmas_tree", "snowman", "pizza_oven" } },
    { "AO", false, { "barrel_table", "small_pool", "cactus_garden", "photo_cutout" } },
    { "AP", false, { "ice_cream_bike", "lion_statue", "small_pool", "christmas_tree" } },
    { "AQ", true, { "christmas_tree", "pizza_oven", "small_pool", "lion_statue" } },
  Leão (QA 0ax): agora sentado, 2×2 células, 35% maior, com ancas redondas, peito alto, patas dianteiras retas, juba em bolas em volta do rosto, olhos, orelhas e cauda com tufo (um leão já colocado ocupa mais células). Novas: árvore de Natal (enfeites e estrela acendem à noite, presentes), boneco de neve, forno a lenha (brasa acesa à noite, lenha empilhada na frente), mesa de barril com banquinhos, piscina pequena (luz na água à noite, escada, boia, espreguiçadeiras na frente), jardim de cactos, painel de fotos com dois buracos para o rosto e triciclo de sorvete. Conferir: nada flutua, frente do lado da seta, leão lido como leão de longe, AQ à noite.
0ax. Leva D9 (8 decorações novas, 225 no total), pelo script de quadros:
    { "AK", false, { "guard_booth", "vault_door", "lion_statue", "red_carpet" } },
    { "AL", false, { "valet_stand", "water_tank", "outdoor_shower", "electric_box" } },
    { "AM", true, { "guard_booth", "red_carpet", "valet_stand", "water_tank" } },
  Novas: guarita de segurança (vidro nos 4 lados, porta na frente, faixa azul acesa à noite), porta de cofre entreaberta (volante dourado de 5 raios, pinos), estátua de leão deitado olhando para a frente, tapete vermelho com postes de latão e topiarias, púlpito de manobrista (chaves, guarda-chuva preto e branco, cone), caixa d'água em torre (travas em X, teto cônico, escada na frente), ducha externa (jato translúcido) e caixa de energia com grafite nas laterais. Conferir: nada flutua, frente do lado da seta, porta do cofre presa na dobradiça, AM à noite.
0aw. Leva D8 (8 decorações novas, 217 no total) + correção do QA 0av, pelo script de quadros:
    { "AG", false, { "hopscotch", "ac_unit", "drinks_kiosk", "bike_shelter" } },
    { "AH", false, { "monkey_bars", "mural_wall", "ticket_booth", "luggage_cart" } },
    { "AI", false, { "car_lift", "hopscotch", "mural_wall", "drinks_kiosk" } },
    { "AJ", true, { "drinks_kiosk", "mural_wall", "ticket_booth", "car_lift" } },
  Amarelinha: ladrilhos girados -90° em Y; os números (inclusive o 10 do céu) devem ficar de pé para quem olha da frente. Novas: condensadora de ar (hélice atrás da grade), quiosque de bebidas (telhado de duas águas, cardápio aceso à noite pendurado na testeira, cocos), bicicletário coberto (cobertura translúcida, 5 arcos, 2 bikes), escada horizontal, muro com mural colorido (luminárias à noite), bilheteria (marquise com lâmpadas e cordão de fila), carrinho de bagagem dourado (malas e casaco) e elevador automotivo com carro erguido. Conferir: nada flutua, frente do lado da seta, mural na face da frente, AJ à noite.
0av. Leva D7 (8 decorações novas, 209 no total), pelo script de quadros:
    { "AD", false, { "hopscotch", "flower_clock", "climbing_dome", "giant_chess" } },
    { "AE", false, { "solar_tree", "letter_sign", "skate_ramp", "dumpster" } },
    { "AF", true, { "solar_tree", "letter_sign", "giant_chess", "hopscotch" } },
  Novas: amarelinha (números de 1 a 10 legíveis no chão), relógio floral (10h10), domo de escalada, xadrez gigante (tabuleiro 8×8 pintado, peças grandes), árvore solar (três painéis, LED azulado à noite, pedestal de carregar com tela verde), letreiro EMPIRE (letras legíveis de frente, faixa de LED na base), rampa de skate (curva subindo para o fundo, plataforma com guarda-corpo) e caçamba de lixo (uma tampa aberta). Conferir: nada flutua, frente do lado da seta, letras e números não espelhados (os números da amarelinha devem ficar de pé para quem olha da frente do item; se ficarem de cabeça para baixo, anote), AF à noite.
0au. Leva D6 (8 decorações novas, 201 no total) + correções do QA 0at, pelo script de quadros:
    { "Z", false, { "coffee_cart", "water_jets", "swing_bench", "mini_carousel" } },
    { "AA", false, { "video_wall", "pallet_sofa", "ping_pong", "basketball_hoop" } },
    { "AB", true, { "trampoline", "food_truck", "selfie_frame", "mini_carousel" } },
    { "AC", true, { "video_wall", "water_jets", "lamp_banner", "coffee_cart" } },
  Carrinho de café: guarda-sol listrado de 8 gomos, logo acima do carrinho, preso por haste grossa na lateral do tampo. Noite (AB): moldura para fotos com lâmpadas de 0,6 e luz que banha a moldura; food truck com cardápio maior e claro, faixa de LED sob o toldo e letreiro aceso no teto. Novas: fonte de jatos (bicos azuis à noite), banco-balanço, carrossel infantil (lâmpadas na borda), telão de LED (brilha à noite), sofá de paletes, mesa de pingue-pongue, cesta de basquete e cama elástica (abertura da rede e escadinha na frente). Conferir: nada flutua, frente do lado da seta, AB/AC à noite.
0at. Leva D5 (8 decorações novas, 193 no total) + correções do QA 0ap, pelo script de quadros:
    { "V", false, { "bistro_set", "bunting_flags", "food_truck", "shade_sail" } },
    { "W", false, { "selfie_frame", "outdoor_gym", "lamp_banner", "coffee_cart" } },
    { "X", false, { "seesaw", "bike_repair", "bistro_set", "bunting_flags" } },
    { "Y", true, { "food_truck", "selfie_frame", "lamp_banner", "bunting_flags" } },
  Bandeirinhas: duas fileiras em curva de losangos coloridos de 0,8 stud, visíveis de longe. Conjunto bistrô: agora 2×1 células, mesa na altura de mesa, cadeiras em escala de avatar e ombrelone listrado (um bistrô já colocado antes ocupa uma célula a mais e pode encostar no vizinho). Novas: food truck (3×2, janela de atendimento na frente, cardápio acende à noite), toldo tensionado, moldura para fotos (letreiro com o nome da empresa, lâmpadas acendem à noite), academia ao ar livre, poste com estandartes (luz à noite), carrinho de café, gangorra e estação de conserto de bike. Conferir: nada flutua, frente do lado da seta, Y à noite com cardápio, lâmpadas e luz do poste acesas.
0as. Equipe do hotel, concessionária e cinema: (1) Antes de contratar, confirme que hotel, concessionária e cinema seguem funcionando sozinhos (hóspedes, vendas e ingressos). (2) Minha empresa > Funcionários: três funções novas, "Recepcionista" (🔑, $6/min), "Vendedor" (🚗, $8/min) e "Bilheteiro" (🎬, $5/min), até 2 de cada. (3) Contrate um de cada: o recepcionista (camisa branca, crachá de chave) fica ao lado do primeiro quarto; o vendedor (camisa escura, crachá de estrela) ao lado do primeiro carro do pátio; o bilheteiro (colete rosa, crachá de ingresso) junto da tela do cinema. (4) Em alguns minutos: mais check-ins no hotel, mais vendas fechadas na concessionária e fila do cinema mais rápida no relatório de cada negócio. (5) Demita todos: os três negócios continuam funcionando no ritmo de antes.
0ar. Segmentos parte 2 e cardápio do balcão: (1) Modo de teste, Minha empresa > Funcionários: nova função "Mecânico" (🔧, $7/min). Contratar 1: o boneco de macacão escuro com crachá de engrenagem fica ao lado do primeiro box da oficina; o carro nesse box sai em ~2/3 do tempo. Sem mecânico e com 2+ carros na fila, o gerente avisa. (2) Minha empresa, lista de expositores: a estação de açaí aparece com o botão "Cardápio". Tocar abre os tamanhos e adicionais com "Ligado/Desligado"; desligar o 700 ml faz os clientes pararem de pedir esse copo; desligar todos os tamanhos é recusado com aviso ("Deixe pelo menos um tamanho"). O botão mostra "Cardápio (N desligado(s))".
0aq. Depósito endereçado (12.4/12.5): Modo de teste, guardar caixas de seco e de geladeira em porta-paletes. Chegando a ~18 studs do rack aparece a etiqueta "Depósito A · Corredor 01 · Rack 01" com cada produto e caixas, "(resfriado)"/"(congelado)" para os frios e "+ aberta com N un" para a caixa aberta. Encher o depósito e tentar guardar mais uma caixa fechada: aviso de área de recebimento da doca, mãos livres, a caixa aparece na doca (com estoquista ele guarda quando abrir espaço).
0ap. Leva D4 (8 decorações, 185 no total) pelo script de quadros (lineup.luau.txt agora passa UDim2/Vector2):
    { "S", false, { "bike_share_dock", "led_totem", "bistro_set", "market_stall" } },
    { "T", false, { "pet_fountain", "tree_grate", "parking_meter", "bunting_flags" } },
    { "U", true, { "led_totem", "parking_meter", "billboard", "tiered_planter" } },
  U confere à noite: o OUTDOOR já sai do modelo com painel azulado iluminado e "Empire Tycoon Inc." em amarelo (no jogo o servidor troca pelo nome e cor da marca). A floreira em degraus agora tem folhagem e tufos de flores redondos em vez de faixas.
0ao. Correções do QA 0ak + cenas do Modo de teste (no Studio, com o Output aberto):
  1. "Selecionar vários" agora fica na BARRA DE CIMA do Construir (ferramenta Mover). Clicar: o texto vira "Selecionando: toque nos itens" e fica azul. Se não mudar, copiar as linhas "[Construir]" do Output (cada clique imprime o que está debaixo do mouse e o estado do botão).
  2. Pincel > Acabamentos: "Conta-gotas", tocar num item, "Salvar cor". Esperado: aviso "Cor salva" e a cor em "Minhas cores". Também com uma cor da paleta. Se falhar, copiar as linhas "[Construir]" (pick, save, swatches).
  3. Chamar a picape em casa: ela aparece na rua em frente à doca (ou em frente ao jogador se não houver doca), não longe na ponta do terreno.
  4. Modo de teste > painel de teste: 7 botões novos "Cena: ...". Cada um leva o jogador de frente para a cena já pronta: semáforo (cruzamento), shopping (parcela de trás à esquerda: 2 lojas, quiosque, totem, banheiro), doca abrindo (andar até ela), cinema em sessão (sala escura, filme passando), picape carregando (pátio do centro, 6 caixas caindo), geladeiras meia/vazia (bebidas pela metade, laticínios vazia, gôndola cheia + meia), esquina ao entardecer (relógio 18:12). Fora do Modo de teste os botões não aparecem.
0an. Leva D3 (8 decorações, 177 no total) pelo script de quadros:
    { "P", false, { "street_clock", "light_bollard", "planter_bench", "menu_lightbox" } },
    { "Q", false, { "tiered_planter", "parcel_lockers", "hanging_sign", "patio_heater" } },
    { "R", true, { "street_clock", "menu_lightbox", "billboard", "wall_shelf" } },
  R confere à noite: mostradores do relógio e painel de cardápio claros, e o OUTDOOR com a placa brilhando por conta própria (painel escuro azulado iluminado com o nome da marca em cor, sem depender dos refletores). A prateleira (wall_shelf) agora fica de pé sobre dois postes com pé.
0aj. Porta de doca: a lâmina de aço fica descida com a luz vermelha; chegar a pé (até ~16 studs) ou de picape/van faz ela subir enrolando em ~1 s com a luz verde, e descer quando todos saem. Caixas, NPCs e veículo nunca ficam presos (a lâmina não colide).
0ai. Cena piloto da fila 17 ("loja de esquina ao entardecer"): Modo de teste, ir à parcela da direita na frente da rua (o cinema foi para a parcela de trás). Botão de entardecer do painel de teste. Foto de frente pela rua e de dentro. No CELULAR, abrir o medidor 📊 parado na calçada da esquina por 1 min: anotar fps, memória e peças. Orçamento automático: 92 itens, 330 peças, 6 luzes (CornerShopSpec barra acima de 900 peças/16 luzes).
0af. Construir no celular (ou com o mouse): ferramenta Mover, botão "Selecionar vários" acima do direcional; ligado, cada toque marca/desmarca um item (sem segurar Shift); setas e "Copiar" agem no grupo. Trocar de ferramenta desliga.
0ag. Pincel (painel Acabamentos): "Conta-gotas" e tocar num item copia cor e material dele (no canal Detalhes copia a cor de detalhe); "Salvar cor" guarda até 8 em "Minhas cores" (sem repetir, a mais recente primeiro); botão direito numa cor salva remove. Sair e voltar: as cores continuam.
0ah. Retirada maior que a caçamba: no Fornecedor em modo Retirada, botão "30" com a picape vazia no centro. Esperado: 12 caixas na caçamba, aviso de que 18 ficam no pedido, cobrança única; a lista de pedidos mostra "pedido pago"/"em viagens, X de 30"; descarregar na doca, voltar e tocar "Retirar restante" carrega mais 12 sem cobrar; na terceira viagem o pedido some. Outro pedido grande antes de terminar é recusado com aviso.
0ae. Leva D2 (8 decorações, 169 no total) pelo script de quadros:
    { "M", false, { "chess_table", "abstract_sculpture", "stone_vase", "wall_shelf" } },
    { "N", false, { "tree_bench", "double_lamp", "sign_post", "trash_sorter" } },
    { "O", true, { "double_lamp", "billboard", "rocket_rider", "wall_shelf" } },
  O confere também o outdoor (refletores em braços na frente, virados para o painel, e faixa de luz embaixo: o painel deve ficar claro à noite) e o foguete de mola 1,6× maior.
0x. Leva D1 (8 decorações novas, 161 no total): banca de jornal, floreira de madeira, arandela (acende à noite), fonte de parede, planta pendente, potes de doces, quadro de cardápio, foguete de mola. Mesmo script de quadros, trocando a lista por:
    { "H", false, { "massage_chair", "gazebo", "magazine_rack", "drinking_fountain" } },
    { "I", true, { "neon_arrow", "bbq_grill", "bus_shelter", "billboard" } },
    { "J", false, { "newspaper_stand", "planter_box", "wall_lamp", "wall_fountain" } },
    { "K", false, { "hanging_plant", "candy_jars", "menu_board", "rocket_rider" } },
    { "L", true, { "wall_lamp", "newspaper_stand", "menu_board", "rocket_rider" } },
  H e I conferem o 0w. A próxima leva só começa depois destes quadros.
0v. Motorista: com 2 veículos (ex.: picape + van, a van em uso), no Fornecedor toque "Motorista" num produto; aviso do motorista na picape; o botão fica dourado "Rota ativa"; em ~2 min chegam 12 caixas na doca e ele sai de novo. Tocar de novo dispensa. Conferir se os 3 botões pequenos do cartão (Contratar, Prazo, Motorista) cabem e se leem bem no celular.
0r. Copiar grupo: no Construir, selecione 2 ou 3 itens (arrastar ou clique com Shift), aperte V ou o botão Copiar no centro das setas. As cópias aparecem ao lado com as mesmas cores; o aviso mostra quantos itens e o preço. Repetir em cima de algo: aviso de bloqueio e saldo igual. Conferir se o botão Copiar cabe no quadrado do meio e se o texto lê bem no celular.
0s. Equipe com nome: Minha empresa > Contratar funcionários mostra, por função, 3 botões de candidato (nome, nível, salário) e, depois de contratar, a lista da equipe com nomes. O boneco do funcionário mostra o nome. Veterano repõe visivelmente mais rápido que iniciante. Conferir se a linha não corta texto e se rola bem com 4 funções.
0t. Senha do banco: guichê (bank_teller) e 1 banco de sentar perto. Clientes do guichê chegam com balão "Senha N", o primeiro senta no banco, os outros fazem fila em pé atrás; a cada ~8 s um é chamado ("Senha N: minha vez!") e vai ao guichê. Conferir se ficam sentados de verdade ou só parados na frente do banco (sentar ainda não tem animação).
0q. Carro-forte: banco com caixa eletrônico quase vazio e dinheiro no cofre (depósitos no guichê); em até 3 min aparece o aviso do carro-forte, a tela do terminal volta a "OK" e Finanças mostra a linha Carro-forte de $150.
0p. Motivo de saída: loja aberta sem caixa registradora; clientes que pegam algo saem com balão "Não tem caixa para pagar." e, em até 45 s, aviso do gerente "N clientes saíram sem comprar no último minuto: nenhum caixa na loja". Produto procurado e ausente: balão "Não achei <produto>...". Conferir o balão nas duas línguas e que some em ~4 s.
0o. Tutorial dos 30 minutos em perfil novo (Studio com DataStore limpo ou outra conta): cartão no topo com "Passo N de 9" e botão Pular. Ordem: construir algo, nome da empresa, caixa registradora, expositor, mercadoria, abastecer, abrir, primeira venda, contratar. Construir o balcão ANTES de chegar ao passo dele: o passo é pulado sozinho em até 2 s. Pular some com o cartão; Ajustes mostra "Retomar tutorial" e volta ao primeiro passo que falta. Conferir se os textos batem com os nomes reais dos botões nas duas línguas.
0n. Gerente: com a loja aberta, deixe 2 expositores vazios com caixas no depósito e sem repositor; em até 45 s aparece "Gerente: 2 expositor(es) vazio(s) com N caixa(s) no depósito. Falta um repositor." O mesmo aviso não volta antes de 5 min. Fila com 4+ clientes e um caixa sem funcionário: aviso de contratar caixa.
0m. Gestos: a cada venda com funcionário no caixa, o braço direito dele vai e volta por ~1 s; repositor ergue os braços ao chegar na prateleira; faxineiro mexe o braço em círculos na mesa. Pedido entregue: poeira na doca e som da porta de aço vindo dela.
0l. Segmentos visíveis: hotel com quarto ocupado mostra um hóspede junto à cama; shopping com loja alugada recebe visitantes que param na frente de 1 ou 2 lojas e vão embora (no máximo 6); concessionária com carro na vaga mostra o interessado ao lado enquanto olha e testa; caixa eletrônico na fachada: o cliente vai direto da calçada, sem entrar na loja.
0k. Decorações novas (categoria Decoração, 100 itens: de luminária de chão até carrinho de flores; conferir por amostra, 1 a cada 5): construir cada uma, girar 4 vezes, conferir que a frente (fliperama, bebedouro, revisteiro) fica para o lado do cliente, nada flutua ou atravessa o chão, e à noite luminária, lanterna de pedra e fogueira acendem. Anotar as 3 mais feias para refazer.
0j. Bloco 7: (1) cinema com sessão vendida: na exibição, espectadores sentados na fileira. (2) Aparelho da academia no pátio cercado: alunos vão direto a ele, ninguém parado dentro da loja. (3) Sons: em SoundService, atributos Played_doorSlide, Played_sale etc. sobem a cada som (os sons 3D ficam em Workspace, peça SoundAnchor). Porta de vidro automática com clientes passando deve aumentar Played_doorSlide. (4) L com o Fornecedor aberto: só Minha empresa, sem menu lateral. Mapa: "Escola" sem encostar em nome de rua.
0i. Bloco 6: (1) repetir o letreiro neon a 3 studs da quina: estoquista e clientes contornam por outro lado ou, sem rota, o jogador recebe "caminho bloqueado" com marca vermelha no ponto em até ~1 min; uma porta simples continua passável. (2) Oficina com peça faltando: letreiro lista os nomes ("Aguardando peças (2): Filtro de óleo ×1, ..."). (3) Com ordem esperando filtro de óleo, o repositor não leva filtro ao expositor. (4) Jogo em inglês: Pegar caixa, Depósito/Guardar, Elevador, Quiosque/Alugar, Mesa suja, Caixa eletrônico, Vaga de exposição, Quarto e a picape aparecem em inglês; trocar o idioma com o aviso visível muda o texto.
0h. Funcionários e efeitos: com 2 repositores e 2 expositores vazios, cada um vai a um expositor diferente (nunca os dois no mesmo). Sem tarefa, repositor e faxineiro andam até um expositor de vez em quando (ronda) e voltam. Venda no balcão: brilho dourado curto. Subir de nível ou concluir missão: confete em volta do personagem.
0g1. Painéis um por vez: com o Fornecedor aberto, M abre o mapa e fecha o Fornecedor; L abre Minha empresa e fecha o mapa; J (Finanças) e F1 (Ajustes) também fecham o anterior. Fechando o último, o HUD volta. Memória: sessão de 20 min andando, construindo e abrindo painéis com o painel de desempenho ligado; anotar mem no início, aos 10 e aos 20 min (alvo: sem crescimento contínuo; celular é o limite). Botão Fechar: clicar 10 vezes em cada painel e anotar se algum não respondeu.
0f. Reteste do bloco 5: com 20 caixas de biscoito e peças na doca e a oficina esperando peça, o estoquista leva a peça primeiro; pedido com 2 docas mostra "4 min 15 s"; chamar a van diz "Seu veículo"; trocar para inglês muda placas das prateleiras já construídas, o aviso "Repor" e "Drop box"; mapa grande com nomes curtos (CD, Mercado, Garagem) sem cobrir números dos terrenos.
0e2. Cinema com tela e poltronas: durante a exibição, espectadores aparecem sentados perto da fileira (até 12) e saem quando a sessão termina.
0e. Academia com aparelhos e armário: alunos aparecem vindo da rua, vão até um aparelho livre, ficam ~30 s e saem; tirar todos os aparelhos faz os bonecos irem embora.
0d. Decorações novas (Construir > Decoração ou busca): toldo listrado, baia de carrinhos, banca de jornal, orelhão, mesa de piquenique, mastro com bandeira, caixa de correio, hidrante, árvore em vaso, relógio de chão, piano, rack com TV, banqueta, pedestal, escorregador, lixeira, lixeiras de reciclagem, bicicletário, balizador, mesa com ombrelone, sofá de 3 lugares, poltrona, mesa de centro, estante de livros, aquário, máquina de bebidas, cacto, cabideiro, cavalete, bebedouro, tapete pequeno e grande. Conferir escala ao lado do avatar, frente virada para o lado certo, miniatura e pintura.
0c. Reteste do bloco 4: doca longe do depósito (caminho pela porta da frente): o estoquista leva as caixas até o depósito sem voltar de mãos vazias; com parede bloqueando de vez ele desiste em ~20 s. Botão de entardecer (18h12 do jogo): sol baixo ainda no céu, sem estrelas, chão sem laranja forte; a noite fecha por volta das 21h. Mapa grande: tarjas dos prédios públicos pequenas, sem cobrir "Livre" nem ruas; Vila Oeste, Vale Verde e Jardim Sul fora dos terrenos.
0b. Reteste dos blocos 2 e 3: com a empresa no nível 5, comprar a van; no nível 3, rádio; produto com nível exigido aparece liberado. Finanças com muitos negócios rola com a roda do mouse e mostra "Pegar empréstimo" e "Fechar"; a aba Marca rola até os 3 botões de divulgação. Letreiro, totem e outdoor da marca mostram o nome do lado da rua. Caixa único cercado por 4 paredes: nenhum cliente paga; abrir uma porta na frente volta a vender. Mapa grande: nomes de Hospital, Bombeiros, Mercado Municipal e Centro de Distribuição legíveis e por cima dos terrenos; nomes de bairro maiores. Placa "Rua das Montanhas" visível ao lado do poste.
0. Reteste das correções do bloco 1: letreiros da loja e do quiosque do shopping, totem (texto claro na tela escura), tela do caixa eletrônico e placa da vaga da concessionária mostram o texto pelo lado do cliente (rotação 0 e 90); o cliente do banco não tem nome sobre a cabeça; o feijão mostra um ícone de lata no fornecedor; às 17h30-18h30 a luz fica quente e dourada e a fachada continua visível, e a noite só fecha por volta das 20h30, com as fachadas ainda legíveis sob os postes.

1. Ajustar o horário para o entardecer. Em uma loja com fachada pronta, escolher uma vitrine e passar o mouse sobre uma parede: o holograma mostra o vidro, o custo e o aviso de móvel no caminho. Confirmar: a moldura combina e as paredes vizinhas continuam encaixadas.
2. Os postes acendem. Clientes chegam, a porta de vidro automática abre.
3. Um cliente pega um item da geladeira: o item some daquela fileira. Ele espera na fila, paga no balcão, aparece o valor sobre o balcão e o saldo muda uma vez só.
4. O repositor vai ao depósito, pega a caixa certa, completa a prateleira e devolve a caixa parcial ao depósito.
5. Fechar a empresa e abrir Finanças: vendas, gastos, o que está acabando e lucro por negócio.
6. Sair e voltar: construção e estoque iguais.

## 2. Logística (novo nesta rodada)

7. Fornecedor (🚚) > seção **Frota** no fim da coluna lateral: a picape aparece "em uso"; van e caminhão mostram preço e nível.
8. Com nível 5 ou mais, comprar a **van de carga**. O saldo cai uma vez só. Tocar em **Usar**: a picape some e a van aparece na rua, branca e maior. Dirigir até o pátio amarelo, carregar 24 caixas (a caçamba mostra as caixas) e descarregar na doca.
9. Com carga maior que 12 caixas na van, tentar usar a picape: deve recusar com aviso.
10. No cartão de um produto, tocar em **Prazo 12×**: aviso de contrato com prazo; o botão vira "Faltam 11" depois da primeira entrega. Tocar de novo: cancela e mostra a multa.
11. Com duas portas de doca construídas, um pedido avulso mostra um prazo menor no aviso.

16b. Trânsito: carros andam nas avenidas pela faixa da direita, voltam pela outra faixa no fim da rua, não empurram o jogador e não ficam em cima dos carros estacionados. Conferir FPS no celular (botão de desempenho).

## 2c. Marca da empresa (fila 25)

17. Painel da empresa (🏪) > aba **Marca**: digitar um nome, escolher uma cor e Salvar. Aviso "Marca salva". A placa do terreno passa a mostrar o nome.
18. Construir > Decoração: **Letreiro da marca** e **Totem da marca**. Em até 3 s mostram o nome na cor escolhida, legível de frente.
19. Tentar um nome com palavrão: deve ser recusado pelo filtro, sem mudar a marca. Outro jogador vê o mesmo nome filtrado.

20. Aba Marca > Divulgação: comprar Panfletos. O saldo cai $300 uma vez; o botão fica dourado com os minutos restantes; o título mostra +20%. Tocar de novo não cobra. Construir um Outdoor: aparece com a marca e luzes; o percentual sobe.

21. Construir > Decoração: varal de luzes, refletor de chão, canteiro, cerca viva, palmeira, chafariz, neon. De dia as luzes ficam apagadas; ao entardecer acendem junto com os postes (combina com o passo 2 da cena).

22. Finanças (📊): gráfico com barras verdes (entradas) e vermelhas (saídas) a cada 10 min; comprar algo faz a barra vermelha da faixa atual subir.

23. Finanças: botão de empréstimo. Pegar: saldo sobe uma vez; o texto mostra dívida e parcela. Esperar 1 min com saldo: cai uma parcela. Quitar: dívida zera.

24. Botão 🔧 (ou F1): trocar para English. Painéis, placas da cidade e avisos mudam na hora. Voltar para Português. Testar atalhos H, B, K, L, P, J a pé e conferir que digitar no nome da marca não abre painéis.

25. Clientes: conferir variedade (cabelo, boné, chapéu, bolsa, alturas) e que nada atravessa a cabeça de forma estranha ou cai no chão. Funcionários de caixa, estoque e reposição usam boné da cor da camisa.

## 3. Segmentos novos (detalhe em docs/qa/v50-e/ROTEIRO.md)

12. Açaí, sorvete, lanches, concessionária, oficina, moda (provador), joalheria (kits), eletrônicos (lacrado vem do depósito), cinema, hotel, academia.

## 4. Pendências antigas

13. Reteste v50-a/b, v50-c, v50-d e shopping (ver CHANGELOG para o que mudou).

## 2b. Cidade (fila 24)

14. Mapa grande (M): nomes dos bairros aparecem por baixo, discretos; hospital, escola, delegacia, bombeiros e mercado municipal aparecem como prédios. Tocar num deles: o destino mostra nome e endereço.
15. Andar pelas avenidas: placas verdes com o nome da rua; na entrada de cada bairro, placa "Bem-vindo a ...". Conferir que nenhuma placa fica dentro de prédio, casa ou rua.
16. Placa do terreno: rodapé com endereço, bairro e zona.
