# Roteiro: terreno cheio (limite de 10.000 itens)

Cerca de 10 minutos. Use o Modo de teste: nada é salvo no progresso de verdade.

1. Abra o painel de teste e toque em "Montar terreno cheio: 3000 itens". O
   medidor de desempenho abre sozinho. Espere parar de montar.
2. Anote do medidor: quadros por segundo e memória, parado na calçada.
   Print.
3. Entre no Construir. A barra de cima mostra a quantidade de itens. Mova o mouse com um
   freezer na mão: o fantasma acompanha sem travar? Ponha 3 peças, mova
   uma, copie um grupo e desfaça.
4. Suba e desça dois andares. Trava? Por quanto tempo?
5. Repita os passos 1 a 4 com 6000 e depois com 10000.
6. No log do servidor, copie as linhas "[Terreno cheio]" (itens, peças 3D, bytes,
   segundos) e qualquer "[ShopService] volta da loja demorou".
7. Com 10.000 itens, deixe a loja aberta 2 minutos: clientes entram, compram e
   pagam? Tente pôr mais uma peça: aparece "Limite de itens do território atingido".
8. Se der, repita os passos 1 e 2 no celular com os três tamanhos.
9. Saia do Modo de teste e confira que o seu terreno voltou igual.

Bom: 30 quadros ou mais no celular com 10.000 itens. Abaixo disso, anote em qual
tamanho ficou ruim: é esse número que decide o `MAX_PARTS`.

## Reteste: trocar de terreno cheio sem travar

Defeito visto na c9cbdf1: pedir 10.000 com 6.000 montados dava "Script timeout".

1. Modo de teste, "Montar terreno cheio" com 6.000. Esperar a linha `[Terreno cheio]`.
2. Pedir 10.000 por cima. O terreno antigo some aos poucos e o novo sobe.
3. Sair do Modo de teste com os 10.000 montados. O terreno real volta, com os
   botões Território e Construir.
4. Conferir que o log não tem "Script timeout".

Anotar as linhas `[Limpeza]` do log do servidor em 2 e 3 (segundos no total,
segundos de servidor e quadros). Na 1f6d90e a limpeza de 10.000 levou ~5 min.
