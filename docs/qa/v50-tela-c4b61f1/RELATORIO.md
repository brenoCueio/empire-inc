# Testes na tela, versão test c4b61f1 (main 53f7402)

Data: 01/01/2027, 21:54–22:36 (horário de Brasília). Studio, place DEV,
Play em Modo de teste (não salva). Cobranças reais desligadas; nenhuma
janela oficial de compra apareceu.

## 1. Rampas (0ca)

| Cena | Resultado | Linha do log |
| --- | --- | --- |
| 13, picape na rampa | passou (2 vezes) | `[Rampa] pickup: ok subiu 12.2 de 12, voltou a 0.1, inclinou 18.5, tombou 0.0, parou com 0.4` |
| 14, caminhão na rampa | passou, parou na barra com "Altura máxima: o caminhão não entra nesta rampa. Use a rampa industrial." | `[Rampa] truck: barOk subiu 0.0 de 12, voltou a -0.1, inclinou 0.3, tombou 0.0, parou com 0.3` |
| 12, carro de cliente na rampa | FALHOU: jogador vai ao pé da rampa, cancela em pé, nenhum carro em 60 s, nenhuma linha `[Rampa]` | só `[Painel] clique ... DevScene12` |

Prints: rampa_picape_subida.jpg, rampa_caminhao_barra.jpg, rampa_carro_cliente_sem_carro.jpg.

Picape no quarteirão (0cr passo 2): ao volante, W anda no 2º piso até a
placa SAÍDA, sem tremer. A volta completa fica **Breno testa**.

## 2. Shopping por 30 minutos (100 escolhidos)

| min | simulados | entraram | compraram | desistiram |
| --- | --- | --- | --- | --- |
| 2 | 57 | 125 | 64 | 10 |
| 7 | 43 | 246 | 170 | 35 |
| 10 | 36 | 283 | 209 | 40 |
| 15 | 29 | 364 | 282 | 56 |
| 18 | 33 | 427 | 334 | 69 |
| 29 | 38 | 654 | 524 | 96 |
| 30 | 34 | 657 | 527 | 96 |

- Compras: 80% das entradas (manhã de 01/01: 734 entraram, 464 compraram, 63%).
- A lotação não voltou a 12, mas ficou entre 29 e 43 depois do minuto 7.
- Motivos no fim: browse 44, missing 32–39, slowQueue 19, blockedShelf 1,
  `bloqueio=prateleira p400-s1 (-1274.4,-434)` desde o minuto 15.
- Cliente 54–57 fps; servidor 53–58 Hz.
- EmpireVisits e EmpireLanes não lidos: cliques no Explorer não selecionam e
  a barra de comandos pede "Confio neste código" (só o Breno digita).

Finanças aos 30 min: lucro $33.014 (faturamento $40.912, despesas $7.898).
Cinema +9.598, Joalheria +8.488, Varejo +5.081, Moda +3.344,
Restaurante +3.132, Academia +1.626, Açaíteria +1.008, Lanchonete +712,
Sorveteria +631, Cafeteria +137, Eletrônicos −56, Banco −687.
Aos 16 min $20.042; aos 24 min $28.059.

## 3. Interface (0so, 0sp)

- Mapa: Fechar funciona, 3 de 3.
- Construir: setas de andar ao lado das ferramentas, 1 clique cada. U e J ok.
- PgUp/PgDn: sem efeito no Studio. **Breno testa** no cliente.
- F2: no Studio vai para o Explorer (renomear). **Breno testa** no cliente.
- "?" do Construir abre a Ajuda na aba Construção; o X volta ao Construir.
- Bônus: 7 abas; Objetivos > Acompanhar mostra a faixa; o X da faixa tira.

## 4. Fornecedor (docs/qa/v50-fornecedor/ROTEIRO.md)

| Passo | Resultado |
| --- | --- |
| 1 | OK (fornecedor_lista.jpg) |
| 2 | OK, miniaturas certas na rolagem rápida |
| 3 | Parcial: busca e categorias ok; "bolacha" acha Bolacha e Biscoito. O 1º clique em "Tenho onde vender" registrou sem ficar amarelo; o 1º em "Cabe no saldo" caiu num aviso por cima |
| 4 | OK, filtros e busca mantidos |
| 5 | OK, ficha com "Onde posso vender?"; Ponta de gôndola abre o Construir |
| 6 | OK pelo campo (17 + Enter põe no carrinho). "5" define 5, não soma. Carrinho: arroz "1 caixa cheia + 1 com 7", refri "8 caixas cheias + 1 com 4", total $823 |
| 7 | OK, "Pedido nº 00001", 4:56, barra |
| 8 | 🚚 parado no CD ~1 min; depois Av. Central e Rua das Montanhas; chegou "11 cx na sua doca" |
| 9–10 | **Breno testa** (não vi o encosto na doca) |
| 11 | OK, cartão "Pedido nº 00002" à direita |
| 12 | Cartão da direita: "Chamar veículo" não responde. Pela aba Pedidos funciona ("Seu veículo: 87 m") |
| 13–18 | Pendentes, esperando o PR 37 |

### Defeito principal: faixa direita engole cliques

Em tela 1456x819 (jogo 1643x674), cliques à direita de x≈1045 da tela
(jogo x≈1290) não geram linha `[Painel] clique` e não fazem nada:
- "Adicionar" no meio (x 1066) falha; na borda esquerda (x 1038) funciona
  (`Row1.Add processed=true`).
- "Chamar veículo" do cartão do pedido falha no meio e na borda.
- X do Fornecedor: falhou 3 vezes com a lista de jogadores recolhida (Tab) e
  funcionou com ela aberta.
- Coincide com a caixa do medidor de Desempenho (por baixo do Fornecedor, texto
  começa com `device=`). "Desempenho" no painel Dev não esconde o medidor.
Print: fornecedor_faixa_direita.jpg.

## 5. Móveis novos, terreno sem o shopping (antes da c4b61f1, adf62c0)

Banca de hortifrúti, ilha de congelados, freezer vertical, balcão de açougue
e estante de pães colocados e abastecidos pelo botão Dev. A banca recebeu só
uvas; a ilha só numa metade e com o interior azul claro (moveis_ilha_congelados.jpg).
Venda nesses móveis ainda não confirmada.

## Breno testa

- PgUp/PgDn e F2 no cliente Roblox.
- Volta da picape no quarteirão.
- Caminhão do fornecedor encostando na doca e a caixa aberta (passos 9–10).
- Ler EmpireVisits e EmpireLanes (precisa do "Confio neste código").
