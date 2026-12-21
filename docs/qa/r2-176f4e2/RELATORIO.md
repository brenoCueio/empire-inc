# QA manual — main 176f4e2

Data: 20/12/2026, das 21h48 às 22h03. Studio no PC do Breno, Rojo 7.8.1
reiniciado e reconectado depois do pull. O perfil migrou para a v4 no primeiro
Play. Capturas nesta pasta.

Resumo: 12 OK e 2 OK com ressalva. Nenhum erro de script do jogo no Output.
Problemas novos: os botões de teste cobrem o botão "Meu território", e a trava de
sessão voltou a expulsar o jogador ao parar e dar Play logo em seguida.

| Passo | Resultado | Capturas |
| --- | --- | --- |
| 1 Parcela na frente e reembolso | OK | 01a, 01b |
| 2 Rótulos do Expandir | OK (ressalva) | 02a, 02b |
| 3 Supermercado demo | OK | 03a, 03b, 03c |
| 4 Escala | OK | 04a, 04b, 04c |
| 5 Escada até o mezanino | OK | 05 |
| 6 Cantos das paredes | OK (ressalva) | 04a |
| 7 Construção | OK | 07a–07e |
| 8 Modelos importados em pé | OK | 08 |
| 9 ParkedCars | OK | 03b |
| 10 Mapa e diamantes | OK | 10, 01a |
| 11 iPhone e iPad | OK | 11a–11e |
| 12 Neblina e placa | OK | 12a–12d |
| 13 Sair e entrar de novo | OK | 13 |
| 14 FPS e peças | OK | 14 |

## Detalhes

**1 — OK.** A parcela inicial fica colada na calçada da rua, com a placa na
frente. O saldo foi de $2.995 para $15.080 com o reembolso; as construções
antigas sumiram, como esperado na migração.

**2 — OK com ressalva.** Os rótulos ficam deitados no chão, sem sobreposição;
os preços ficam nas parcelas verdes e os premium no anel de fora. O botão Sair do
painel só aparece rolando a lista até o fim; num monitor de 1456 px ele fica
escondido na primeira vista.

**3 — OK.** O botão "Montar supermercado demo (teste)" montou a loja na hora.
O território T1 ficou com 191 itens. O aviso com "colocados/ignorados" não ficou
na tela tempo suficiente para eu ler, então contei pelo Workspace: 191.

**4 — OK.** Com o boneco dentro da loja: gôndolas e prateleiras na altura da
cabeça, caixas na altura da cintura, geladeiras no fundo um pouco mais altas que
o boneco, porta-paletes no canto. Proporções coerentes.

**5 — OK.** O boneco subiu a escada andando (Humanoid:MoveTo) do chão (Y 4,2)
até o mezanino (Y 16,2). O corrimão escuro aparece. Observação: o mezanino não
tem guarda-corpo na borda que dá para dentro da loja.

**6 — OK com ressalva.** Os cantos de tijolo estão fechados. Vi uma fenda
triangular clara onde uma parede branca encontra a parede com janela (04a, à
direita do centro). Vale conferir de perto.

**7 — OK.**
- A grade aparece bem no térreo (07a).
- As miniaturas da Loja estão grandes e legíveis (07b).
- Um arrasto rápido colocou 8 pisos seguidos, sem pular células (07d).
- Parede e prateleira couberam na mesma célula (07e, de 199 para 201 itens).
- A aba Logística aparece com doca, vaga, porta-paletes e palete (07c).

**8 — OK.** A casa C (House3) está em pé, com 11,6 de altura; as casas A e B
também (08).

**9 — OK.** `Workspace.City.ParkedCars` tem 38 carros; aparece um na rua em 03b.

**10 — OK.** O mapa cobre o HUD e a lista de jogadores, e o botão Fechar fica
visível. A pílula de diamantes mostra o 0 inteiro. Os nomes na borda do mapa
ainda são cortados ("GARAGEM & CONCESSIO", "RO DE DISTRIBUIÇÃO").

**11 — OK.** iPhone 14 e iPad (10ª geração): minimapa no canto superior direito
e sem joystick no Construir. Ressalvas:
- No iPhone, o painel do catálogo cobre as ferramentas Duplicar, Pintar e Vender
  (11c) e o botão do Roblox fica sobre o Colocar.
- Em todos os aparelhos, os botões de teste (+$1.000, Liberar premium, Montar
  supermercado) cobrem o botão "Meu território" e parte do saldo no iPhone (11b).

**12 — OK.** De dia a névoa é leve (12a); de noite ela escurece junto com o céu
e os postes acendem (12b). As placas agora têm dois postes e o endereço fica
livre (12c, 12d).

**13 — OK.** Depois de parar e dar Play, os 201 itens voltaram e o saldo ficou
em $14.560 (13).

**14 — OK.** Com a loja montada e 1 jogador: 60 FPS (RenderStepped, 5 s).
Peças: 13.585 BaseParts no servidor e 5.012 no cliente (streaming ligado).
Memória total do Studio: 3.524 MB, contando o editor.

## Output

- Nenhum erro de script do jogo.
- Ao dar Play de novo 1 minuto depois de parar, o perfil ficou travado:
  `[DataService] carregar 3183035033: locked (tentativa 1..6)`,
  `perfil de 3183035033 não carregou: locked`, e o jogador foi expulso com
  "Seus dados ainda estão sendo salvos em outro servidor" (11a). Depois de uns
  5 minutos entrou normal. No Studio a trava deveria ser liberada ao parar.
- `[Rojo-Warn] Could not swap instances Lighting and Lighting during sync
  replacement: Cannot change Parent of type Lighting` ao reconectar o Rojo.
  Mesmo assim, a névoa e a iluminação novas apareceram no jogo.
