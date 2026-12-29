# QA 0bo: peças do shopping (quadros CA e CB, test 4fa5f31)

- **Robô corrigido:** à noite, os olhos e os botões coloridos acendem e há um facho azul no chão
  (CB-robo.jpg).
- **Escada rolante:** os degraus sobem pela rampa entre os dois patamares, e o vidro e o corrimão
  ficam paralelos à subida. Tem o tamanho certo para um andar e o acabamento é limpo, com faixas
  amarelas nas pontas. O movimento fica para o teste com a tela.
- **Placas:** "MODA", "SUPERMERCADO" e "CAFÉ" aparecem em letras brancas sobre fundo escuro e se
  leem de longe. À noite o filete acende e ilumina a parede logo abaixo. A palavra curta ocupa só
  o meio da placa, e "SUPERMERCADO" ocupa quase tudo. Pode ser uma escolha: o texto usa
  TextScaled.
- **Luminárias** (de embutir e linear): ficam no alto, na altura do teto, e à noite jogam no chão
  uma mancha de luz grande e uniforme. De cima, o difusor parece cinza porque a câmera vê o lado
  de trás. Confiro o lado aceso de baixo com a tela.
- Sem defeitos novos.

Ajuste no script de quadros (lineup.luau.txt): o texto das placas com TextKey agora é preenchido
em português. Sem isso, as placas saíam vazias no Studio, porque quem escreve o texto é o
cliente do jogo.
