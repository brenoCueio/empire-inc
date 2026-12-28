# QA 0k2: reteste da colocação nos ladrilhos brancos (test 604ea80)

Data: 2026-12-28, Studio no PC do Breno, place DEV com Rojo, modo Play.

## Ladrilhos brancos lisos

- Colocar **funciona**: cone de trânsito (2 vezes), bebedouro de coluna e fogueira de pátio. O
  contador de itens sobe (268 → 272) e o saldo cai o preço certo.
- Logo depois de cada colocação que deu certo, aparece em vermelho **"Já tem algo nesse lugar."**
  Parece que o mesmo clique chega duas vezes: a primeira coloca e a segunda é recusada na mesma
  célula. Não cobra duas vezes.
- Com o cursor na grama fora do terreno aparece **"Compre esta parcela para construir aqui."**
  (a grama ao lado é de uma parcela à venda). Não vi "Fora do seu território".
- **Provável causa da falha de antes:** com o painel Saída (Output) do Studio aberto, o holograma
  ficou longe do cursor, cerca de 140 px à direita e 300 px abaixo, em cima da grama. O clique
  então mirava a grama, e nada era colocado nos ladrilhos. Ao fechar a Saída, o holograma voltou a
  seguir o cursor e a colocação funcionou na hora. Pode ser só do Studio, porque o painel encolhe a
  janela do jogo. Vale conferir se o cálculo do raio usa `GuiInset` ou o tamanho do viewport depois
  de redimensionar.
- O texto "-$180,00" que aparece ao colocar surge longe do item, em cima da grama à esquerda.
- A câmera do modo Construção se desloca sozinha entre um clique e outro, mesmo com o mouse
  parado no meio da tela.
- A busca "fogueira" não achou nada, e "fog" achou "Fogueira de pátio".

## Outros pontos do 0k2

- (3) O HUD "Empire Tycoon Inc. · DEV · rev. 0" aparece no topo ao centro, legível, e some no
  Construir (print 01).
- (5) Fogueira de pátio: a miniatura do catálogo e a peça colocada de dia não mostram mais a chama.
  **Breno testa** se ela acende ao entardecer.
- (2) Piano num vão de 1 célula e (4) aparência do bebedouro de coluna: **Breno testa**. Com a
  câmera de cima não dá para ver o bebedouro de perto.

## Do 0i, de passagem

- Apareceu o aviso "O faxineiro não consegue chegar à mesa: caminho bloqueado. Abra espaço no
  ponto marcado." (print 03). O aviso de caminho bloqueado funciona. Não deu para ver a marca
  vermelha no chão nessa câmera.
