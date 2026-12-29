# QA de tela: 0ao, 0ar e 0as (Studio, Play, Modo de teste, 29/12)

## 0ao
1. **"Selecionar vários" passou.** Fica na barra de cima, vira "Selecionando: toque nos itens" e fica
   azul (01, 02).
2. **Conta-gotas e "Salvar cor" passaram.** Aparece o aviso "Cor salva em Minhas cores (1 de 8)" e a
   cor entra em "Minhas cores". Com uma cor da paleta deu "(2 de 8)" (03). Num item nunca pintado o
   log mostra "Conta-gotas leu nil nil nil", e a cor salva vem da paleta mais próxima.
3. **A picape aparece em frente à doca, em casa (14).** Passou.
4. Cenas:
   - **Passaram 4:** semáforo (04), doca abrindo (06), picape carregando (08) e geladeiras (09). Na
     doca, a porta abre quando o jogador anda até ela. A picape tem caixas na caçamba, mas o aviso
     "Comprar carga" cobre parte da cena. Nas geladeiras aparecem "Refrigerante lata · 30", Arroz
     48/24 e "Vazio · toque repor".
   - **Shopping (05):** 2 lojas, quiosque, totem e banheiro estão lá. As lojas são só paredes
     brancas, sem teto nem placa.
   - **Defeito no cinema (07):** é um carpete com 3 fileiras de cadeiras ao ar livre e de dia, sem
     paredes nem sala escura. A câmera fica de costas para a tela, então não deu para ver o filme.
   - **Defeito no entardecer (10):** continua claro, e o relógio do cliente estava em 17,13 (17:08),
     não em 18:12.
   - Fora do Modo de teste os botões de cena não aparecem.

## 0ar
- **O Mecânico existe e a contratação funciona.** Ele custa $6, $7 ou $9 por minuto conforme o nível
  (o roteiro dizia $7) e sai do ponto de espera. Ainda falta conferir no box o tempo de ~2/3 e o
  aviso do gerente: **Breno testa.**
- **Cardápio do açaí passou (11, 12).** O Modo de teste não monta a estação de açaí, então coloquei
  uma pelo Construir. O botão "Cardápio" aparece na lista de expositores e abre 3 tamanhos e 4
  adicionais com Ligado/Desligado. Ao desligar o 700 ml o botão mostra "Cardápio (1 desligado(s))".
  Desligar o último tamanho é recusado com o aviso "Deixe pelo menos um tamanho no cardápio."
  Se os clientes param de pedir o 700 ml: **Breno testa.**

## 0as
- **As três funções aparecem e são contratadas, até 2 de cada.** São Recepcionista ($5/6/8),
  Vendedor ($7/8/10) e Bilheteiro ($4/5/6).
- **Defeito: o recepcionista e o vendedor ficam parados na calçada (13).** As posições são
  (-1199, -544) e (-1180, -544), que são o ponto de espera. Isso acontece porque o Modo de teste
  não monta hotel nem concessionária (DevToolsService só monta loja, oficina, cinema e academia).
  Sem quartos nem carros, `spotAt` devolve nil e o boneco fica no ponto de espera. Sugestão: montar
  hotel e concessionária no Modo de teste, ou não deixar contratar sem o negócio.
- O bilheteiro e o mecânico saíram do ponto de espera.
- **Não deu para testar** se os negócios rendem mais com equipe e voltam ao ritmo de antes ao
  demitir, porque precisa de hotel e concessionária no terreno real e vários minutos de jogo:
  **Breno testa.**

Observação de ferramenta: depois de clicar em outro botão, às vezes o primeiro clique no painel não
pega. Parece coisa do controle remoto, não do jogo.
