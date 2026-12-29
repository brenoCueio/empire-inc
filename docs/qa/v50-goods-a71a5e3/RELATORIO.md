# QA da correção das geladeiras (quadros GA a GH do goods.luau.txt, test a71a5e3)

## Expositores importados (GF cheio, GG metade e girado, GH vazio)

- **A correção das latas funcionou.** Nos três quadros, nenhuma lata ou garrafa fica no chão.
- As duas geladeiras de porta de vidro mostram a mercadoria dentro, sentada nas prateleiras e com
  as etiquetas de preço do modelo (GF-geladeira-de-perto.jpg).
- Em GH (vazio), as geladeiras e as prateleiras ficam vazias, sem as garrafas do modelo.
- Em GG, a metade aparece, e nada sai do lugar com o giro de 90°.
- **Gôndola da mercearia (shelf_grocery):** em GF ela aparece cheia de pacotes escuros e verdes
  (GF-gondola-mercearia.jpg). Em GH, vazia, ficam só alguns pontinhos verdes e amarelos na borda
  das prateleiras. Não consigo dizer com certeza se são restos dos produtos desenhados do modelo:
  vale um olhar de perto no jogo.
- **Geladeira larga de 4 portas (fridge):** as portas são brancas e opacas. Em GF, de trás, e em
  GG, de frente, não dá para ver iogurte nenhum (GG-geladeira-portas-brancas.jpg). Ou o vidro
  dessa geladeira esconde a mercadoria, ou ela não está sendo colocada lá.

## Expositores próprios (GA a GE)

- GA (cheio): os 11 formatos ficam sentados nas prateleiras, sem atravessar laterais, fundo ou
  vidro. A gôndola larga de 2 seções mostra bolas de um lado e latas do outro.
- GB (metade): enche de baixo para cima, metade visível.
- GC (1 unidade): uma peça só em cada seção.
- GD e GE não abri. Pelo GA ao GC, a lógica está certa.

Ajuste no quadro: os quadros GF a GH abriam com o aviso "Tecnologia de migração de iluminação",
que cobria a tela. Para conferir, gerei cópias com Lighting.Technology = Future.
