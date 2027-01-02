# Resultado da rodada aa9d6de e 322d5b1 (02/01/2027)

Testes feitos no Studio Play, no lugar DEV "Empresa do Império [DESENVOLVEDOR]".
Cobranças reais desligadas. Nada foi publicado.

## 1. Terreno grande (versão 1f6d90e, com 8450b1c)

| Passo | Itens | Peças 3D | Bytes | Tempo |
| --- | --- | --- | --- | --- |
| 1 | 3000 | 14709 | 183622 | 4,2 s |
| 2 | 6000 | 27196 | 366820 | 10,6 s |
| 3 (10000 por cima) | 10000 | 40379 | 603046 | 29,6 s |

- Nenhum "Script timeout".
- "Sair do modo de teste" com 10000 itens: o terreno real (Mercado da Esquina,
  $160.089) voltou com os botões Território e Construir. **Achado:** a limpeza
  levou uns 5 minutos (09:30:50 até perto de 09:36).

## 2. Shopping por 30 minutos com 100 clientes (aa9d6de, 10:02 a 10:32)

- Os carros chegam: 36 a 38 estacionados no minuto 1. "Todos pagam" mostra
  "A cobrança é na saída".
- Minuto 10:
  - 162 carros pagaram $1.332; Finanças mostrou a linha Estacionamento com $1.350.
  - Medidor: 53 fps, memória 4089, 370 entraram, 280 compraram.
  - Custo: `servidor=10min lojas_abertas=1 vazias=0/44 deposito_zero=0
    repor/10s=0 desistiu=0 estocar=0/0 volta=18ms rotas/10s=134
    reaproveitadas=11 esperas=186 bonecos_novos=4 modelos=123`.
- Minuto 28:
  - Medidor: 37 a 39 fps (dentro da padaria), memória 4179, 1040 entraram,
    859 compraram.
  - Custo: `servidor=29min vazias=0/44 deposito_zero=0 repor/10s=1
    estocar=0/0 volta=12ms rotas/10s=93 reaproveitadas=11 esperas=73
    bonecos_novos=3 modelos=118`.
- Minuto 30, Finanças:
  - Receita $152.455.
  - Lucro do estacionamento $4.234.
  - Padaria -$689 e Banco -$685.
- Padaria:
  - Dentro dela, 34 fps no minuto 9.
  - Forno: 13/30 no minuto 10 e 9/30 no minuto 30. Nunca mostrou "sem kits (0/30)".
    Não conferi as caixas de kit no depósito.
  - "Assado até hoje": 72 unidades no minuto 30.
  - **Achado:** "Pão de queijo pronto, 24 unidades" ficou uns 20 minutos
    esperando ser retirado. As outras receitas diziam "sem vitrine livre para o
    padeiro".
- Rodada anterior na 1f6d90e (sem carros), minuto 26:
  - 50 fps, 981 entraram, 808 compraram.
  - Prato feito caiu de 29/30 para 3/30.
  - No minuto 6 os tanques estavam em gasolina 689, etanol 907 e diesel 891 L.

## 3. Vitrine das marcas (18 pontos)

Monta uma empresa demonstrativa com 94 peças. Os 18 prints foram tirados.

| # | Ponto | Enquadramento |
| --- | --- | --- |
| 1 | balcão e atendente | OK (Rita Alves atrás do balcão) |
| 2 | quiosque | OK, uma cabeça na borda direita |
| 3 | freezer balde de festa | topo um pouco cortado |
| 4 | cardápio, totem, banner e parede | OK |
| 5 | caixa e clientes | **ruim: a cabeça de um cliente tapa a vista** |
| 6 | mesas | OK, mas sem clientes sentados |
| 7 | camisetas no cabide | OK |
| 8 | vestidos | OK |
| 9 | calças dobradas | OK |
| 10 | calçados | OK, longe |
| 11 | martelo e chaves | **ruim: longe e de costas, produto ilegível** |
| 12 | trena e fita | **ruim: mesmo problema** |
| 13 | pneu e bateria | **ruim: mesmo problema** |
| 14 | óleo e palheta | **ruim: mesmo problema** |
| 15 | refrigerante | bom, topo um pouco cortado |
| 16 | parede e fachada | OK, a parte esquerda fica atrás da barra lateral |
| 17 | moto e mochila | OK |
| 18 | furgão e caminhão | **ruim: vista de frente, a marca não aparece** |

## 4. 0sv, salvamento no terreno real do Breno (fora do Modo de teste)

- Antes:
  - Nível 7 (642/2249 XP), 731 vendas, 275 itens.
  - Funcionários: caixa Iara Gomes, estoquista Ana Farias, repositor Carla Brito,
    faxineiro Fábio Lima.
  - Saldo perto de $161.234 com a loja fechada.
- Única mudança: 5 refrigerantes e 5 águas no carrinho do Fornecedor ($32 a 36).
  Depois fechei a loja, parei, esperei 30 s e voltei.
- Volta 1:
  - Nível, XP, vendas, funcionários e peças iguais.
  - Saldo entre $161.663 e $161.753 (o saldo se mexe com a loja fechada).
  - **O carrinho voltou vazio.**
- Volta 2: refiz o carrinho e esperei uns 2,5 minutos antes de parar.
  **O carrinho voltou vazio de novo.**
- **Achado:** o carrinho do Fornecedor não é salvo entre sessões. Se for de
  propósito, tudo bem; senão, salvar junto do perfil.
- Desfeito: o carrinho já estava vazio e reabri a loja ("Aberta"). Nada do
  Breno foi movido ou apagado.
- Tentar colocar uma lixeira no terreno real não mostrou a peça fantasma. Saí sem
  colocar nada.

## 5. 0sm, peças novas (parte 1, Modo de teste, "Terreno vazio")

- Duas bancas colocadas: em Empresa e Expositores aparecem como
  "Banca de hortifrúti 1: vazio (0/48)" e "Banca de hortifrúti 2: vazio (0/48)". OK.
- Ilha de congelados colocada e Desfazer apertado uma vez: as peças foram de 47
  para 30 e o saldo voltou de $2.073.880 para $2.075.480. As duas bancas
  continuaram lá. OK.
- O Output do cliente não mostrou "Desfazer: 1 passo" (vi só as linhas do
  servidor). Breno testa no Output do servidor.
- O painel Acabamentos abre sozinho a cada vez que se entra no Construir.
- Não feito nesta rodada: concessionária, oficina, autopeças, hotel e
  escritório. **Breno testa.**

## 6. Rodada 322d5b1 (shopping montado de novo, 60 clientes, uns 12 minutos)

### 0pv, aspirador e conveniência

- O aspirador funciona: "Aspirado" aparece em cima do carro e o painel conta
  "Aspirador: 1 carro, $10", depois "4 carros, $40".
- Conveniência: "0 motoristas entraram na loja" aos 3 minutos e
  "2 motoristas entraram na loja" aos 7 minutos.
- Vi um motorista a pé entre os carros do estacionamento, perto do posto.
  Não consegui seguir um carro desde a baia até a vaga. **Breno testa** o trajeto
  (não atravessar peças, não girar no lugar).
- O painel "Ver posto" cabe inteiro na tela.

### 0pg, gerente do posto e óleo

- Gerente: Taís Dias, de camisa vermelha, ao lado dos tanques e fora da rua.
  Frentista Vitor Campos na baia.
- Óleo:
  - Aparece no painel: "1 vendido, $65" aos 3 minutos e "5 vendidos, $325"
    aos 7 minutos.
  - Gasolina caiu de 864 para 746 L.
  - 25 carros, $3.106 em vendas e $338 de lucro.
- Não vi o aviso "Gerente do posto: ... L comprados" nem o caminhão-tanque em
  7 minutos, porque o tanque ainda estava acima da metade. **Breno testa**,
  junto com demitir o gerente.

### Drive-thru

- Carros andando na pista e "+$50" subindo na janela. Não consegui ver de perto
  a sacola sendo entregue. **Breno testa.**

### Restaurante e entrada ("Ir ao ponto")

- Mesas do restaurante: um cliente sentado comendo e "+$18" e "+$279" subindo.
  Aparece "Mesa suja / Limpar mesa" e o faxineiro Fábio Lima está no salão.
- Entrada: clientes com rostos, cabelos e roupas variados entrando e saindo.
  No posto os funcionários usam uniforme vermelho.
- Não consegui flagrar o aceno de um cliente satisfeito. **Breno testa.**

## 7. Não feito nesta rodada

- Fornecedor, passos 12 a 18. **Breno testa.**
- Máquinas automáticas e fichas (docs/qa/v50-maquinas/ROTEIRO.md). **Breno testa.**

## Lista de achados

1. Carrinho do Fornecedor não é salvo entre sessões.
2. Sair do Modo de teste com 10000 itens leva uns 5 minutos para limpar.
3. Pão de queijo pronto fica uns 20 minutos sem ser retirado, e as outras
   receitas param com "sem vitrine livre para o padeiro".
4. Seis pontos da Vitrine das marcas estão mal enquadrados: 5, 11, 12, 13, 14 e 18.
5. A padaria lotada cai para uns 34 a 39 fps.
6. O painel Acabamentos abre sozinho ao entrar no Construir.
