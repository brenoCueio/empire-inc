# Pendências na 322d5b1: Fornecedor 11 a 18, máquinas e fichas (02/01/2027)

Studio Play, lugar DEV, Modo de teste. Cobranças reais desligadas.

## Fornecedor (docs/qa/v50-fornecedor/ROTEIRO.md)

- Com o shopping demonstrativo, não dá para comprar: "Faltam 14 espaços no depósito". O
  depósito da demonstração já vem cheio. Colocar mais um porta-paletes no
  estacionamento não liberou espaço. Passei para "Terreno vazio" com dois
  porta-paletes e uma porta de doca (48 espaços livres).
- 11. OK. "Eu busco" com 160 latas (14 caixas, 2 viagens da picape). O painel
  fecha e aparece o cartão "Pedido nº 00001, Passo 1 de 6".
- 12. **Achado:** o botão "Chamar veículo (N)" do cartão não respondeu ao
  clique. A tecla N funcionou: a picape aparece dourada na rua.
- 13. A rota dourada aparece no minimapa e o contador de metros baixa enquanto
  se dirige. Pela ferramenta não consegui seguir a rota: saí da rua e o contador
  voltou a subir. **Breno testa** de 13 a 16.
  - **Achado:** ao chegar perto, a picape ficava girando e mudando de lugar.
  - **Achado:** o único aviso perto dela é "Picape, Descarregar", e nenhum
    "Dirigir". Só consegui sentar andando de ré contra a cabine.
  - Com o botão Território o jogador volta para casa sentado na picape.
- 17. OK:
  - Comprei a van no Modo de teste ($45.000). O "Terreno vazio" tira a van da
    frota, então tive de comprá-la de novo.
  - O pedido nº 00002 com "Motorista busca" (9 caixas, $14 de motorista)
    aparece em Pedidos com barra e "Chega em 1:52".
  - O ícone da van anda pela Rua do Porto no mapa.
  - As caixas chegaram à doca ("Recebimento, Pegar caixa").
  - O "Chega em" passou de 1:52 para 1:37 em uns 3 minutos e meio, e depois o
    pedido chegou. Breno confere se o tempo mostrado bate.
- 18. Não testado: o Modo de teste não salva, então sair e entrar perde o pedido.
  **Breno testa** na TESTE.

## Máquinas automáticas (docs/qa/v50-maquinas/ROTEIRO.md)

- 1. A busca "maquina" mostra as máquinas de café, refrigerantes, chicletes,
  pelúcia e salgadinhos.
- 2. Coloquei a máquina de refrigerantes. De cima ela parece deitada no chão;
  de perto está em pé, com a tela e as latas. Breno confere de perto.
- 3. OK. Com a caixa de refrigerante da doca, o aviso diz "Repor" e aparece
  "Repôs 4 un. de refrigerante lata".
- 4. Não testado (não havia caixa de macarrão à mão).
- 5. Um cliente veio até a máquina e comprou: "Vendas hoje: 1 un., $6".
  A loja não estava aberta.
- 6. OK. Sem caixa, a tecla E abre "Gerenciar", com estoque 27/48, vendas,
  faturamento $6, custo $4, lucro $2 e a lista de produtos.
- 8. OK. Desligar mostra "Desligada, até 0 clientes/min"; Ligar volta a
  "Funcionando".
- 9. OK. Nível 2 por $480: a capacidade sobe de 48 para 72.
- 10. OK. Aba Todas: "Mais lucrativa em 7 dias: Máquina de refrigerantes nº 1
  ($2,00)", em Bebidas.
- **Achado no Output:**
  `[Economy] recusado para 3183035033: duplicate (machine.sale)  -  Servidor - EconomyService:56`
- 7, 11, 12 e 13 a 16 (autoatendimento e totem): **Breno testa.**

## Fichas (docs/qa/v50-maquinas/ROTEIRO_FICHAS.md)

- Coloquei o fliperama, o carrinho de moedinha e a poltrona de massagem.
- 3. Em 3 minutos apareceram clientes em todas: um jogando de frente no
  fliperama, outro no carrinho e outro sentado na poltrona.
- 11. OK. E no fliperama abre o painel com Ficha $3, Usos hoje 5, faturamento
  $15, Desligar, Ver no Construir e Melhorar. Não aparecem produtos nem
  "Pedir reposição".
- 14. OK. Finanças mostra a linha Entretenimento com $37, e as movimentações
  aparecem como "Venda em máquina".
- 4 a 10, 12, 13 e 15 (animações, flash, pebolim com dois, pelúcia, retirar):
  **Breno testa.**
