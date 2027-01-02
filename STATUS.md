# Status do projeto

Atualizado em 2027-01-01.

## Frentes em paralelo e nova diretriz (2026-12-29 15:06 UTC)

- Diretriz de infraestrutura, acessibilidade, estacionamentos verticais e monetização: texto integral em docs/prompts/DIRETRIZ_2026-12-29_INFRA.md. Ela tira o limite de 40 vagas (a curva aprovada continua) e pede vagas em qualquer andar, asfalto funcional, 3 blocos de manobra, rampas, rede de navegação, regra universal de acesso, avisos e Diagnóstico, loja premium e pacotes de dinheiro em simulação. Cobrança real continua desligada.
- Quem cuida de quê, como mandar código e como mudar o perfil sem colisão: docs/FRENTES.md.
- Prioridades imediatas da integração: geladeiras vazias (feito em c35a59d), clientes amontoados na entrada, caminho até o caixa, carros chegando às vagas, shopping vazio visto de cima, cenas de teste pendentes, 200 clientes com medidor separado (simulados, desenhados, em atividade comercial).

## Máquinas automáticas (frente própria, 2027-01-01)

- Base única e 11 máquinas de venda: implementadas e com testes automáticos (regra, perfil e servidor). Falta ver na tela (roteiro docs/qa/v50-maquinas/ROTEIRO.md).
- Auditoria das decorações que podem ganhar função e simulação do ganho: docs/MACHINES.md. Energia e manutenção desligadas até o Breno decidir.
- Caixa de autoatendimento e totem de pedidos: implementados e com testes automáticos. Falta ver na tela (roteiro 0mq, passos 13 a 16).
- Entretenimento por ficha (13 peças que já existiam) e máquina de pelúcia sem sorteio: implementados e com testes automáticos. Falta ver na tela (roteiro 0mr, docs/qa/v50-maquinas/ROTEIRO_FICHAS.md).
- Próximo: bilheteria com totem de ingressos e brinquedos de parque com lotação. O totem de estacionamento é da frente de ruas e vagas.

## Açaiteria (frente de máquinas, 2027-01-02)

- Tamanhos, sabores, complementos, estoque por volume e cardápio configurável: implementados e com testes automáticos. Falta ver na tela (docs/qa/v50-acai/ROTEIRO.md).
- Simulação (`lune run tools/acai_sim`, 1 caixa e 1 estação cheia): lucro bruto de $57 para $63 por minuto com o cardápio inteiro. Não inclui salário nem custo de loja aberta.
- Falta: equipamentos extras (balança, liquidificador, dispensadores com função).

## Marcas próprias e Big Açaí (frente própria, dona também da açaiteria, 2027-01-02)

- Registro de marcas, 12 peças Big Açaí, produtos especiais, copo em camadas, embalagens por marca, atendente de açaí, uniforme da marca, fachada, veículos estacionados e rótulos das marcas fictícias, embalagens de roupas, calçados, ferramentas e autopeças: implementados e com testes automáticos. Visto na tela (c9cbdf1, Studio): peças "marca acai" no Construir e marca embaixo da miniatura no Fornecedor. Falta ver o resto de perto, pela "Vitrine das marcas" do painel Dev (docs/qa/v50-marcas/ROTEIRO.md).
- Marca real só no Studio; na TESTE e na produção aparece a fictícia Casa Roxa. Liberar a TESTE e enviar a logomarca esperam o Breno.
- Regras, estado e próximos passos: docs/BRANDS.md.

## Padaria (frente de máquinas, 2027-01-02)

- Ingredientes, fornos, fornadas, padeiro, vitrine, venda e painel: implementados e com testes automáticos (regra, perfil e servidor). Falta ver na tela (docs/qa/v50-padaria/ROTEIRO.md).
- Corrigido: fornadas sem vitrine travavam os fornos do shopping de teste. Falta ver na tela (passos 16 e 17 do mesmo roteiro).
- Receita das fornadas na Padaria, duas estantes a mais no shopping e depósito no 3º piso: falta ver na tela (passos 18 a 20).
- Simulação (`lune run tools/bakery_sim`): até $50 por minuto depois do padeiro, na faixa da açaiteria. Ver docs/BAKERY.md, com o que falta.

## Ruas, vagas e rampas (frente própria, 2026-12-29)

- Parte 1, asfalto e manobra: implementada e com testes automáticos. Falta ver na tela (holograma da vaga girando e mudando de andar, aba "Ruas" no celular, estacionamento novo do shopping).
- Parte 2, compra das vagas (perfil v11): implementada e com testes automáticos. Falta ver na tela (preço no catálogo, segundo toque para comprar, "Grátis (n guardadas)"). `SpotLogic.capacity(vagas funcionando)` dá o teto de clientes, mas ainda não está ligado ao movimento da loja.
- Parte 3, acesso dos objetos e Diagnóstico da empresa: implementados e com testes automáticos. Falta ver na tela (⚠, botão à direita, painel, cartão e marcas no terreno, no computador e no celular). Expositores, caixas e estações saem de `ShopService.servableLayout`. Hotel, academia, cinema, oficina, concessionária, banco e lojas do shopping leem `AccessService.inoperative` no próprio passo: não recebem gente nova, terminam quem já atendem e não perdem carro, contrato nem dinheiro (a planta inteira continua no reconcile deles). Rede sem degraus (`Access.stepFree`, por elevador) cobre cadeira de rodas e carrinho de carga: andar com objetos em uso e só escada ganha o aviso "Andares sem elevador", sem parar nada. Os funcionários ainda não usam carrinho nem escolhem o elevador por causa dela.
- Parte 4, rampas e vagas em qualquer andar: implementadas e com testes automáticos (rota até o 2º e o 3º andar). Falta ver na tela o carro subindo, a rampa por fora e o holograma das duas bocas.
- Sinalização de garagem (faixa, setas, lombada, cancela, espelho, placas, luz): implementada e com testes automáticos de passagem. O giro da cancela roda só no aparelho e não tem teste automático. Já colocada no shopping. Falta ver na tela (roteiro 0rs).
- Drive-thru, ciclo básico (Config/DriveThru, Logic/DriveThruLogic, DriveThruService, DriveThruController): implementado e com testes automáticos. Chave opcional `shop.drive`, sem versão nova do perfil. Os carros do drive-thru são movimento extra (até 2 por minuto com 4 opções no cardápio), não tiram clientes do salão. Falta ver na tela (roteiro 0dt). Ainda não feito da seção 10 da diretriz: área de espera separada, sinalização própria e salão ligado à mesma cozinha com prioridade.
- Posto de combustível, ciclo básico (Config/Fuel, Logic/FuelLogic, FuelService, FuelController): implementado e com testes automáticos. Chave opcional `shop.fuel`, sem versão nova do perfil. Falta ver na tela (roteiro 0ps). Segunda parte feita e testada no servidor, sem ver na tela (roteiro 0px): recarga elétrica, calibrador, lavagem automática, cobertura, totem de preços e frentista (simulação em docs/FUEL.md). Ainda não feito da seção 5 da diretriz: Etanol e diesel feitos depois (roteiro 0pd). Aspirador e conveniência feitos (roteiro 0pv), sem ver na tela. Gerente e venda de óleo feitos (roteiro 0pg), sem ver na tela. Faltam bomba de caminhão e área de descanso.
- Estacionamento pago (Config/PaidParking, Logic/ParkingFee, PaidParkingService, ParkingController): implementado e com testes automáticos. Chave opcional `shop.parking`, sem versão nova do perfil. Painel visto na tela em bff8b9c. Os carros dos clientes não chegavam (defeito de c03cb50, corrigido); falta ver carros e receita (roteiro 0ep, passo 3b).
- Expansões do terreno (agora nesta frente): estado e ritmo das compras em docs/EXPANSION_AUDIT.md. Falta ver na tela (roteiro 0et).
- Falta nesta frente: ver na tela o carro saindo pela rampa de descida (já implementado), caminhões nas rampas, funcionário com carrinho usando a rede sem degraus, subsolo. O shopping demonstrativo já tem 40 vagas, 9 delas no segundo piso (x 20..31, z 4..39); falta ver na tela.
- Já dá para usar: `Parking.find` (rota com `f`), `Parking.survey` (estado e motivo de cada vaga).

## Fornecedor e compras (frente própria, 2027-01-01)

- Implementado e com testes automáticos: categorias (Config/SupplyTree), busca e filtros (Logic/SupplyIndex), compra por unidade e três modos (Logic/OrderLogic, SupplyService), caderno de compras no perfil (Logic/SupplyBook, chave opcional `supply`, sem versão nova), caixas abertas na doca e no veículo (`shop.dockOpen`, `shop.cargoOpen`), pedidos esperando no centro (`shop.orders`), rota pelas ruas (Logic/RoadRoute) e passos da retirada (Logic/PickupGuide).
- Telas em client/Supply, conferidas só na prévia de layout (PC, celular e tablet). Falta ver tudo no Roblox: docs/qa/v50-fornecedor/ROTEIRO.md.
- O caminhão de entrega é desenhado no aparelho de quem comprou: os outros jogadores não o veem, e ele não desvia de obstáculos.
- Produto novo entra sozinho na árvore pelo nome; o que não casa cai em "Outros" e o SupplyIndexSpec acusa quando passa de 2%.

## Limite de itens por terreno (2027-01-02)

🟡 10.000 itens (era 1.500) e 50.000 peças 3D por terreno, prontos no código e com testes. Medidas e limites reais em docs/ITEM_LIMIT.md. Falta medir no PC e no celular: docs/qa/v50-limite/ROTEIRO.md.

## O que falta para a V50 (lista curta, 2026-12-29)

**Diretriz de qualidade do Breno (2026-12-29 11:26), na fila em rodadas pequenas publicadas na TESTE, com levas de decorações entre elas:**
1. Objetos de uso constante: paredes, pisos, portas, balcões, computadores, caixas registradoras, prateleiras, geladeiras, mesas e veículos. Rever um por um com mais detalhe, materiais e proporção.
2. NPCs:
   - Já existe: aparência variada (NpcStyle com roupa, pele, cabelo, chapéu e bolsa), boné por função, braços posicionados por código e carregar caixa.
   - Falta: rostos, uniforme por função, cesta, carrinho e sacola, cliente olhando e pegando produto, funcionário mexendo em equipamento.
   - As animações dependem de serem publicadas na conta do Breno (Sounds.ANIMATIONS está em 0).
3. Efeitos e ambientação:
   - Já existe: efeito de venda com valor, comemoração de nível, sons (0bk e 0bl), portas automáticas, decorações animadas e luzes ao entardecer.
   - Falta: geladeiras e máquinas animadas, rodas girando, setas e lanternas nos veículos, iluminação comercial embutida e fachadas.
4. Interface: revisão completa, com ícones, miniaturas, abrir e fechar animados, organização dos menus, gráficos e responsividade.
5. Empreendimento demonstrativo, prioridade do Breno: planta e lacunas em docs/DEMO_MALL_PLAN.md. É montado pelas mesmas regras de construção (devBuild, só em DEV e TESTE).
6. Diretriz complementar de realismo (Breno, 2026-12-29 08:38 BRT). Texto integral em docs/prompts/DIRETRIZES_2026-12-29.md; plano em docs/REALISM_PLAN.md. Rodadas:
   - R1: compra inteira no supermercado do térreo (unidade por unidade, cesta, esteira, reposição progressiva).
   - R2: carrinho e carro na vaga.
   - R3: doca.
   - R4: funcionários.
   - R5: segmentos.
   - R6: ambiente.
   A cada rodada, medir de novo com o roteiro 0bn.
7. Recompensas, retenção, eventos e diamantes (Breno, 2026-12-29 08:45 BRT). Plano em docs/REWARDS_PLAN.md. Entra depois da R1:
   - P1: base no servidor. FEITA (testes automáticos).
   - P2: painel do presente. FEITA (testes automáticos e prévia de layout); falta ver no Roblox, roteiro 0rw.
   - P3: eventos e códigos oficiais.
   - P4: diamantes com histórico e painel administrativo.
   Eventos sazonais, códigos oficiais e histórico de diamantes FEITOS em código (roteiro 0ev); falta ver no Roblox.
   Painel administrativo FEITO em código (roteiro 0ad), fechado na produção.
   Loja premium em simulação FEITA em código (roteiro 0lj); cobrança real desligada. Pacotes com a regra oficial do Breno (docs/CASH_PACKS.md). Falta ver no Roblox.
   Menu de gráficos e volumes FEITO em código (roteiro 0gx); falta ver no Roblox.
   Revisão da interface FEITA em código (roteiro 0if): Finanças, Minha empresa, Fornecedor, ícones do menu e animação de abrir. Falta ver no Roblox. Construir ganhou alvos de toque maiores e ícones próprios nas ferramentas. Câmera livre e devolução integral ao retirar FEITAS em código (roteiro 0cm). Não haverá inventário de construção. Catálogo em níveis, variações, busca e filtros FEITOS em código (roteiro 0ct); peça nova precisa de etiqueta em Config/CatalogTags ou no campo `tags`. Ficha com modelo que gira e pastas de favoritos FEITAS em código (roteiro 0fp). Mapa com lista de destinos FEITO em código (roteiro 0mp). (Diretriz do Construir: docs/prompts/DIRETRIZ_2026-12-29_CONSTRUIR.md). Tudo o que falta ver desta frente: docs/qa/v50-interface/ROTEIRO_PC.md.
   Equipamentos novos dos negócios, leva 1 (Config/SegmentKits, 25 peças de supermercado, restaurante, banco e balcões): feitos em código, com testes, e no main. Leva 2 (18 peças de cafeteria, sorveteria, roupas, joalheria e eletrônicos): feita em código, com testes. Falta ver as duas no Roblox (roteiros 0sk e 0sl). Próximas levas: concessionária, oficina, hotel e escritório, sem cinema, academia e praça de alimentação, que são da integração.
8. Multidão em grande escala (Breno, 2026-12-29: "100 clientes, teto 200"). Plano em docs/CROWD_SCALE_PLAN.md:
   - servidor só com dados e reservas, trajetos interpolados em cada aparelho;
   - bonecos simples ao longe e limite por aparelho;
   - teto por servidor para vários jogadores;
   - presença separada de demanda na economia.
   O botão de lotação do sandbox já vai até 200 (c6fefba). O jogo normal fica em 12 até a medição.
   C2 feita atrás da chave Store.CROWD_ON_DEVICE (desligada); no Modo de teste o botão "Bonecos: no aparelho (C2)" liga. Falta medir no 0bn (PC e celular) com a chave ligada. Detalhes no plano.
9. Progressão por estacionamento e otimização em grande escala (Breno, 2026-12-29 09:33 BRT; texto em docs/prompts/DIRETRIZES_2026-12-29.md §4, resumo no GDD). Ordem combinada:
   1. Correções da seção 18 (geladeiras feitas em a19ad1b; caixa com esteira feito) e o resto da R1.
   2. C2 da multidão e a causa dos 168 bonecos no teste de 200. Até as vagas entrarem, a TESTE pode ir a 60 clientes.
   3. Simulador de progressão (perfis gratuito/VIP/multiplicadores, sessões de 15 min a 4 h, 7 a 365 dias). Curva das vagas a partir da 4ª só depois dele, levada ao Breno antes de fixar.
   4. Vagas: desbloqueio permanente separado da vaga física, capacidade só com vaga acessível, migração sem cobrança retroativa. Depois ruas internas e placas, veículos, indicadores e menu gráfico.
   5. Robux: só estrutura desligada. Nada de produto criado, cobrança ativa ou produção.
   A política dos diamantes já vale: nenhuma fonte comum. Conferido que o código não concede nenhum; o GDD foi corrigido.

**Só código (segue sem ninguém):**
- Decorações: 305 de 400 (levas de 8, uma por conferência nos quadros; D18 conferida no QA 0bj, D19 entregue, quadros BW/BX/BY/BZ no roteiro 0bm).
- Produtos: 5.025 SKUs, meta da V50 cumprida (lotes L01 a L12, nomes e preços coerentes).
- Capítulo 23 restante: agenda e espera na doca compartilhada (B10, depende de unidades separadas no mesmo terreno). Feitos: endereço de depósito com etiqueta e zonas (12.4) e depósito cheio → área de recebimento da doca, com estoquista guardando depois (12.5); roteiro 0aq.
- Segmentos parte 2 e personalização no balcão: feitos (mecânico na oficina, faxineiro já cobre academia e hotel; cardápio das estações de receita pelo jogador; roteiro 0ar). Recepcionista, vendedor e bilheteiro feitos (opcionais: melhoram o atendimento, os negócios seguem sem eles; roteiro 0as).

**Depende da tela (Studio/PC, roteiro único):**
- Retestes 0ad a 0am (frota com carroceria, conta-gotas, retirada em viagens, cena piloto, doca animada, 0ak do QA 0ac, produtos fixos que somem, efeito de carga).
- Quadros BW/BX/BY/BZ da D19 vistos na tela (roteiro 0bm), depósito endereçado (0aq).
- Roteiro 0bj: animações das decorações, placa #EMPIRE e barco maior.
- Roteiro 0ao: correções do QA 0ak (Selecionar vários na barra de cima, Salvar cor com aviso, picape em frente à doca) e 7 botões de cena no Modo de teste.
- Ainda sem teste (as cenas do 0ao levam direto a cada uma): 0y semáforos, 0z shopping, cinema durante uma sessão, placas em inglês no mundo, 0i 2-3 (oficina esperando peça), visual dos uniformes.
- Sons A19: áudios auditados escolhidos no PC.

**Depende do celular:**
- Medição da cena piloto (0ai): fps, memória e peças com o 📊 parado na esquina, antes de ampliar a biblioteca (fila 17).
- Construir por toque: selecionar vários (0af), conta-gotas e cores salvas (0ag), tamanho da letra nos painéis.

**Depende de dois jogadores:**
- Visita a outra empresa (clientes, prompts e portas só do dono), concorrência na escolha dos NPCs entre duas lojas próximas, uso do elevador por visitante, códigos e saldo separados, nenhuma ação no terreno alheio (a fumaça cobre com 2 servidores simulados; falta ver no app).

**Depende do Breno:**
- Autorização para produção e para monetização real. (Administrador: a conta do Breno foi incluída em 2026-12-29, com autorização dele, e vale só na TESTE privada.)

## Ponto de retomada (2026-12-28, decisão do Breno)

- **Meta inicial de decorações: 400 de alta qualidade** (2.000 fica como objetivo futuro). Aproveitar os recursos gratuitos e auditados da Creator Store: lista em `docs/qa/ROTEIRO_ASSETS.md` (a thread do PC importa pelo Studio).
- **Prioridade agora**: qualidade visual, animações, efeitos sonoros, inteligência dos funcionários, funcionamento dos estabelecimentos e experiência de jogo. Lotes novos de produtos ficam para depois (catálogo em 1.636 SKUs).
- Feito: sons por chave em `Config/Sounds.luau` com som embutido de reserva (venda, bipe, portas, Construir, avisos, cliques, abrir painel), ambientes em laço quando houver id, Efeitos/Ambiente liga e desliga nas Configurações; vagas de assets ligadas ao catálogo (freezer, ATM, porta-palete, palete, carrinho, toldo, vaso). Painéis sem onHide agora fecham (falha do reteste 0g, `ModalSpec`).
- Funcionários: dois repositores nunca vão ao mesmo expositor e dois estoquistas não planejam a mesma caixa (reserva de destino, 12.8); produto que clientes procuraram e não acharam é reposto primeiro (sim.demand); repositor e faxineiro sem tarefa fazem ronda pelos expositores. Efeitos: brilho dourado na venda e confete ao subir de nível ou concluir missão.
- QA bloco 6: caminho com folga 2,2 (cai para 1,6 só se não houver outra rota, então portas simples continuam valendo) e replanejamento com folga maior quando trava; após 3 desistências seguidas, aviso "caminho bloqueado" com marca vermelha no ponto (intervalo de 2 min). Letreiro da oficina diz quais peças faltam; repositor não leva ao expositor peça que ordem aberta espera. Avisos de interação traduzidos no cliente de quem olha (Logic/PromptText + PromptController; PromptTextSpec barra texto fixo).
- QA bloco 7: espectadores do cinema na sessão em exibição (CinemaLogic.showing); alunos vão ao aparelho do pátio pela rota do caminho (sem forçar a porta da loja); menu lateral não volta com outro painel aberto (setFocus respeita Modal.anyOpen); nome de rua longe dos rótulos dos prédios públicos; contador Played_<chave> no SoundService para o QA conferir sons.
- Creator Store, leva 1: 7 modelos em uso (registro em `docs/qa/ROTEIRO_ASSETS.md`, seção 7). Vistos no Studio em modo de edição, de dia e de noite; falta ver em jogo. A seguir: geladeira, gôndola, cesta, carros e sons.
- Decorações: +20 formas novas (luminária de chão, pufe, mesa de apoio, biombo, porta-guarda-chuva, revisteiro, máquina de chicletes, fliperama, máquina de pelúcia, bebedouro, manequim, pilha de cestas, caixotes, barril, bebedouro de pássaros, espreguiçadeira, balanço, caixa de areia, fogueira, lanterna de pedra): 73 no total, meta 400.
- Decorações: +40 formas novas em duas levas (globo, luneta, bateria, violão, jukebox, carrinhos de pipoca e cachorro-quente, balões, presentes, cone, cavalete, pneus, carrinho de ferramentas, escada, carrinho de mão, casinha de cachorro, casinha de pássaro, busto, estante de plantas, seta de neon; cavalete de giz, mural, cofre, carrinho de moedinha, cabine de fotos, totem, recarga de celular, carregador elétrico, bicicleta, patinete, moto, ponto de ônibus, silos de granel, banca de frutas, troféus, antena antifurto, organizador de fila, piso molhado, expositor de papelão, caixa térmica): 113 no total, meta 400.
- Decorações: +40 formas novas (escritório e palco: puff saco, cadeira de balanço, cadeira de escritório, arquivo, impressora, quadro branco, tela de projeção, púlpito, microfone, caixa de som, cabine de DJ, globo espelhado, espelho, poltrona de massagem, álcool em gel, primeiros socorros, extintor, banco de sapatos, malas, bonsai; jardim e pátio: pergolado, gazebo, arco de flores, pedras, anão de jardim, poço, moinho, feno, lenha, piquenique, churrasqueira, rede, barraca, laguinho, poste clássico, jardim vertical, jardim zen, relógio de sol, cata-vento, carrinho de flores): 153 no total, meta 400.
- Segmentos de ponta a ponta: hóspedes visíveis nos quartos ocupados do hotel; visitantes do shopping passeiam por até duas lojas alugadas (no máximo 6 ao mesmo tempo); interessados da concessionária aparecem ao lado do carro enquanto olham e testam; cliente do caixa eletrônico vai pela rota livre (terminal na fachada não passa pela loja).
- Gestos e efeitos: funcionário do caixa faz o gesto de passar o item a cada venda, repositor alcança a prateleira e faxineiro passa o pano ao chegar (atributos Gesture/GestureAt, braços animados no cliente pelo CharacterController); entrega na doca levanta poeira e toca a porta de aço no lugar.
- Gerente (13.3, ManagerLogic): a cada 45 s aponta o gargalo mais urgente em frase simples com números conferíveis (expositores vazios com caixas guardadas e sem repositor, caixas paradas na doca, depósito cheio, fila longa com caixa sem atendente, produto procurado por 3+ clientes que não existe na empresa, lugares sujos sem faxineiro); o mesmo aviso só repete após 5 min.
- Tutorial dos primeiros 30 minutos (cap. 4, TutorialLogic): 9 passos (construir, nome da empresa, balcão, expositor, mercadoria, abastecer, abrir, primeira venda, contratar), com "Passo N de 9"; reconhece o que já foi feito (confere a cada 2 s e pula passos cumpridos), botão Pular e "Retomar tutorial" em Ajustes (volta ao primeiro passo que falta). Ao voltar ao jogo o jogador já nasce no próprio território (EstateService.teleportHome). Falta ver na tela (roteiro 0n/0o).
- Visitantes (13.5): perfis fixos pelo id (Store.VISITORS: 5/8 com lista, 1/8 só olha e compra só por impulso, 1/8 retirada rápida com 1 item e metade da paciência, 1/8 habitual com paciência 1,5×); toda saída sem compra tem motivo verificável (missing com o produto, browse, queueFull, slowQueue, noCheckout, noCabin, blocked) no evento e em sim.exits; o cliente mostra um balão curto na cabeça de quem sai ("Não achei Arroz...", "Demorou demais na fila!") no idioma de quem olha; o gerente avisa quando 3+ saem pelo mesmo motivo resolvível (fila, sem caixa, provador, caminho). Simulação econômica de 2 h sem mudança (690 vendas).
- Banco parte 2 (fila 20): carro-forte a cada 3 min repõe sozinho os terminais com menos de $4.000 ou papel baixo, com dinheiro do cofre (BankLogic.transportPlan; custódia continua fechando), cobrando $150 da empresa banco antes (id bankcit_*); sem saldo para a taxa ou com cofre vazio, não passa e não cobra. Aviso "Carro-forte reabasteceu N terminal(is)..." e linha "Carro-forte" em Finanças. Ainda falta: senha/espera sentada e bonecos da equipe do banco (precisam de tela).
- Fila 12: copiar grupo (CopyItems, BuildLogic.validateCopyGroup): a seleção é copiada ao lado (+X, largura do grupo), tudo ou nada, sem encostar no original, preço de tabela de cada item numa única cobrança (id buildcopy_*); cor, material e detalhe vão junto. Tecla V ou botão "Copiar" no centro do direcional.
- 13.1 Equipe com nome (StaffLogic, shop.crew/shop.staffSeq, sem mudar a versão do perfil): 3 candidatos por função (iniciante 85%, experiente 100%, veterano 125% de velocidade), salário proporcional à velocidade, nomes fictícios, outros candidatos a cada contratação; perfis antigos viram equipe "experiente" com o mesmo salário; demitir pelo índice passa a tarefa reservada para o colega que fica no posto. Painel Minha empresa > Contratar mostra equipe e candidatos.
- Banco: senha no guichê (BankLogic.takeTicket/queueStep, só na sessão; dinheiro só muda no atendimento): um atendimento por guichê a cada 8 s, quem espera sentado (banco, banco de jardim ou sofá da planta, 2 lugares por peça) aguenta 90 s em vez de 45 s, fila de até 12; balões "Senha N" e "Senha N: minha vez!"; desistências contam para o aviso do gerente.
- QA 0k (parcial, 6 de 100 vistas): toda recusa no Construir mostra o motivo em vermelho junto do fantasma e no clique (com som de erro), inclusive ponteiro fora do território (antes a grade prendia o fantasma na borda e o clique não fazia nada); identificação "Empire Tycoon Inc. · ambiente · rev." foi para o topo ao centro e some no Construir; fogueira e sua luz acendem só à noite (Fire com atributo Night); bebedouro virou de coluna (base, coluna, cuba redonda, bico e botão). Os ladrilhos claros lisos são as parcelas próprias sem piso (cor OWNED_COLOR do EstateService): colocar ali é permitido pelas regras (testes de unidade); o motivo da recusa vista no Studio agora aparece na tela para fecharmos a causa.
- Fila 16: gôndola com vários produtos: a gôndola larga tem 2 seções de 48 (Store.DISPLAYS.sections), cada uma com o seu produto, produto fixo e reposição própria (pids lógicos "pid-s1", "pid-s2" via ShopLogic.sectionPid/splitPid/displayOf; a planta continua com um item). O aviso Repor da peça escolhe a seção do produto da mão ou a primeira vazia; clientes e repositores param na frente da sua seção; placa mostra as duas; custo de loja aberta conta a peça uma vez. Prateleira larga antiga (antes de 1 produto) devolve a mercadoria ao depósito na primeira conferência (caixas inteiras + caixa aberta, nada some).
- Fila 23: motoristas da frota (DriverLogic, shop.drivers): botão "Motorista" no cartão do produto põe um motorista no maior veículo próprio que não está em uso; ele repete viagens ao CD com a caçamba cheia, preço de tabela (sem os +15%), ~110 s (picape) a ~131 s (caminhão) por viagem, uma viagem por vez (lote com d = veículo, chega pela doca como pedido); valida nível, espaço e saldo antes e não cobra se faltar (aviso a cada 5 min); salário $7/min por motorista; veículo com motorista não pode ser o ativo.
- QA 0k (24 de 100 vistas nas 4 rotações, relatório em docs/qa/v50-0k-lineup): todo item nasce "de dia" (luz Night apagada, peça NightGlow fosca) e o WorldService acende à noite; seta de neon, outdoor, mapa do ponto de ônibus e brasa da churrasqueira seguem a regra (fumaça fixa da churrasqueira saiu). Poltrona de massagem e gazebo refeitos; revisteiro em degraus de frente para +Z. CatalogSpec barra luz fora da regra da noite e detalhe de frente (tela, revista, bica, botão) escondido atrás de peça opaca vista de +Z. Falta ver os refeitos no quadro (roteiro 0w); depois, decorações novas em levas pequenas, cada uma pelo script de quadros.
- Decorações, leva D1 (+8, 161 no total, meta 400): banca de jornal, floreira, arandela, fonte de parede, planta pendente, potes de doces, quadro de cardápio, foguete de mola. Esperando os quadros (roteiro 0x) antes da leva D2.
- Fila 24 (parte 3): semáforos nos 2 cruzamentos em T da cidade (TrafficLogic.crossings acha cortes e pontas em T). Fase pelo relógio do servidor (verde 11 s, amarelo 3 s, 2 s de vermelho geral). Carros agora são simulados no cliente (stepCars): param na faixa de retenção, frenagem suave, fila com distância, não entram sem espaço do outro lado. TrafficLogicSpec simula 10 min da cidade e um X lotado: ninguém passa no vermelho, nenhuma batida, ninguém trava. Visual no roteiro 0y.
- Fila 21: áreas comuns do shopping (MallLogic.common, Store.MALL_COMMON). Para n unidades: bancos n/2, lixeiras n/3, plantas n/2, totem a partir de 2, banheiro a partir de 3, água a partir de 4. Conforto 0-100% muda as vendas dos lojistas (80%-120%) e o aluguel pedido nas propostas novas (90%-110%); o dono continua recebendo só aluguel + participação. Custo comum (manutenção por peça) cobrado a cada minuto com id mallcommon_*; aviso do que falta a cada 10 min; totem mostra conforto e o que falta. Item novo: Banheiros acessíveis. Visual no roteiro 0z.
- 13.6 Uniformes (UniformLogic, shop.uniforms, remote SetUniform validado): peça (avental, colete, camisa social, macacão), 8 cores, boné opcional; crachá com símbolo de forma própria por função (moeda, caixa, seta, gota). Vale na hora para a equipe em campo. Visual no roteiro 0aa.
- QA 0k2/0w corrigido: aviso de ocupado não aparece sobre o item recém-colocado; raio do Construir pelo viewport real; câmera do Construir confere teclas presas a cada quadro (e solta tudo ao perder o foco da janela); busca por palavras com acento/maiúscula (CatalogSearch + spec); "-$" no ponteiro; candidatos nunca repetem a equipe (StaffLogic.names). Decorações: poltrona bege, outdoor ilumina o painel, brasa com luz, gnomo maior, pufe, tela branca, rede larga, DJ fosco de dia. Modo de teste (DevTools "sandbox"): perfil só em memória com loja demo, oficina, cinema e academia; DataService.getProfile devolve a cópia e o DataStore só recebe o perfil verdadeiro (smoke confere); compras com Robux esperam até sair do modo. Holograma deslocado com o painel Saída: correção provável, falta reteste (0ac).
- Leva D1 aprovada nos quadros. Leva D2 (+8, 169 no total): mesa de xadrez, escultura abstrata, vaso de pedra, prateleira de parede, banco em volta da árvore, poste duplo, placa de direção, lixeiras de coleta seletiva; outdoor com refletores virados para o painel; foguete 1,6×. Frota: picape e van usam a carroceria da Creator Store sobre o chassi físico (VehicleService.buildPickup, roteiro 0ad).
- Fila 12: seleção de vários itens por toque (botão "Selecionar vários" no Mover). Fila 14: conta-gotas e "Minhas cores" no pincel (settings.sw, até 8, SaveSwatch/RemoveSwatch validados). Fila 23 (12.2): pedido de retirada até 60 caixas pago de uma vez; o que não cabe fica em shop.pickup, reserva espaço no depósito e é retirado em viagens com CollectPickup sem nova cobrança; um pedido grande por vez; estados "pago"/"em viagens" no Fornecedor (roteiro 0af-0ah). Fumaça: "peças saíram do depósito" (oficina) falhou 1 vez em 3 por sorteio; observar.
- Animação 12.3: lâmina da porta de doca sobe/desce no cliente (DoorController, atributo Lift; veículos com tag EmpireVehicle) com luz vermelha/verde. Fumaça da oficina: a lavagem não usa peças, o teste agora espera uma ordem com peças (era a falha intermitente).
- Lote L07: 127 famílias novas (arroz basmati/jasmim, feijões, massas, molhos, óleos, açúcares, farinhas, café, chás, biscoitos, chocolates, castanhas, enlatados, temperos, energético, águas, refrigerantes, queijos, iogurtes, leites, pizzas e lasanhas congeladas, limpeza, higiene, pet, papelaria, brinquedos, farmácia), 2.182 SKUs no total (meta 5.000).
- QA 0ac corrigido: aviso pós-colocação (motivo "blocked"), cinema do Modo de teste em sala com fileiras, NPCs sem estados de queda, botão "Selecionar vários" lido no InputBegan. Assets leva 2: itens novos fridge_drinks, fridge_dairy, shelf_store, shelf_grocery (originais ficam; os novos pesam 27-72 peças), cestas (basket_stack usa props.basket), caminhão baú da frota usa vehicles.truck automaticamente; etiquetas "$0.99" viram "$0,99". Loja de esquina com geladeiras/gôndola novas: 514 peças (orçamento 900).
- Lote L08: 137 famílias (salgadinhos, doces, chás, cereais, confeitaria, conservas, temperos, bebidas, queijos, congelados, casa, cuidados pessoais, pet, papelaria, brinquedos, farmácia), 2.613 SKUs no total. Expositores com modelo da Creator Store escondem os produtos fixos conforme o estoque (StoreController.showGoods; roteiro 0al).
- Leva D3 (+8, 177 no total): relógio de rua, balizador luminoso, banco com floreiras, painel de cardápio, floreira em degraus, armário de encomendas, placa pendurada, aquecedor de varanda. Prateleira de parede vira "Prateleira em postes" (de pé sem parede). Outdoor/letreiros/totem da marca: a SurfaceGui da placa ignora a luz do mundo (LightInfluence 0) com fundo de painel iluminado, então a placa brilha à noite sem depender dos refletores. Lote L09: 133 famílias, 2.977 SKUs.
- Próximo: funcionários mais espertos (prioridades, pausas, reação a fila), estabelecimentos dos segmentos funcionando de ponta a ponta, animações e efeitos visuais (partículas na venda, nível, entrega), depois decorações novas até 400.

## V50 em andamento (guia: docs/prompts/PROMPT_MESTRE_V50.txt)

- Fila do capítulo 23: feitos em código 04 (caixa parcial), 06 parcial (pagamento só no balcão), 09 parcial (aviso no Construir), 13 parcial (troca parede→janela), 14 parcial (acabamentos). Nome Empire Tycoon Inc.
- Fila 07 parcial: tarefas do estoquista/repositor com plano + aplicação na chegada (ShopService rt.jobs, timeout 45 s).
- Fila 05/06 parcial: espera do cliente nas prateleiras (holdTag) e portas automáticas (DoorController, tag EmpireAutoDoor/EmpireWalker).
- Fila 08/12 parcial: braços dos NPCs com caixa; desfazer/refazer, retângulo de piso e pincel de pintar/vender no Construir. Seleção em grupo + mover em grupo feitos (MoveItems). Falta na 12: seleção por toque no celular, copiar grupo.
- Fila 09 parcial (hologramas com rótulo e aviso por função) e 14 (54 módulos estruturais; editor de canais por peça ainda falta).
- Pintura por canal (PaintAccent, entry.a) e busca no catálogo feitos. Fila 16: favoritos e produto fixo por expositor feitos (gôndola mista multi-SKU ainda não).
- Verificado: 167 testes de unidade, fumaça 126 ok. Visual **ainda não visto no Studio**.
- Fila 18: cafeteria junto do varejo feita (Products.SEGMENTS, byProduct na venda, relatório por negócio no painel). QA v50-a corrigido em d62dc5b.
- Fila 15: andares sem escada ficam fora da venda (a9eec91); elevador com cabine, fila, portas e desembarque validado (A12) feito.
- Roteiro único testado no PC em 28/12 (6c9ff9e a 629d94f, app rev. 61 e 62): docs/qa/RELATORIO_UNICO.md. A retestar na tela: bloco 5 (10cca32). Aberto: painéis se empilham pelos atalhos. Pendente: 2 jogadores, celular, demo em perfil novo.
- QA visual de 28/12 (ca570db a 8fc48ba, app na rev. 25): docs/qa/v50-a e docs/qa/v50-b. Correções dos defeitos em 0cb931f, reteste visual a fazer. Pendente: 2 jogadores e demo em perfil novo.
- Decisão (reversível): visitante pode usar o elevador do território onde está; a cabine e a fila são do dono. Edição continua só do dono.
- Fila 16: lotes de SKUs (Config/ProductLots, 144 gerados, 160 no total) com validador; fornecedor com busca. Meta de 5.000 SKUs: acrescentar lotes L02+ com novas famílias.
- Pendente de ver no Studio/app (tela do PC da empresa bloqueada): reteste v50-a/b, v50-c (desempenho), v50-d (restaurante e banco).
- Fila 26: SKUs em lotes (L01, L02) = 280. Meta 5.000: seguir com L03+ (eletrônicos, moda, farmácia, papelaria, casa).
- Fila 22: açaiteria parte 1 feita — estação de açaí (Catalog acai_station, Store.STATIONS/STATION_CAP), 9 ingredientes no fornecedor (categoria "acai", estoque em ml/g/copos em shop.station[pid]), mão e repositor abastecem, clientes pedem copos 300/500/700 (com adicional às vezes), montagem atômica no pagamento com tamanho alternativo, venda no negócio "acai", estação vendida devolve unidades inteiras. Sorveteria (freezer de cubas: casquinha, copinho 2 bolas, sundae) e lanchonete (chapa: X-burger, X-salada, cachorro-quente; lanches comem na mesa se houver) usam as mesmas estações, com 16 ingredientes e remoções ("sem tomate"). Concessionária parte 1 feita (DealerLogic: vaga de exposição car_showcase, 4 modelos fictícios, compra para o pátio cobrada da empresa "dealer", reserva exclusiva, test-drive, venda única com id fixo, desistência registra desgaste, reserva esquecida expira; vaga removida devolve o custo). Oficina parte 1 feita (WorkshopLogic: box service_bay, 6 serviços tabelados, 6 autopeças vendáveis também na prateleira, peças presas à ordem no aceite e salvas no perfil, ordem sem peça espera sem ocupar box, cancelamento devolve peças sem cobrar, serviço pago uma vez). Moda parte 1 feita (araras e estante de calçados, 12 SKUs modelo×tamanho com fit, provador um por vez: quem não acha provador livre espera, peça devolvida volta à arara sem baixa, provador removido libera o cliente). Joalheria parte 1 feita (vitrine iluminada, 6 peças, kits presente/relógio: reserva tudo ou nada, baixa cada peça uma vez no pagamento, desistência devolve tudo sem criar cópia). Eletrônicos parte 1 feita (mesa de demonstração com 1 aparelho exposto que nunca é vendido; venda tira lacrado do depósito com reserva por produto; película e capa como acessórios). Cinema parte 1 feita (CinemaLogic: tela + fileiras de 6 poltronas, sessões venda→exibição→limpeza, reserva lado a lado exclusiva, reserva sem pagamento expira, ingresso entra uma vez, reembolso só antes do início; sessões vivem no servidor, dinheiro no livro-caixa). Hotel parte 1 feito (HotelLogic salvo em shop.hotel: quartos solteiro/duplo/suíte, reserva só de quarto livre e limpo, cartão novo no check-in, saída invalida a chave e deixa sujo, faxineiro ou dono arrumam, diárias pagas uma vez com id pelo cartão). Academia parte 1 feita (GymLogic: lotação = armários × 4, diária ou visita de plano fictício, um aluno por aparelho, aparelho sujo espera higienização pelo faxineiro ou pelo dono). Todos os segmentos do capítulo 8 têm parte 1.
- Fila 23 (logística) começou: contratos de fornecimento recorrente (ContractLogic, shop.contracts; botão "Contratar" no cartão do fornecedor = 1 caixa a cada 10 min; +5% em vez de 15%; ciclo sem saldo/espaço é pulado sem cobrar; 3 falhas suspendem; ciclos perdidos não acumulam). Fila 26: lote L03 (papelaria, brinquedos/esporte, farmácia, mercearia e bebidas extra, marcas fictícias novas) — 462 SKUs no total (387 de lotes), sem famílias repetidas. Fila 23: cada porta de doca extra acelera a entrega em 15% (até metade do tempo; StockLogic.deliverySeconds, vale para pedidos e contratos). Frota: picape (grátis, 12 cx), van de carga ($45.000, nível 5, 24 cx) e caminhão baú ($140.000, nível 10, 40 cx); compra no painel do fornecedor, troca só se a carga couber (FleetLogic, shop.fleet). Contrato com prazo: 12 entregas por +2% (botão "Prazo 12×"), termina sozinho, rescindir cobra multa de 10% do que faltava (id pela assinatura, shop.contractSeq). Não há variação de preço do fornecedor, então "preço fixo" ainda não se aplica. Próximo na 23: motoristas para usar a frota em paralelo. Fila 24 (parte 1): 8 bairros com nome (City.NEIGHBORHOODS, City.neighborhoodAt), 5 pontos de interesse novos (hospital, escola, delegacia, bombeiros, mercado municipal), endereço calculado para todo prédio público (placa na calçada e no destino do mapa), placas com nome de rua ao longo das avenidas, placas de boas-vindas dos bairros, nomes dos bairros no mapa grande e na placa do terreno. Roteiro único de QA: docs/qa/ROTEIRO_UNICO.md. Fila 25 (parte 1): marca da empresa (BrandService/BrandLogic, profile.brand): nome de 3 a 24 letras passa pelo filtro de texto do Roblox antes de salvar (censurado ou filtro fora do ar = não salva), 8 cores, aba "Marca" no painel da empresa, letreiro (brand_fascia) e totem (brand_pylon) com o nome, placa do terreno mostra a marca. Fila 25 (parte 2): divulgação (CampaignLogic, shop.campaigns): panfletos ($300, 10 min, +20%), rádio ($1.500, 20 min, +40%, nível 3), TV ($6.000, 30 min, +75%, nível 8), cobradas uma vez (id campaign_{uid}_{seq}); sinalização fixa soma bônus (letreiro +4%, totem +3%, outdoor +8%, até 2 de cada); teto 2×. Outdoor (billboard) iluminado com a marca. Botões na aba Marca. Fila 25 (parte 3): iluminação e paisagismo: varal de luzes, refletor de chão, canteiro de flores, cerca viva, palmeira, chafariz e neon decorativo; luzes dos itens construídos (atributos Night/NightGlow) acendem só ao entardecer, junto com os postes da cidade (WorldService.applyNight). Fila 27 (parte 1): gráfico de Finanças (FinanceLogic, profile.finance: entradas e saídas do saldo a cada 10 min, últimas 4 h, gravado em EconomyService.transact). Fila 27 (parte 2): falência recuperável = empréstimo de emergência do Banco Central (LoanLogic/LoanService, profile.loan): limite 10% do ganho real ($2.000 a $50.000), 10% de juros fixos, 20 parcelas automáticas por minuto só com saldo acima de $500, quitar sem multa; ids loan_/loanpay_ únicos. Botão no painel Finanças. Fila 27 (parte 3): 12 objetivos novos de médio e longo prazo no fim de Missions.LIST (marca, campanha, equipe, contrato, 2 e 4 segmentos, lucro $10 mil e $100 mil, nível 6 e 10, frota, 200 itens), com métricas novas em MissionLogic.measure. Custos compartilhados já existem (custo aberta por minuto e salários saem do saldo único). Fila 24 (parte 2): trânsito decorativo (TrafficLogic + TrafficController só no cliente): 40 carros em circuito nas 6 avenidas, mão à direita, posição pelo relógio do servidor (todos veem igual, sem rede), sem colisão, só os perto da câmera (700 studs) são calculados. Cruzamentos ainda sem semáforo (carros se atravessam na praça). Fila 28 (parte 1): painel Ajustes (botão 🔧 ao lado dos diamantes, ou F1): troca de idioma pelo jogador (SetLocale, salvo em settings.locale; placas e avisos seguem) e lista de atalhos; atalhos de teclado H/B/K/L/P/J (só a pé, ignorados com caixa de texto em foco). Sons dependem de áudio auditado escolhido no PC (não há como verificar licença daqui). Fila 28 (parte 2): aparência dos clientes NPC (NpcStyle, determinística pelo id): 10 cores de roupa, 5 tons de pele, 4 cabelos em 6 cores, boné ou chapéu, bolsa, altura e largura variadas, tudo com peças próprias; funcionários com boné da cor da função (menos faxineiro). Fila 29: auditoria automática (SecuritySpec): todo remote cliente->servidor tem um único ouvinte no SecurityService (limite + validação), nenhum OnServerEvent por fora, código de dinheiro de teste ausente de tudo que vai ao cliente; fumaça confere que um jogador não remove nem pinta itens do terreno de outro. Prompts de interação já conferem o dono. Edição cooperativa continua desligada (cada ação usa só o terreno de quem chama); nomes compartilháveis (marca) passam pelo filtro do Roblox. Fila 30: tests/specs/EconomySimSpec simula 2 h de uma loja inicial com as regras reais (reposição avulsa, custo de loja aberta, XP): lucro ~$600/h, nível 7 em 2 h, nível máximo só após ~340 h de loja aberta; divulgação +40% rende ~+45% de vendas. Vantagens pagas desligadas na simulação, nenhuma cobrança em Robux. Fila 31: medição de carga (10 lojas cheias, 45 clientes: ~0,06 ms de CPU por segundo de jogo no Lune; orçamento de peças já no PerformanceSpec), auditoria de vazamentos (LeakSpec: toda tabela por jogador no servidor/cliente é limpa na saída; nenhuma pendente), perfis antigos (migrações v1->v10 e campos novos criados sob demanda), falhas e reconexão (trava de sessão, queda do servidor, leitura falha, registro corrompido, volta em outro servidor) já cobertos por ProfileSessionSpec e pela fumaça. Fila 32: docs/qa/APENDICE_A.md liga cada cenário A01-A28 ao teste que o cobre; novo teste A03 (última unidade). Pendências reais: A19 sons (áudio auditado no PC) e A26 (catálogo rumo a 5.000 SKUs); partes visuais ficam no roteiro único. Fila 33: lote L04 (73 famílias, 902 SKUs no total). Correções do bloco 1 do QA no Studio: textos de letreiro/totem/caixa eletrônico/vaga usam a face Back (frente dos itens é +Z), texto claro em tela escura, cliente do banco sem nome interno, emojis novos demais trocados (IconSpec barra U+1FA70+ e o seletor de variação), entardecer com luz dourada 16h30-20h e noite que fecha às 20h30 com ambiente que deixa ver as fachadas (WorldService.skyFactors). Correções dos blocos 2 e 3 do QA: todo desbloqueio por nível usa o nível da empresa (ShopLogic.levelOf = shop.level; profile.progression.level nunca subia e travava van, rádio e produtos); Finanças e aba Marca com rolagem; letreiros da marca viram para a rua; caixa com a frente toda fechada por parede sai do layout dos clientes (BuildLogic.frontBlocked, ShopService.servableLayout; teste de unidade nos 4 giros e fumaça com paredes de verdade); mapa grande com nomes de prédios públicos acima dos terrenos, nomes de rua longe deles e bairros maiores; placa de rua 12 studs adiante do poste. Bloco 4 do QA: funcionário só desiste de uma tarefa se ficar 20 s sem avançar (ShopLogic.staffGiveUp; limite de segurança 240 s), e o MoveTo é repetido enquanto o boneco se aproxima (o Roblox corta MoveTo em 8 s; caminhos longos doca->depósito eram abandonados); céu do entardecer: a hora do jogo (atributo GameClock no Lighting) é convertida em hora do céu (WorldService.skyClock), 16h-19h36 do jogo anda devagar com o sol baixo visível e o pôr do sol vai até 21h; mapa grande com tarjas do tamanho do texto centradas no prédio e nomes de bairro num lugar livre de terrenos. Lote L05: 77 famílias novas (doces, grãos, bebidas vegetais, frios, congelados, casa, higiene, pet, papelaria, brinquedos, farmácia), 1.277 SKUs no total. Lote L06: 78 famílias (massas, temperos, conservas, padaria, sucos, queijos, congelados, utilidades, higiene, pet, papelaria, brinquedos, farmácia), 1.636 SKUs no total. Decorações: 17 itens novos com modelo próprio (lixeira, reciclagem, bicicletário, balizador, mesa com ombrelone, sofá de 3 lugares, poltrona, mesa de centro, estante, aquário, máquina de bebidas, cacto, cabideiro, cavalete, bebedouro, 2 tapetes) e mais 15 (toldo listrado, baia de carrinhos, banca de jornal, orelhão, mesa de piquenique, mastro com bandeira, caixa de correio, hidrante, árvore em vaso, relógio de chão, piano, rack com TV, banqueta, pedestal de exposição, escorregador): 53 decorações. Nota honesta: variações de cor/material não contam como decoração nova (o jogador já pinta e troca material), então a meta de 2.000 só sai com formas novas e assets auditados escolhidos no PC. Segmentos parte 2: público visível genérico (crowdVisuals): espectadores do cinema sentam na fileira durante a exibição (até 12 por sala) e saem no fim; alunos da academia aparecem como bonecos que vêm da rua até o aparelho e vão embora ao terminar (gymVisuals; só visual, cobrança continua na entrada). Bloco 5 do QA: estoquista prioriza peças que a oficina espera, depois produto que acabou e está num expositor, depois o que tem menos caixas (StockLogic.stockerPlan com urgent = WorkshopLogic.neededParts); aviso do pedido mostra o prazo exato (4 min 15 s com 2 docas); avisos do veículo falam "veículo" (van/caminhão); placas das prateleiras e avisos de repor mudam com o idioma; mapa com nomes curtos (map.short.*). Desempenho medido no PC (bloco 5): 49 fps, 16,6 ms médio, p95 24 ms, 649 MB, 18 NPCs, abaixo da meta de 60 fps no PC. Leitura: a mediana de 16,6 ms já é 60 fps (vsync); a média cai por picos (p95 24 ms), e o PC tinha ~250 MB livres (paginação pesa). Primeira medida: trânsito move os 40 carros com um único BulkMoveTo por quadro em vez de 40 PivotTo. Medir de novo no roteiro 0g; se os picos continuarem, olhar NPCs (humanoides replicados) e sombras. Painéis exclusivos (src/client/Modal.luau): Fornecedor, Minha empresa, mapa grande, Finanças, Ajustes e Códigos se registram; abrir um fecha o anterior (atalho ou botão) e o HUD só volta quando o último fecha. Bloco 5 (10cca32) pendente de reteste no Studio. A investigar: botão Fechar que às vezes não respondeu e app que fechou uma vez com avisos de memória (PC com ~250 MB livres); medir memória do cliente em sessão de 20 min (roteiro 0g). Próximo: resto do roteiro no Studio, desempenho no PC, mais lotes (meta 5.000), mais decorações, partes 2 dos outros segmentos (cinema com espectadores visíveis), 34, 35. Próximo: personalização no balcão pelo jogador (UI, precisa de QA visual), partes 2 dos segmentos (equipes por função, NPCs visíveis nos novos fluxos); personalização no balcão pelo jogador; depois 23.
- Fila 21 parte 1: shopping (MallLogic, loja/quiosque/totem, alugar/encerrar). Falta: renomear pela interface, visitantes com vários destinos, áreas comuns e custo comum.
- Fila 20 parte 1: banco (BankLogic, terminal, guichê, tarifas, reabastecer). Falta: bonecos indo ao terminal/guichê, senha e espera sentada, equipe do banco (caixa, tesoureiro, transporte de valores).
- Fila 19 parte 1: restaurante com fogão, 4 pratos, mesa (4 lugares), mesa suja e limpar (E).
- Fila 17: medidor 📊 no painel de teste e régua de peças do demo (587). Cena piloto "loja de esquina ao entardecer" (Config/CornerShop, parcela 3,0 do Modo de teste; 92 itens, 330 peças, 6 luzes; CornerShopSpec com orçamento de 900 peças/16 luzes). Falta a medição real no celular (roteiro 0ai) antes de ampliar a biblioteca.
- Retomada (primeira ação): ler docs/qa/v50-a e v50-b (reteste das correções desta rodada) e a medição [Perf] do celular; depois 17 conjunto visual piloto (loja de esquina ao entardecer), 19 restante (cadeiras/assentos de verdade, pedido entregue na mesa), 20 restante, 21 restante, 22 demais segmentos, mais lotes de SKUs.

## Acesso e efeitos no TESTE

Validar no app: em Pisos, montar Rua 3×3 desde o centro da frente. Encostar a faixa azul da vaga na pista. Abrir a empresa abastecida e acompanhar chegada, caminhada, pagamento, som e saída. Testar também vaga ocupada e pista interrompida. Conferir seis itens em Decoração. Verificar orientação dos carros, áudio, cortes nas curvas e FPS no celular. O embarque é uma transição junto ao carro, sem animação de porta. A simulação continua por tempo.

## Revisão de jogabilidade após o primeiro TESTE via GitHub

- Publicação automática confirmada no ambiente privado TESTE do commit `cbecfd8` (GitHub Actions, execução 50856921671). Produção intocada.
- Feedback do dono: funcionários empilhados/parados, fornecedor difícil de achar, preços de venda devem ser tabelados. Revisão em código: nascimento separado na calçada, grupo de colisão NPC, reposicionamento e viagens sem sobreposição, preços somente leitura com autoridade no servidor, atalho de fornecedor e marcador de carga.
- **QA manual pendente:** contratar os três tipos, observar acesso a caixa/depósito/doca, repor e vender, testar chegada ao fornecedor e descarregar. O comportamento visual do NPC não é coberto pelo Lune. A transferência de estoque ainda é simulada no servidor antes da animação.
- Próximos ajustes solicitados: modelos de prateleiras de capacidade e variedade configuráveis (multi-SKU), produtos visíveis que entram e saem, uniformes por função, skins variadas, animações e revisão completa de interface, texturas e cidade. Também tratar caixas abertas (guardar unidades remanescentes sem descartá-las; requer modelo de estoque parcial e migração), clientes chegando e circulação/estacionamento de veículos (não implementado para clientes). Não expandir sistemas antes de validar este ciclo.

## Agora: picape (V0.3b) e missões feitas, aguardando QA no Studio

- V0.3 (loja) publicada na TESTE privada e aprovada (docs/qa/test-v0.3).
- Missões de introdução (perfil v8) e ajuste do título no iPhone: commit 01940ec.
- Picape e carga física (V0.3b, perfil v9): chamar, dirigir, comprar no pátio
  do centro pelo preço de tabela, descarregar na doca. Testes: 148 de unidade
  + 109 de integração. **Falta o QA no Studio** (dirigir só dá para testar lá).
- Ainda não feito da V0.3: simulador econômico no CI e multiplicadores.

## Antes: loja funcionando (V0.3a + V0.3c/d/e)

- Ciclo completo jogável: comprar no 🚚 fornecedor → entrega na doca →
  depósito → repor expositores → abrir a loja → clientes NPC entram, compram,
  fazem fila no caixa e pagam → faturamento, despesas, lucro, nota e nível.
  Preço por produto. Perfil v7. Testes: 139 de unidade + 96 de integração.
- Custos de funcionamento por minuto e hortifrúti que estraga: feitos.
- Ainda não feito da V0.3: picape e carga física (V0.3b), missões,
  simulador econômico no CI e multiplicadores (V0.3e).

## Antes: V0.3a pronta no código

- V0.2 publicada em **Empire Inc. [TESTE]** (privada, place 79122430274799).
- V0.3a (mercadorias e centro de distribuição): botão 🚚 Fornecedor, 12
  mercadorias em caixas, caixa da loja separado (aporte/retirada), entrega do
  fornecedor em 5 min até a doca, depósito físico com capacidade, caixas
  visíveis nos porta-paletes, perfil v5. Testes: 123 de unidade + 88 de
  integração. **Falta o QA no Studio** antes de ir para a branch `test`.
- Próximo: V0.3b (picape, carga e descarga na doca), docs/V0.3_PLAN.md.

## Antes: V0.2 aprovada no Studio e publicada em TESTE privado

**Assumindo o projeto? Leia [docs/HANDOFF.md](docs/HANDOFF.md).**

- QA manual do commit 176f4e2 no Studio: 12 OK e 2 OK com ressalva, nenhum
  erro de script (docs/qa/r2-176f4e2). As ressalvas e os problemas novos foram
  corrigidos no commit 359fe98 (trava de sessão no Studio, botões de teste,
  ferramentas no celular, Sair do Expandir, guarda-corpo do mezanino, cantos de
  janela, nomes do mapa). Eles entram no roteiro de confirmação em TESTE.
- Checkpoint estável: branch `checkpoint/v0.2-final`. A branch `test` é o que
  está (ou vai estar) publicado em **Empire Inc. [TESTE]**.
- Publicação em TESTE: docs/SETUP_WINDOWS.md, seção 4.1 (feita pelo Studio no
  PC do dono; não depende de chave de API).
- Próximo trabalho: **V0.3, primeira operação comercial**
  ([docs/V0.3_PLAN.md](docs/V0.3_PLAN.md)), em etapas V0.3a a V0.3e.
- Problemas abertos: [docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md).
- Testes automáticos: 110 de unidade + 77 verificações de integração (2
  servidores simulados), todos passando.

### O que dá para fazer na V0.2

Andar por Empire City (ruas, bairros, praça, prefeitura, banco, centro de
distribuição, dia e noite), ir ao próprio território pela placa ou pelo mapa,
construir em até 10 andares (pisos, paredes nas bordas, portas, janelas,
escadas com corrimão, elevador, móveis, loja, logística, decoração, cores e
materiais; mover, duplicar, girar, vender, arrastar), expandir o território por
parcelas ($ e premium simulado pelo 🧪), ver finanças, e montar o supermercado de
demonstração pelo 🧪. Tudo salva e volta em outro servidor.

## Histórico: V0.2 entregue (primeira versão, reprovada)

| Item | Estado |
| --- | --- |
| Etapa 0 e V0.1 | Prontas; V0.1 testada no Studio pelo dono |
| Empire City: 4.200 × 4.200 studs, ruas curvas com nomes, relevo (montanhas e colinas), praça, prefeitura, banco, loja, garagem, posto, centro de distribuição, parque, bairros residenciais, postes, dia/noite | Pronta e testada (Lune: montagem, sobreposição, acesso, endereços) |
| 10 territórios de 400 × 400 studs (5 × 5 parcelas de 80 studs) com endereço e placa localizada | Pronto e testado (unidade + integração) |
| Compra de parcelas por $ (vizinhas, preço crescente), anel externo por Game Pass, andares 2–7 por $ e 8–10 por Game Pass | Pronto e testado (unidade + integração) |
| Construção: 20 itens, pisos/lajes, paredes, escadas, elevador, móveis, decoração, cores e materiais, vender e desfazer | Pronto e testado no servidor (unidade + integração) |
| Interface: Construir (câmera livre), Expandir, HUD novo, finanças com últimas movimentações, minimapa, mapa com destino, elevador, placas | **Reprovada no Studio; sendo refeita (R1)** |
| Persistência: perfil v3 com migração v1/v2 → v3; território, andares e construções voltam em outro servidor | Pronta e testada (integração, 2 servidores) |
| Biblioteca de assets (`assets/`, `Config/Assets.luau`, auditoria sem scripts no CI) | Primeiro pacote completo: 15 modelos auditados |
| Desempenho: terreno cheio de teste com 10.000 itens | 38 mil peças 3D por terreno (teto 50 mil); StreamingEnabled ligado; falta medir no aparelho |
| Testes automáticos | 103 de unidade + 66 verificações de integração do servidor |
| Teste manual no Studio (docs/SETUP_WINDOWS.md, seção 6) | **Pendente: dono do projeto** |

## Decisões recentes

- 2026-12-20: território por parcelas (5 × 5 de 80 studs), centro grátis, anel do meio por $, anel externo por Game Pass, 10 andares (8–10 por Game Pass). Expansão é mecânica principal de progressão e monetização.
- 2026-12-20: cidade orgânica "Empire City" planejada inteira em `Config/City.luau`; essencial entregue na V0.2.
- 2026-12-20: moeda só "$", formato brasileiro ($1.986.324,00).
- 2026-12-20: assets prontos da Toolbox/Creator Store só com auditoria, sem scripts e registrados (docs/ASSETS.md).
- 2026-12-20: monetização comercial forte e 10 jogadores por servidor.

## Pendências do dono

- Rodar o roteiro da seção 6 de `docs/SETUP_WINDOWS.md` no Studio (V0.2).
- Pôr **Server Size = 10** nas configurações do lugar.
- Criar os Game Passes (Expansão Premium I e II, Arranha-céu) só quando for liberar monetização; até lá ficam "Em breve" e o botão de teste simula.
- Criar `Empire Inc. [TESTE]`, preencher `deploy/places.json` e `Environment.PLACE_IDS`, criar a chave só para TESTE.

## Limites conhecidos

- O código do cliente (interface) não roda nos testes automáticos; é validado no Studio.
- A checagem de tipos `--!strict` acontece no Studio; o CI não roda verificador de tipos.
- NPCs a pé, trânsito e carros ainda não existem (planejados na planta da cidade).
- Desfazer múltiplo, mover item e plantas salvas ficam para depois.

## Próximo passo

Dono joga a V0.2 em TESTE e anota melhorias. Em paralelo: V0.3a
(mercadorias e centro de distribuição), conforme docs/V0.3_PLAN.md.
