# Máquinas automáticas: auditoria, base e simulação

Diretriz de 2027-01-01 (expansão, seções 1, 2, 19, 22, 24 e 25).

## 1. Objetos decorativos que podem ganhar função

Levantamento do catálogo em 2027-01-01. Nenhum modelo novo foi importado de
fora: tudo usa as peças do próprio jogo. A função entra no mesmo `id`, então
quem já comprou ganha sem pagar de novo.

| Categoria | Objeto (id) | Hoje | Função possível | Base | Quando |
|---|---|---|---|---|---|
| Bebidas | Máquina de refrigerantes (`vending_machine`) | **funciona** | vende sozinha | máquina de venda | feito |
| Lanches e doces | Máquina de chicletes (`gumball_machine`) | **funciona** | vende sozinha | máquina de venda | feito |
| Feitos na hora | Carrinho de pipoca (`popcorn_cart`) | **funciona** | vende sozinho | máquina de venda | feito |
| Autoatendimento | Totem de pedidos (`self_kiosk`) | **funciona** | pedido e pagamento de comida | caixa da loja | feito |
| Autoatendimento | Caixa de autoatendimento (`self_checkout`) | item novo | passa, paga e ensaca sem funcionário | caixa da loja | feito |
| Autoatendimento | Bilheteria (`ticket_booth`) | bilheteiro do cinema | totem de ingressos | caixa da loja | depois do totem |
| Autoatendimento | Totem de estacionamento | não existe | pagar a vaga | frente de ruas e vagas | com a outra frente |
| Alimentação | Carrinho de café (`coffee_cart`), cachorro-quente (`hot_dog_cart`), milho (`corn_cart`), bicicleta de sorvete (`ice_cream_bike`), quiosque de bebidas (`drinks_kiosk`), limonada (`lemonade_stand`), food truck (`food_truck`) | decoração | ponto de venda com um atendente | máquina de venda com `staff` | etapa de alimentação |
| Conveniência | Bebedouro (`water_cooler`) | decoração | conforto do cliente (nota), sem venda | nota da loja | avaliar |
| Conveniência | Carregador de celular (`phone_charger`) | decoração | uso pago por tempo | máquina de uso | entretenimento |
| Entretenimento | Fliperama (`arcade_cabinet`), pebolim (`foosball`), brinquedo de moeda (`coin_ride`), carro de bombeiro (`fire_truck_ride`), teste de força (`strength_tester`), jukebox (`jukebox`) | decoração | uso pago por ficha, tempo fixo | máquina de uso | entretenimento |
| Entretenimento | Cabine de fotos (`photo_booth`), binóculo (`coin_binoculars`), cadeira de massagem (`massage_chair`) | decoração | uso pago por tempo | máquina de uso | entretenimento |
| Entretenimento | Máquina de garra (`claw_machine`) | decoração | **só com resultado garantido**: paga, joga e sempre leva o prêmio mostrado. Sem sorteio e sem aposta | máquina de uso | entretenimento |
| Parque | Roda-gigante (`ferris_wheel`), trampolim (`trampoline`) | decoração | ingresso com lotação | máquina de uso com vários lugares | entretenimento |
| Posto | Bomba (`gas_pump`), carregador elétrico (`ev_charger`) | bomba pronta (Config/Fuel), carregador é decoração | abastecer o carro do cliente | carregador: reusar a baia do posto | posto de combustível |
| Finanças | Caixa eletrônico (`atm`) | funciona | já faz parte do banco | própria | pronto |

O que fica como decoração: cabine telefônica, totens de informação, bancas e
armários, até existir uma mecânica que dê sentido a eles.

"Máquina de uso" é a mesma base com um campo a menos: não tem estoque, cobra
pela partida. O ciclo (chegar, esperar, pagar, usar, sair), o painel, os níveis
e o histórico são os mesmos.

## 2. A base

| Parte | Onde |
|---|---|
| Dados de cada máquina, níveis, procura | `src/shared/Config/Machines.luau` |
| Regra (estoque, fila, venda, reposição, níveis, histórico) | `src/shared/Logic/MachineLogic.luau` (puro, com testes) |
| Modelos por peças | `src/shared/Config/VendingKits.luau` |
| Bonecos, dinheiro, atributos do modelo | `src/server/Services/MachineService.luau` |
| Painel, luzes, animação e som | `src/client/Controllers/MachineController.luau` |

Máquina nova: uma linha em `Machines.LIST`, um modelo em `VendingKits`, o
acesso em `AccessNeeds` e os textos. Os testes recusam a que faltar algo.

Regras que valem para todas:
- Vende com a loja aberta ou fechada e sem caixa. Vazia, desligada ou sem
  acesso, não vende, e a luz e o painel dizem por quê.
- Dinheiro, estoque e histórico mudam no mesmo instante, quando o produto sai.
  Até lá a unidade só fica reservada.
- Mercadoria entra com a caixa da mão ou com o repositor, sempre saindo do
  depósito. O pedido do painel só passa a máquina para a frente da fila dele.
- Preço é o da tabela do produto. Não há preço por máquina.
- Retirar a máquina devolve a mercadoria ao depósito, o preço e as melhorias.
- Salvo em `shop.machines` (chave opcional, sem mudar a versão do perfil).

## 3. Simulação do ganho

`lune run tools/machine_sim.luau`, 4 horas por linha, repositor a cada 5 min,
clientes sem tempo de caminhada. Retorno = preço pago dividido pelo lucro bruto.
**Energia e manutenção estão desligadas no jogo** (`Machines.COSTS`); as colunas
mostram como ficaria com elas.

| Máquina | Investido | Un./min | Lucro bruto/min | Retorno | Com energia e manutenção | Retorno | Desistências em 4 h |
|---|---|---|---|---|---|---|---|
| gumball_machine nível 1 | $150 | 2.1 | $2.1 | 72 min | $2.0 | 76 min | 0 |
| popcorn_cart nível 1 | $700 | 2.8 | $4.6 | 152 min | $3.6 | 193 min | 0 |
| vending_candy nível 1 | $1300 | 3.1 | $4.1 | 318 min | $3.2 | 411 min | 0 |
| vending_chocolate nível 1 | $1300 | 2.9 | $5.7 | 229 min | $4.8 | 270 min | 0 |
| vending_coffee nível 1 | $1500 | 3.6 | $6.8 | 221 min | $5.1 | 293 min | 0 |
| vending_energy nível 1 | $1200 | 2.6 | $7.9 | 152 min | $6.9 | 175 min | 0 |
| vending_juice nível 1 | $1200 | 2.9 | $5.7 | 210 min | $4.6 | 259 min | 0 |
| vending_machine nível 1 | $1200 | 3.1 | $6.6 | 181 min | $5.5 | 218 min | 0 |
| vending_snacks nível 1 | $1300 | 3.1 | $5.7 | 229 min | $4.7 | 274 min | 0 |
| vending_toys nível 1 | $1400 | 1.6 | $5.7 | 246 min | $5.2 | 271 min | 0 |
| vending_water nível 1 | $1200 | 3.1 | $3.9 | 305 min | $2.8 | 428 min | 0 |
| vending_machine nível 5 | $4560 | 6.2 | $13.1 | 348 min | $11.3 | 402 min | 0 |
| 4 iguais (refrigerante) | $4800 | 6.8 | $14.3 | 334 min | $11.0 | 437 min | 0 |
| as 11 no mesmo terreno, nível 1 | $12450 | 20.7 | $38.9 | 320 min | $30.7 | 405 min | 13 |
| as 11 no mesmo terreno, nível 5 | $47310 | 31.8 | $60.3 | 784 min | $49.8 | 949 min | 0 |

Leitura:
- Uma máquina se paga em 1 a 5 horas de jogo com estoque em dia. A de chicletes
  é a porta de entrada: $150 e pouco mais de uma hora.
- Máquinas iguais dividem a procura: quatro iguais rendem pouco mais que o dobro
  de uma. Variar compensa mais que repetir.
- Uma empresa só de máquinas funciona, mas o retorno fica mais longo conforme
  cresce. O salário do repositor não está na conta.
- Energia e manutenção propostas tiram de 5% a 30% do lucro. Ligar é decisão do
  Breno; a cobrança ainda não está escrita.

## 4. Autoatendimento

São pistas de caixa que funcionam sem funcionário (`Store.SELF_CHECKOUTS`). A
fila, o pagamento e a nota são os mesmos do caixa comum.

| | Caixa com funcionário | Caixa de autoatendimento | Totem de pedidos |
|---|---|---|---|
| Compra | $600 | $1.800 | $800 (preço de antes) |
| Salário | $6/min | nenhum | nenhum |
| Aceita | tudo | até 6 unidades de prateleira | até 12 itens feitos na hora |
| Tempo no caixa | 1x | 1,6x | 1,3x, com metade do preparo |

A diferença de $1.200 no preço equivale a 200 minutos de salário de um caixa.
Compra que nenhuma pista aceita: o cliente sai dizendo o motivo.
