# QA 0bn, 0bp, 0bi e 0bl com a tela (Studio Play no DEV, test 6628c74, Modo de teste)

## 0bn: lotação e fps (dentro da loja demo, 2 min por passo)

| Clientes | FPS | Mediana | p95 | Memória | Bonecos |
| --- | --- | --- | --- | --- | --- |
| 12 | 59 | 16,7 ms | 18,6 ms | 3569 MB | 8 |
| 20 | 59 | 16,6 ms | 18,4 ms | 3537 MB | 29 |
| 30 | 59 | 16,6 ms | 20,3 ms | 3550 MB | 37 |
| 40 | 59 | 16,6 ms | 18,7 ms | 3565 MB | 46 |
| 40 andando | 58 | 16,6 ms | 19,5 a 20,5 ms | 3566 MB | 43 a 46 |
| 60 | 57 | 16,6 ms | 24,6 ms | 3622 MB | 62 |
| 100 | 47 a 49 | 17,0 ms | 39 a 44 ms | 3685 MB | 93 a 98 |
| 150 | 39 a 40 | 17,0 ms | 84 a 93 ms | 3759 MB | 126 a 133 |
| 200 | 29 a 32 | 16,9 ms | 136 a 143 ms | 3854 MB | 156 a 168 |

- Até 60 clientes o jogo fica liso. O Studio limita a 60 fps, então até 40 só dá para dizer que
  não cai.
- Com 100 começam os soluços, e o p95 sobe para cerca de 40 ms.
- Com 150 e 200 o jogo trava de verdade.
- Com 200, a loja nunca passou de 168 bonecos.
- O Studio ficou estável.
- O ritmo do servidor não aparece no painel.
- Com 40, um cliente mostrou "Fila cheia demais.". Com 200, vários "Demorou demais na fila!".
- Breno testa: se os clientes andam aos saltos (pelas capturas não dá para ver) e a medição no
  Player, sem o limite de 60 do Studio.

## 0bp: mercadoria unidade por unidade

- **Defeito:** nas duas geladeiras de bebida, depois de "Montar e abastecer empresa demo", as
  latas apareceram no chão, em volta e na frente das geladeiras, e não nas prateleiras
  (0bp-latas-no-chao.jpg).
- **Defeito:** uma geladeira marcada "Vazio" continuava mostrando as garrafas do próprio asset,
  que deveriam sumir (0bp-geladeira-vazia-com-produtos-do-asset.jpg).
- A gôndola de autopeças mostra as peças sentadas nas prateleiras, e os clientes andam com a cesta
  vermelha na mão (0bp-gondola-e-cesta.jpg).
- Breno testa: o braço indo à prateleira, se cada venda tira exatamente uma unidade (pelas
  capturas paradas não deu para pegar o momento), a sacola de quem paga e a cesta largada por
  quem desiste. O vídeo também fica com ele, porque não tenho gravador liberado.

## 0bi: correções

- O cinema agora é uma sala fechada, com teto, paredes, carpete e poltronas vermelhas
  (0bi-cinema.jpg).
- A cena do entardecer está com ClockTime 17,51 e luz alaranjada (0bi-entardecer.jpg).

## 0bl: sons

- Os 9 ids carregam no Studio, entre candidatos e alternativas.
- Durações: espresso 10,1 s, ambStore 36 s, notify 0,39 s, water 36 s, creak 13,2 s, scoop 2,3 s,
  9112821242 36 s, 9120557629 36 s e 9120830761 1,5 s.
- Breno testa: ouvir. Daqui não tenho áudio.
