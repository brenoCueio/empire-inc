# QA 0k: decorações lado a lado (ItemModel, fora do jogo)

Data: 2026-12-28. Código da test aee2dc0 (o desenho das decorações não mudou até 604ea80).

## Como foi feito

O script `lineup.luau.txt` (rodar com `lune run`, salvo como `.luau` em `build/`) monta, com o
próprio `ItemModel.build`, quadros de 4 decorações. Cada uma aparece nas 4 rotações (r = 0 a 3,
da esquerda para a direita), com uma seta vermelha no chão do lado da frente. A frente usada é
+Z local, a mesma da geladeira e do caixa eletrônico. Os quadros são abertos no Studio em modo de
edição, sem Command Bar e sem rodar o jogo. O quadro B é à noite, com as luzes `Night` acesas e as
peças `NightGlow` em neon.

Foram 24 decorações em 6 quadros (A a F), cerca de 1 em 4 das 100.

## Resultado

| Item | Frente para o cliente | Rotações | Flutua | Noite |
| --- | --- | --- | --- | --- |
| fliperama (arcade_cabinet) | sim, tela e painel na frente | ok | não | – |
| revisteiro (magazine_rack) | **não**: revistas e prateleiras ficam do lado de trás | ok | não | – |
| bebedouro (drinking_fountain) | **não**: bacia e bica na parte de trás | ok | não | – |
| máquina de garra | sim | ok | não | – |
| luminária de chão, poste de lanterna, lanterna de pedra | – | ok | não | acendem |
| fogueira de pátio | – | ok | não | chama visível também de dia (já anotado) |
| jukebox | sim | ok | não | – |
| cabine de foto | sim (entrada na frente) | ok | não | – |
| totem de autoatendimento | sim | ok | não | – |
| estante de troféus | sim (vidro na frente) | ok | não | – |
| pergolado, poço dos desejos, lago | – | ok | não | – |
| gazebo | – | ok | não | telhado com placas sobrepostas e tortas |
| cone, caixa de som, bebedouro de pássaros | ok | ok | não | – |
| seta de neon | ok | ok | não | **luz rosa acesa de dia** |
| carrinho de flores, churrasqueira, ponto de ônibus | ok | ok | não | churrasqueira e ponto acendem de dia |
| poltrona de massagem | ok | ok | não | – |

## Defeitos

1. **revisteiro** e **bebedouro de parede** estão de costas: o detalhe é desenhado em `-D/2`
   (fundo da célula), mas a frente do jogo é +Z. O cliente vê só a chapa de trás. No jogo isso
   aparece como "caixa cinza" (já relatado no 0k parcial).
2. **seta de neon**, **churrasqueira** e **ponto de ônibus** têm luz acesa de dia (luz sem o
   atributo `Night`, ou acesa por padrão).
3. **gazebo**: telhado feito de placas inclinadas que se cruzam e ficam tortas.

## As 3 mais feias

1. poltrona de massagem: bloco preto sem forma de poltrona.
2. bebedouro de parede: de costas, parece um caixote.
3. gazebo: telhado quebrado.

## Breno testa

- As outras 76 decorações (o script gera qualquer quadro; basta trocar a lista `FRAMES`).
- As luzes à noite dentro do jogo, com o ciclo real de dia e noite.
