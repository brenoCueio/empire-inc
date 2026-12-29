# QA na tela: cena 8, térreo do shopping e C2 (test cb7785a, Studio Play)

Feito em 29/12/2026, no Studio Play (Modo de teste). Os números saem do painel de desempenho, depois de 2 a 2,5 min em cada lotação.

## Cena 8, compra de um cliente
- Defeito: a placa da geladeira p289 diz "Refrigerante lata · 30", mas a geladeira está vazia por dentro. No cliente ela nem tem a pasta `Goods` (imagem 08). A p290, marcada "Vazio", tem `Goods` com 0 peças.
- A câmera começa de frente para as geladeiras e depois volta a seguir o boneco do jogador. Por isso não deu para ver as etapas da compra.

## Térreo do shopping
- Fachada, estacionamento e átrio estão bons (imagens 01, 02, 03 e 05).
- A laje cobre só as lojas, e o átrio fica aberto. De cima isso não fica estranho. A torre do elevador fica solta acima do átrio.
- Defeito: o gerente avisou "N clientes saíram sem comprar no último minuto: caminho até o caixa bloqueado". Foram 7, depois 5 e por fim 53 (imagem 04).
- Só existem 2 itens `checkout` em T1, em (-1301,-446) e (-1297,-502), e não 4.
- Há um `pallet_rack` (p389, em -1285,-434) e um `stove` (p322, em -1299,-426) junto do caixa do supermercado. A fila de clientes se amontoa ali (imagens 06 e 07). Esse pode ser o bloqueio.
- Nenhum carro de cliente apareceu num raio de 200 studs, então as vagas ficaram vazias.
- Dentro do supermercado, do café e do banco a câmera bate nas paredes. Esses prints ficam para os quadros MA a MG.

## 0bn no shopping (câmera aérea)
| Clientes | Bonecos | fps | med | p95 | srv | npcs | c2 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 60 | no servidor | 43 | 16,6 ms | 56,8 ms | 44 Hz, 61 ms | 68 | 0/0/0 |
| 100 | no servidor | 34 | 18,7 ms | 121,8 ms | 31 Hz, 135 ms | 108 | 0/0/0 |
| 200 | no servidor | 12 | 26,3 ms | 301 ms | 9 Hz, 255 ms | 198 | 0/0/0 |
| 60 | no aparelho (C2) | 50 | 16,7 ms | 22,1 ms | 51 Hz, 20 ms | 13 | 58/0/35 |
| 100 | no aparelho (C2) | 50 | 16,6 ms | 23,4 ms | 49 Hz, 22 ms | 11 | 91/0/32 |
| 200 | no aparelho (C2) | 50 | 16,7 ms | 23,4 ms | 51 Hz, 22 ms | 10 | 186/0/35 |
| 200 | C2, câmera perto | 49 | 16,4 ms | 35 a 41 ms | 46 a 51 Hz | 20 a 26 | 183/15/34 |

Com o C2, 200 clientes rodam como 60. O servidor e o p95 deixam de travar.

## C2 de perto
- Os bonecos andam no chão, viram para onde andam e são simples, sem rosto (imagem 17).
- Defeito: um boneco atravessou o chafariz por cima da água (imagem 18).
- Defeito: um grupo grande fica amontoado do lado de fora, à direita da entrada.
- Defeito: de cima quase ninguém aparece, então o shopping parece vazio (imagem 16).
- Não vi cesta nem porta abrindo.
- Defeito pequeno: com o C2 desligado, o botão do painel fica sem texto.

## Não feito
- Reposição: o expositor pede "Pegue uma caixa no depósito", mas os racks estavam vazios, e "Entregar pedidos agora" não trouxe caixas.
- 0bj e escada rolante: não há roda-gigante, carrossel nem escada rolante no mundo (busca por ItemId deu 0). A "Cena: shopping" respondeu "Fila cheia".
- 0bh no app (Roblox Player): Breno testa.

## Quadros MA a MG (docs/qa/v50-mall, main 04b4f0b)
- MC, supermercado (bom): caixas com operadores, fila com cestas e a fachada de vidro para o estacionamento.
- ME, átrio (bom): o supermercado aparece pelo arco, e o estacionamento pela entrada.
- MA e MB, fachada de dia e de noite: a câmera não pega a fachada. Aparecem o estacionamento à esquerda e uma faixa escura que segue reto até o horizonte.
- MD, corredor: a câmera nasce dentro de um porta-pallets e só mostra caixas e a parede.
- MF, café: mostra o átrio com a porta do supermercado. Não aparece balcão nem mesa de café.
- MG, banco: mostra o átrio com bancos e pessoas. Não aparecem os guichês.
As câmeras de MA, MB, MD, MF e MG precisam ser reajustadas.
