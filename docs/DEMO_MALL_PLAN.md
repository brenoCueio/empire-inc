# Empreendimento demonstrativo (shopping de referência)

Pedido do Breno em 2026-12-29: um empreendimento de alto padrão na TESTE,
construído com as mesmas ferramentas e regras do jogador. Ele serve de
referência de qualidade, de teste de desempenho e talvez de cenário do trailer.
Precisa ter vários andares, estacionamento, supermercado, restaurante, banco e
lojas integradas, além de clientes, carros e funcionários circulando.

## Como ele é construído

- Fica numa lista de entradas própria (`Config/DemoMall.luau`, mesmo formato do
  `DemoStore`) e é montado por um botão do Modo de teste.
- O botão chama `BuildService.devBuild`. Ele usa o mesmo `BuildLogic.validatePlace`
  do jogador e só deixa de cobrar.
- Nada é posto por fora das regras: uma entrada que a validação recusar é
  pulada e contada. O teste exige zero puladas.
- Só aparece em DEV e TESTE (`Environment.devToolsAllowedFor`), nunca em produção.
- Ocupa um perfil de teste só em memória, como o Modo de teste de hoje, e não
  toca no save real.

## Planta

Terreno usado: 6 parcelas, x de 1 a 3 e z de 0 a 1, que dão 240 × 160 studs
(60 × 40 células de 4 studs). A fileira z = 0 dá para a avenida.

| Faixa | Área | Uso |
| --- | --- | --- |
| Frente (z 0) | 240 × 80 | Estacionamento: 40 vagas (24 na frente, 7 na rua lateral e 9 no segundo piso, com rampa e escada), faixas de pedestre, postes, canteiros com palmeiras, totem da marca e outdoor iluminado na calçada |
| Fundo (z 1) | 144 × 80, centralizado | Prédio de 4 pisos mais a cobertura |
| Laterais do prédio | 2 × 48 × 80 | Doca de carga com 2 portas de aço (esquerda) e praça com chafariz e mesas (direita) |

**Térreo (andar 1)**
- **Supermercado**, 18 × 20 células à esquerda: a loja demo atual reorganizada, com 6 corredores, frios e congelados no fundo, 4 caixas e o depósito ligado à doca.
- **Átrio central**, 8 × 20 células: entrada em fachada de vidro com portas automáticas, 2 elevadores, escada larga e totem-diretório.
- **Banco**, 10 × 10 células à direita: 3 guichês, caixas eletrônicos na fachada, porta do cofre e área de espera.
- **Café**, 10 × 10 células à direita: abre para a praça.

**Andar 2 (lojas)**
- Galeria em volta do vão do átrio, com guarda-corpo de vidro.
- 6 lojas com vitrine larga: moda, joalheria, eletrônicos, sorveteria, açaí e uma loja de departamento pequena.
- Cada loja tem provadores, balcão e expositores do segmento.

**Andar 3 (alimentação e lazer)**
- Restaurante com salão de 12 mesas e cozinha.
- Praça de alimentação com 3 estações: lanches, açaí e sorvete.
- Cinema com 1 sala de 6 fileiras e bilheteria.

**Andar 4 (academia e escritórios)**
- Academia com vista pelo vidro.
- Escritório da empresa.

**Cobertura**
- Terraço com pergolado, jardim, luzes de varal e letreiro da marca virado para a avenida.

## Limites do jogo que pesam

| Limite | Valor hoje | Efeito no shopping | Proposta |
| --- | --- | --- | --- |
| Itens por terreno (`Estate.MAX_ITEMS`) | 1.500 | Estimativa de 1.250 a 1.450 itens (paredes ~420, pisos ~230, móveis e equipamentos ~550, paisagismo e estacionamento ~150). Cabe, mas fica no limite | Manter 1.500 para o jogador e fechar a planta em no máximo 1.350 (folga de 150). Para caber, usar fachadas de 3 células e pisos grandes onde der |
| Clientes ao mesmo tempo (`Store.MAX_CUSTOMERS`) | 12 por jogador | Shopping "cheio" com 12 bonecos parece vazio | Medir antes de decidir: no Modo de teste há um botão que passa por 12, 20, 30 e 40 clientes (roteiro 0bn). A economia normal continua com 12 até haver medição |
| Andares (`Estate.MAX_FLOORS`) | 10 | Usa 4 mais a cobertura | Sem problema |
| Terreno (5 × 5 parcelas de 80 studs) | 400 × 400 | Usa 6 de 25 parcelas | Sem problema |
| Peças no servidor (`PerformanceSpec`) | 90.000 | ~1.400 itens × ~15 peças ≈ 21.000 | Sem problema; medir fps no PC |

## O que falta nas ferramentas do jogador

1. **Escada rolante**: item novo, com degraus animados no cliente como as decorações.
2. **Vão de átrio**: hoje o piso é posto em placas, então o vão já sai deixando placas de fora. Falta conferir que andar e cair pelo vão é bloqueado pelo guarda-corpo.
3. **Letreiro por loja**: o letreiro da marca mostra um único nome por jogador. Precisa de uma placa de loja com nome escolhido, passando pelo filtro de texto do Roblox.
4. **Carros estacionando nas vagas**: hoje os clientes de carro param num ponto fixo. Precisa mirar a vaga livre mais perto (`parking_spot`) e fazer a manobra.
5. **Cozinha visível do restaurante**: fogão, coifa e bancada. Conferir quais já existem e completar.
6. **Clientes por andar**: a simulação manda clientes para qualquer expositor. Os bonecos precisam usar elevador e escada até o andar do expositor. Conferir os caminhos com 4 andares.
7. **Teto e iluminação comercial por loja**: hoje o `mall_store` tem teto e luminárias. Falta luminária de embutir como item avulso para as galerias.
8. **Diretório do shopping**: o `directory_totem` existe, mas falta listar as lojas do terreno.

## Ordem

1. Itens que faltam: escada rolante, placa de loja, luminária de embutir e cozinha.
2. Carros nas vagas e clientes por andar.
3. `DemoMall.luau` em partes: estacionamento e térreo, depois andar 2, depois andares 3 e 4 e a cobertura. Cada parte vai com teste "zero puladas" e quadros para conferir na tela.
4. Medição de fps e memória no PC com o shopping cheio, para decidir quantos clientes liberar.

## Andamento

- 2026-12-29, parte 1 (Config/DemoMall.luau, 507 itens, zero recusados pelas
  regras do jogador; DemoMallSpec e fumaça): estacionamento com 36 vagas em 3
  fileiras e corredor de pedestres até a porta tripla do átrio, faixa de
  caminhão até a doca, supermercado (4 caixas, 12 gôndolas largas,
  5 geladeiras, depósito), átrio com 2 elevadores e diretório, café, banco
  (3 guichês, cofre, 2 caixas eletrônicos), praça lateral e laje sobre as
  lojas. Botão "Shopping demonstrativo (térreo)" no painel de teste: abre um
  Modo de teste só com o shopping, expositores cheios e equipe completa.
- A entrada dos clientes agora é a porta mais perto da rua (os arcos
  internos também contam como porta).
- Falta: partes 2 e 3 (andares de cima), escada rolante, carros mirando a
  vaga livre e a configuração de teste com 40 vagas.
- 2027-01-01, parte 3 (1.413 itens no total, zero recusados, todos os andares
  com acesso a pé): praça de alimentação no 2º piso (lanches, açaí, sorvete e
  6 mesas), 3º piso com restaurante (12 mesas, cozinha aberta com fornos,
  adega) e cinema (tela e 6 fileiras, bilheteria no saguão), 4º piso com
  academia (esteiras, bicicletas, supinos, armários) e escritório, terraço com
  pergolados e varal de luzes. Escadas no saguão do 2º ao terraço. O cinema
  ganha um bilheteiro na equipe do botão. Quadros MH a MM em docs/qa/v50-mall.
- Falta: cozinha do restaurante vendendo (precisa de caixa próprio para o
  cliente não descer ao supermercado para pagar) e peças de cozinha da frente
  de loja (coifa, bancada de inox, pia, fritadeira).
