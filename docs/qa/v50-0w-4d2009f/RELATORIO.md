# QA 0w e reteste parcial de 0j e 0s (test 4d2009f)

Data: 2026-12-28. Script de quadros: `docs/qa/v50-0k-lineup/lineup.luau.txt` (atualizado: aceita
itens fora das 100 decorações e gera quadros de 6 com as que faltavam). Em cada quadro, a seta
vermelha marca a frente (+Z). A 2ª cópia de cada item tem a frente virada para a câmera.

## 0w: decorações refeitas

| Item | Resultado |
| --- | --- |
| gazebo | ok: telhado redondo em degraus com pináculo, sem placas cruzadas, degrau do lado da seta |
| revisteiro | ok: capas para o lado da seta |
| bebedouro de coluna | ok: bica para o lado da seta |
| poltrona de massagem | melhor (encosto reclinado e apoio de pernas), mas continua toda escura: o estofado claro não aparece |
| seta de neon | acende à noite e fica apagada de dia |
| churrasqueira | sem fumaça de dia; a brasa é pequena demais para ser notada à noite |
| ponto de ônibus | apagado de dia; à noite o mapa fica claro, mas não ilumina em volta |
| outdoor | de dia e de noite parecem iguais: as lâmpadas são brancas, mas não iluminam a placa |

Prints: `W1-corrigidas-dia.jpg`, `W2-luzes-noite.jpg`, `W3-luzes-dia.jpg`.

## As 76 que faltavam (quadros R01 a R13)

Nenhuma flutua ou atravessa o chão, e as 4 rotações giram certo em todas. A frente está no
lado da seta onde dá para ver (cofre, quadro de avisos, totem de carregar celular, banca de
frutas, granel, expositor de papelão, armário de arquivo, casinha de cachorro e jardim vertical).

Ficaram feias ou pequenas demais:
1. **gnomo de jardim**: quase invisível, um pontinho azul.
2. **pufe (bean_bag)**: bolinha marrom pequena.
3. **tela de projeção**: a tela é escura, deveria ser branca.
4. **rede (hammock_stand)**: armação fina, a rede quase não aparece.
5. **cabine de DJ**: o neon magenta fica aceso também de dia (talvez seja de propósito).

Prints: `R01.jpg` a `R13.jpg`. A lista de itens de cada quadro está no começo do script.

## 0j e 0s no jogo (Studio, DEV com Rojo)

- (0j 3) Os atributos `Played_*` do SoundService sobem durante o jogo (2 → 3 em segundos). Pelo
  painel não deu para ler os nomes inteiros.
- (0j 4) L com o Fornecedor aberto abre só Minha empresa, sem o menu lateral.
- (0j mapa) "Escola" fica logo abaixo da "Rua das Montanhas", sem encostar no nome
  (`0j-mapa.jpg`).
- (0s) Contratar funcionários mostra 3 candidatos por função (nome, nível e salário), a equipe
  com nomes e 4 funções que rolam bem (`0s-contratar.jpg`). **Defeito:** quem já foi contratado
  aparece de novo como candidato. Exemplo: "Iara Gomes" está no caixa e há o botão "Contratar:
  Iara Gomes", e o mesmo acontece com "Fábio Lima" no faxineiro.
- F1 no Play do Studio abre a ajuda do Studio no navegador, então Ajustes por F1 não dá para
  testar no Studio.

## Breno testa

- 0j (1) e (2): cinema com espectadores e academia no pátio. É preciso montar as duas empresas, e
  o terreno de teste está cheio.
- 0i (2) a (4): oficina com peça faltando, repositor e filtro de óleo, e jogo em inglês.
