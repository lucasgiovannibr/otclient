---
tipo: analise
status: em-andamento
area: npc
versao: "15.40"
---

# Janela de conversa com NPC (NPC Dialog): análise e roteiro de correção

Análise feita em 2026-12-06 comparando o módulo `modules/game_npctrade` com o cliente oficial 15.40.
Este arquivo é o plano de trabalho; o que já foi feito está marcado em cada etapa da seção 6.

**Situação em 2026-12-06**: etapas 1 a 20 feitas e testadas **offline** (`powershell -File tools\run_lua_tests.ps1
-Suite npcdialog`, 86 verificações, capturas `wtest_npc1..7.png` na pasta de configuração do cliente). Dos 22
itens da seção 5, 21 estão feitos; o 15 (exaustão) ficou sem mudança. As etapas 7 e 8 corrigiram o que os
prints oficiais mostraram (seção 6). **Nada foi testado em jogo**: o roteiro está na seção 7 e as dúvidas
na seção 8. Nada foi commitado.

## 1. Fontes conferidas

| Fonte | O que deu |
|---|---|
| `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\NpcDialog.qml` | Janela oficial (extraída do `client.exe` 15.40, recurso zlib em `0x16385c2`) |
| `...\recursos-exe-1540\NpcTrade.qml` | Painel de compra e venda à direita |
| `...\recursos-exe-1540\ChatInput.qml`, `ChatOutput.qml`, `Chat.qml` | Linha de digitação, área de texto e console usados pela janela |
| `...\recursos-exe-1540\TibiaDialog.qml`, `TibiaStyle.qml` | Moldura de diálogo, margens, cores e fontes oficiais |
| `D:\OT SERVER\PARSE-CLIENT\1540\bin\client.en.qm` | Textos oficiais (chaves `npc_dialog_*`, `npc_trade_*`, `chat_*`) |
| `client.exe` (texto solto) | Marcação de texto do NPC: `\{([^\}]*)\}`, `\{([0-9]+)\|([^\}]*)\}`, `\{(#[0-9a-fA-F]{6})\|([^\}]*)\}`, link `<a href="\1" style="color:%1; text-decoration:none">`, recuo `<p style="margin-left:%1px; text-indent:-%1px">` |
| `pacotes 1540\servidor_para_cliente\chat\0x1C_NPCTALKPARTERS` e `decompilado\funcoes\14065dff0.c` | Pacote que abre, atualiza e fecha a janela |
| `pacotes 1540\cliente_para_servidor\chat\0x9E_CLOSENPCCHANNEL` | Pacote de fechar o canal de NPC (só opcode) |
| `graphics_resources.rcc` (`images/`) | `blue-golden-flag-banner`, `backdrop-npcdialog-podestal`, `icon-npcdialog-multiplenpcs`, `icons-npcdialog`, `skin/classic/button-contextmenu-12x12-*` |
| Canary `data/modules/scripts/npc/npc_dialog.lua`, `npclib/npc_system/*`, `Game::playerCloseNpcChannel` | Quando o servidor manda 0x1C e o que faz com 0x9E |
| Notas de versão (TibiaWiki/Fandom "Version 15 Updates", tibia.com) | Regras de comportamento (ver seção 3) |

## 2. Protocolo (conferido, sem divergência)

`0x1C` (servidor → cliente), igual ao `14065dff0.c` e ao `ProtocolGame::parseNpcChatWindow`:

```
u8   opcode 0x1C
bool fechar            (1 = fecha a janela; nada mais vem)
u8   quantidade de NPCs   -> u32 id de cada NPC (talk partners)
u8   quantidade de botões -> u8 ícone, string16 palavra
```

Ícones (`KEYWORDBUTTONICON_*`, número usado pelo Canary e pelo nosso `trader_const.lua`; números conferidos
na tabela do enum protobuf do `client.exe`, etapa 17): 0 trade geral, 1 poções, 2 equipamento, 3 sail, 4 deposit all,
5 withdraw, 6 balance, 7 yes, 8 no, 9 bye. A folha `icons-npcdialog.png` (10 × 32 px) está na ordem
sail, trade, poções, equipamento, balance, deposit, withdraw, yes, no, bye; o `IconSpriteIndex` já bate.

Imagens do módulo: as quatro são idênticas pixel a pixel às do rcc.

Canary: o NPC entra na lista ao cumprimentar (`NpcDialog.add`) e sai no bye, ao se afastar ou no fim da
conversa (`NpcDialog.remove`); cada mudança reenvia o 0x1C. Os botões vêm do **último** NPC da lista.
`0x9E` chama `onPlayerCloseChannel` de todos os NPCs à volta. O servidor **não** devolve ao jogador a fala
que ele mandou ao NPC (o cliente precisa escrevê-la sozinho) e aplica exaustão de UI (`isUIExhausted`).

## 3. Regras oficiais (notas de versão)

- **15.13 (Newhaven, 21/10/2025)**: nova janela de diálogo com sprite e nome do NPC, palavras-chave
  clicáveis e barra de rolagem com o histórico. Tamanho e posição configuráveis. Botões de atalho conforme o
  NPC (trade geral/equipamento, sail, banco); clicar escreve a palavra no chat, o sistema de palavras-chave
  não muda.
- **15.13.6a3f05 (28/10/2025)**: botões **Yes, No e Bye**. A aba "NPCs" do console **não abre mais sozinha
  nem pisca** com mensagem nova: vira só histórico. Ao sair do diálogo, **o modo de chat anterior é
  restaurado**.
- **04/11/2025**: atalhos de texto da action bar passam a funcionar no diálogo.
- **11/11/2025 (15.13.02dfc3)**: texto de hotkeys próprias aparece no diálogo; o atalho "Open NPC Channel"
  volta a funcionar.

Fontes: versão 15.13 (anterior à 15.40). Tratar como regra provável da 15.40; o QML é da 15.40 e confirma
o que é visual.

## 4. Como é o oficial (NpcDialog.qml)

**Moldura**: `TibiaDialog` com título em bandeira (`flagCaption`, `blue-golden-flag-banner`), título =
nomes de todos os NPCs da conversa (`talkPartnerNames`; se não houver nome, `Some NPC`; nomes demais são
cortados com `others`). Redimensionável, lembra posição e tamanho. Largura inicial 600, altura mínima 350,
largura mínima = margens + 7 botões de 35 px com espaço 5. Opacidade 0,90 quando nem o diálogo nem o
painel de troca têm foco. ESC não fecha (o comentário do QML diz que o ESC é consumido antes).

**Retrato**: pódio (`backdrop-npcdialog-podestal`, 65 × 67) sai para fora da moldura no canto superior
esquerdo (âncora de 33 px de altura); outfit 64 × 64 com margem direita 14 e inferior 15 dentro do pódio.
Com **mais de um NPC** a figura vira `icon-npcdialog-multiplenpcs` no lugar do outfit.

**Texto** (`ChatOutput`): moldura `TibiaFrame3Pixel` (borda 3), margem do texto 2, barra de rolagem sempre
visível, rolagem automática para o fim só se já estava no fim. Fonte Verdana 11 negrito. Linhas com recuo
pendurado (a 2ª linha em diante recua). Clique esquerdo numa palavra-chave manda a palavra; clique direito
abre o menu da linha; arrastar seleciona texto; duplo clique seleciona a palavra. O canal mostrado é o
mesmo modelo do canal NPCs (o histórico não se perde ao trocar de NPC).

**Marcação do texto do NPC** (conferida no `client.exe`, etapa 18): nas falas do NPC todo `{...}` vira link sem
sublinhado na cor `#20A0FF`; `}` seguido de espaços e `{` junta dois trechos; `<` e `>` são escapados.
`{#RRGGBB|texto}` só vale em outro tipo de mensagem e `{número|texto}` só nas mensagens de loot.

**Botões de palavra**: linha escondida se não há botão. Cada botão 35 × 35 (32 + 3), espaço 5, imagem
deslocada −1/−1, tooltip = a palavra; clique = `sendKeyword(palavra)`.

**Digitação** (`ChatInput`, `showSpeechVolumeButton: false`): sem botão de volume de fala; texto na cor
`#9F9FFE`; máximo 255 caracteres; placeholder `Type here to chat`; Shift+↑/↓ percorre o histórico do que
foi digitado (o mesmo histórico do chat principal, até 1000); botão de modo 64 × 16 com `Chat On` / `Chat On*` / `Chat Off` e tooltip `Enable/disable chat`.

**Título da conversa**: `Talking to %1` (T maiúsculo). Nome do NPC na fala: cabeçalho `%1:`
(`speech_npc_header`); a forma `%1 says:` é só a do balão no mapa.

**Botão de menu** (só com a troca aberta): `button-contextmenu-12x12-idle/pressed`, tooltip
`Click here to configure the NPC trade.`

**Troca (NpcTrade.qml)**, painel de 180 px à direita depois de um separador vertical, com moldura branca de
2 px quando tem foco:
- Topo: `Currency:` + nome da moeda; ícone da moeda 34 × 34 (pilha de 250, animado); botões `Buy` e `Sell`
  marcáveis, tooltips `Buy items from the NPC` / `You are currently buying items from the NPC` e
  `Sell items to the NPC` / `You are currently selling items to the NPC`.
- Lista: fundo `#404040`, linha de 35 px, selecionada `#585858`, slot do item + nome + `Price %1, %2 oz`;
  item que não pode ser trocado em cinza `#707070`. Clique esquerdo seleciona, direito abre menu.
- Busca (`Show search field` no menu), até 29 caracteres; trocar Buy/Sell limpa a busca e volta ao topo.
- Slider não linear (linear até 50; passos 5/10/25/100/1000 acima de 50/100/200/500/2000); mínimo 1,
  máximo = `maximumTradeAmount` do item.
- `Amount:` (campo à direita), `Price:`, `Gold:` (ou `Stock:` em moeda que não é ouro) com tooltip
  `Cash: %1 / Bank: %2` e ícone de moeda.
- Item escolhido: clique esquerdo = Look; direito = menu (Look/Inspect).
- Botão `Buy`/`Sell`: tooltip `Buy %1x %2 for %3 %4` (`gold` para ouro) ou, sem item,
  `Please select an item you want to buy/sell`; fica desativado 100 ms após o clique.
- Menu: `Sort by name`, `Sort by price`, `Sort by weight`, `Sort by amount`, `Ignore capacity`,
  `Buy in shopping bags`, `Sell equipped`, `Show search field`,
  `Do not show a warning when trading large amounts`.
- Aviso de quantidade grande: `You are about to %1 %2 items.\nDo you really want to proceed?`

## 5. Diferenças encontradas (nosso × oficial)

Gravidade: **A** = erro de funcionamento, **B** = texto/regra diferente, **C** = visual/medida.

| # | Grav. | Área | Hoje no nosso | Oficial | Arquivo |
|---|---|---|---|---|---|
| 1 | A (feito) | Fechar | O X e o ESC só destroem a janela; o servidor não sabe (NPC continua "falando" com o jogador) | Fechar encerra a conversa: `0x9E` e depois `0x7C`, sempre (conferido no `client.exe`, etapa 16) | `npc_dialog.lua`, `game_npctrader.lua` |
| 2 | A (feito) | Histórico | Cada 0x1C (outro NPC cumprimenta, botões mudam) chama `cloneConsoleMessages`, que apaga todo o texto | O texto é o do canal NPCs e continua | `npc_dialog.lua` (`initNpcWindow`) |
| 3 | A (feito) | Vários NPCs | Usa só o último id; se não achar a criatura, não abre; ícone de vários NPCs nunca aparece | Título com todos os nomes (`Some NPC`, `others`); com 2+ NPCs, `icon-npcdialog-multiplenpcs` | `npc_dialog.lua` (`onNpcChatWindow`) |
| 4 | A (feito) | Marcação | `{#RRGGBB|texto}` e `{n|texto}` viram palavra-chave clicável com o texto cru | Cor aplicada / marcador; só `{palavra}` é link | `getHighlightedText` (dialog e console) |
| 5 | A (feito) | Aba NPCs | Abre e ganha foco a cada fala de NPC (`addPrivateText`, `focus = true`) | Não abre nem pisca sozinha; é só histórico | `game_console/console.lua` |
| 6 | A (feito) | Modo de chat | A janela não mexe no modo; ao fechar nada é restaurado | Ao sair do diálogo, volta o modo de chat anterior | `npc_dialog.lua`, console |
| 7 | A (feito) | Atalhos de texto | Hotkey/action bar manda para a aba atual; não aparece no diálogo | Texto de hotkey e action bar vai ao NPC e aparece no diálogo | `ActionButtonLogic.lua:442`, `hotkeys_manager.lua:537`, console |
| 8 | B (feito) | Cabeçalho | `talking to Quentin` (minúsculo), hora só nessa linha | `Talking to %1`; hora segue a opção Show Timestamps em todas as linhas | `npc_dialog.lua` (`buildTalkingToEntry`) |
| 9 | B (feito) | Fala do NPC | `Quentin says: ...` | `Quentin: ...` (`%1:`); confirmar com print oficial | `npc_dialog.lua` (`onNpcTalk`) |
| 10 | B (feito) | Fala do jogador | Sem hora e sem nível | Hora (opção) e `[nível]` (opção Show Levels), igual ao console | `npc_dialog.lua` |
| 11 | B (feito) | Menu da troca | `Sort by Name/Price/Weight`, `Ignore Capacity`, `Buy with Backpack`, `Sell Equipped`; falta `Sort by amount`, `Show search field`, aviso de quantidade grande | Textos da seção 4 | `npc_options.lua` |
| 12 | B (feito) | Tooltips | Botões Buy/Sell, OK, Gold e botão de menu sem os tooltips oficiais; botão Chat sem `Enable/disable chat` | Seção 4 | `game_npctrader.html` |
| 13 | B (feito) | Chat On* | Só `Chat On`/`Chat Off` | Também `Chat On*` (modo temporário) | `npc_dialog.lua` (`updateChatButton`) |
| 14 | B (feito) | Quantidade | Máximo fixo 100 / 10000, slider linear | Máximo do item (`maximumTradeAmount`), slider não linear | `npc_trader.lua`, `trader_const.lua` |
| 15 | B | Exaustão | Botões e links podem ser clicados sem limite (servidor responde "You are exhausted") | Sem trava no QML; manter, mas não escrever no diálogo a fala que o servidor recusou `ASSUMED(15.40)` | `npc_dialog.lua` |
| 16 | C (feito) | Tamanho | Fixo 395 × 400 (600 com troca), não redimensiona, não lembra posição | 600 de largura, mín. 350 de altura, redimensionável, lembra posição e tamanho | html + controller |
| 17 | C (feito) | Opacidade | Sempre 100% | 90% sem foco | html/controller |
| 18 | C (feito) | Botões de palavra | `npc-button` 19 × 19 no CSS, espaço 2, linha sempre visível | 35 × 35, imagem 32 com −1/−1, espaço 5, linha some sem botões (hoje some, mas o lugar fica; ver seção 8) | html |
| 19 | C (feito) | Área de texto | Moldura própria, barra só quando precisa, sem recuo pendurado, sem menu de clique direito nem seleção | Seção 4 (ChatOutput) | html + `npc_dialog.lua` |
| 20 | C (feito) | Digitação | Cor padrão, sem limite, sem Shift+↑/↓, Chat On/Off com `cipsoftFont` | `#9F9FFE`, 255 caracteres, histórico, botão 64 × 16 | html |
| 21 | C (feito) | Troca | Linhas de 48 px, cores `#383838`/`#224466`, ícone de moeda sem animação (já animava; ver etapa 14), sem moldura branca de foco (feita na etapa 13), sem `Stock:` | Seção 4 (NpcTrade) | html |
| 22 | C (feito) | Pódio | Pódio dentro da janela, outfit com margem 10 | Pódio saindo da moldura no canto superior esquerdo; outfit 14/15 dentro do pódio | html |

## 6. Etapas de correção (ordem sugerida)

1. **Comportamento de sessão (itens 1, 2, 3, 6)** – controller.
   - Guardar a lista de NPCs do 0x1C; título com todos os nomes (`Some NPC`, `others`); ícone de vários NPCs.
   - Não apagar o texto a cada 0x1C; limpar só quando a janela abre do zero (decidir com o usuário se o
     histórico da aba NPCs deve aparecer ao reabrir).
   - X: mandar `g_game.closeNpcChannel()` (e `closeNpcTrade` se a troca estiver aberta) antes de fechar,
     com marcador `ASSUMED(15.40)`. Testar no Canary que o NPC encerra a conversa.
   - Guardar o modo de chat ao abrir e restaurar ao fechar.
2. **Texto do NPC (itens 4, 8, 9, 10)** – um único formatador para console e diálogo:
   `{palavra}`, `{#cor|texto}`, `{n|texto}`, junção `} {`; cabeçalho `Talking to %1`; `Nome:`; hora e nível
   pelas opções do console.
3. **Console e atalhos (itens 5, 7)** – aba NPCs sem foco automático e sem piscar; hotkeys e action bar
   com a janela aberta mandam para o NPC e aparecem no diálogo.
4. **Layout da janela (itens 13, 16 a 20, 22)** – refazer o html pelas medidas da seção 4, com
   `docs/praticas/design-visual.md` e as imagens do rcc (feita; ver "Etapa 4" abaixo).
5. **Troca (itens 11, 12, 14, 21)** – textos e opções do menu, tooltips, slider e máximo por item,
   `Stock:`, tooltip Cash/Bank, aviso de quantidade grande, Buy desativado 100 ms (feita; ver "Etapa 5").
6. **Documentar**: atualizar este guia, `docs/referencia/catalogo-modulos.md` e `docs/projeto/pendencias-1540.md` (feita; ver
   "Etapa 6" abaixo).

Cada etapa pode ser feita e testada sozinha; 1 e 2 corrigem o que o jogador sente primeiro.

### Etapa 1 – feita em 2026-12-06 (itens 1, 2, 3 e 6)

- `npc_dialog.lua`: `setTalkPartners` guarda os ids do 0x1C; título com os nomes em ordem do pacote, até
  2 nomes e depois `, others` (refeito na etapa 18: a primeira versão que cabe), `Some NPC` se nenhum nome é
  conhecido; `activeNpcName` (último id) é o NPC do `talking to`. Com 2+ NPCs, ou NPC fora da tela, o pódio
  mostra `icon-npcdialog-multiplenpcs` (`setCreature(nil)` antes, para não sobrar o outfit).
- `initNpcWindow(npcIds, buttons)`: só limpa o texto quando a janela abre; um 0x1C com a janela aberta troca
  título, figura e botões e mantém a conversa. Sem `npcIds` (troca aberta sem 0x1C) mantém os NPCs atuais.
- X da janela → `onCloseButtonClick`: manda `g_game.closeNpcChannel()` (0x9E; na etapa 16 veio também o 0x7C) e fecha. No
  Canary o 0x9E vira `onCloseChannel` → `onWalkAway`: o NPC se despede e manda o 0x1C de fechar.
- `bye` (botão ou link) não fecha mais a janela sozinho: espera o 0x1C do servidor.
- ESC não fecha a janela (o `onescape` saiu do html), como no QML oficial.
- `game_npctrader.lua`: `closeNpcDialog` (0x1C de fechar, fim de jogo, X) fecha tudo; `closeTradePanel`
  (0x7C do servidor) só esconde a troca e volta a largura; `onCloseNpcTrade` ficou como apelido para o vBot.
  O pedido de duração de imbuements (`stopEquippedImbuementsTracking`) só sai se a troca estava aberta.
- Modo de chat: guardado ao abrir a janela (`previousChatEnabled`) e restaurado ao fechar
  (`restoreChatMode`). A janela não liga o chat sozinha (não confirmado no oficial).
- Teste offline: `tools\run_lua_tests.ps1 -Suite npcdialog` (`tests/lua/npcdialog`), 13 verificações com o
  0x1C e o 0x7C passando pelo leitor C++ (`parseTestBuffer`) e NPCs falsos: abrir, manter histórico, títulos
  com 1/2/3 NPCs e `Some NPC`, ícone de vários NPCs, 0x7C, modo de chat, X mandando 0x9E (clique conferido
  com `recursiveGetChildByPos`), `bye` sem fechar local. **Não testado em jogo.**
- Achado para a etapa 4: no oficial o outfit (64 × 64) e o ícone de vários NPCs (57 × 58) saem do pódio para
  cima e para a esquerda (âncora direita 14 e inferior 15 dentro do pódio de 65 × 67); o nosso está deslocado
  +10/+10 e estica o ícone para 64 × 64.
- Achado do teste: os botões (`*for`) e as capturas só mostram a mudança no quadro seguinte; o título é
  trocado na hora por `setText`.

### Etapa 2 – feita em 2026-12-06 (itens 4, 8, 9 e 10)

- `game_console/console.lua`: `parseNpcMarkup` lê a marcação como o `client.exe`: `{palavra}` = link sem
  sublinhado; `{#RRGGBB|texto}` = texto na cor dada, sem link; `{número|texto}` = só o texto (o papel do número
  é `ASSUMED(15.40)`). `getHighlightedText` (console e diálogo) e `stripNpcMarkup` (fala no mapa) usam essa
  leitura; a cópia própria que o `npc_dialog.lua` tinha saiu. A junção `} {` do exe não foi feita (efeito
  desconhecido). Cor do link continua `#1f9ffe`, `ASSUMED(15.40)` (o compendium oficial só diz "light blue").
  (Refeito na etapa 18: junção `} {`, todo `{...}` é link, cor `#20A0FF`.)
- `npc_dialog.lua`: linhas no mesmo formato do console (`applyMessagePrefixies`): hora só com a opção Show
  Timestamps, `Nome: texto` para o NPC (cabeçalho oficial `%1:`; o `%1 says:` é só do balão no mapa) e
  `Nome [nível]: texto` para o jogador com Show Levels. A fala do jogador fica sem marcação.
- `Talking to %s` (T maiúsculo, `npc_dialog_talking_to`) sai antes da primeira resposta de cada NPC, não
  mais ao abrir a janela; trocar de NPC na mesma janela escreve outro cabeçalho.
- Teste offline: `-Suite npcdialog` com 16 verificações (as 13 da etapa 1 ajustadas e mais formato das
  linhas, cor e número na marcação, fala do jogador, texto do mapa). **Não testado em jogo.** Falta confirmar
  com print oficial se o `Talking to` leva hora e se a linha do NPC é mesmo `Nome:`.

### Etapa 3 – feita em 2026-12-06 (itens 5 e 7)

- `game_console/console.lua`: fala de NPC não abre, não seleciona e não faz piscar a aba NPCs. Tudo vai para
  `npcHistory` (até 1000 linhas desde a etapa 18, `CHAT/maxChatBacklogLength`) com a hora já gravada; `Talking to %s` também.
  Se a aba estiver aberta, a linha entra nela em modo `quiet`. `openNpcTab()` (lista de canais) abre a aba já
  com o histórico. O histórico é limpo no fim do jogo.
- `sendNpcMessage(texto)`: único caminho do que o jogador diz ao NPC (aba NPCs, janela, atalhos):
  `talkPrivate(NpcTo)`, linha no histórico e, como o servidor não devolve a fala, `onNpcTalk` da janela.
  A janela não depende mais da aba NPCs existir (antes, sem a aba, o clique não mandava nada).
- Atalhos de texto com a janela aberta: `sendHotkeyText` (envio automático) manda ao NPC;
  `setHotkeyText` (sem envio automático) põe o texto na linha de digitação da janela. Ligados em
  `game_actionbar/logics/ActionButtonLogic.lua`, `game_hotkeys/hotkeys_manager.lua` e
  `corelib/keybind.lua` (TEXT e TEXT_AUTO). Magias seguem o caminho delas (`castSpell`/SPELL); o Canary
  testa magia antes do tipo de fala (`playerSaySpell`), então magia escrita para o NPC também sai.
- O Enter do console passa a aba atual de forma explícita (`sendMessage(msg, getCurrentTab())`): só os
  atalhos chamam `sendMessage` sem aba.
- `game_npctrade`: `isNpcDialogOpen()` e `setNpcDialogInputText(texto)` (globais do módulo).
- Não feito aqui: o atalho oficial "Open NPC Channel" (`label_gameactionidentifier_OpenNPCChannel`); feito na
  etapa 19.
- Teste offline: `-Suite npcdialog` com 22 verificações (mais 6 desta etapa: aba não abre sozinha, histórico
  ao abrir, sem piscar, envio sem a aba, atalho com e sem envio automático, atalho com a janela fechada).
  **Não testado em jogo.**

### Etapa 4 – feita em 2026-12-06 (itens 13, 16 a 20 e 22)

Medidas tiradas do `NpcDialog.qml`, do `TibiaDialog.qml` e do `TibiaStyle.qml` (coordenadas da moldura):

| Parte | Posição e tamanho |
|---|---|
| Moldura | 398 × 395 sem troca, 600 × 395 com troca (`rightPadding` 202 = separador 2 + 10 + troca 180 + 10) |
| Janela inteira | 17 px mais alta que a moldura: o outfit sai por cima (`topPadding` do diálogo) |
| Outfit | (1, −17), 64 × 64 (no pódio com margens 14 à direita e 15 embaixo) |
| Pódio | (12, −5), 65 × 67 |
| Bandeira | (0, −7), largura `87 + max(70, texto) + 12`; texto em (87, 8) |
| Área de conversa | (16, 29), largura − 32, altura 289 (barra vertical sempre visível) |
| Botões de palavra | (16, 323), 35 × 35, espaço 5; sem botões a linha fica com altura 0 e a conversa cresce 35 (etapa 17) |
| Linha de digitação | (16, 363), altura 16, largura da área − 66; cor `#9F9FFE`, 255 caracteres |
| Botão Chat | 64 × 16 à direita da linha; dica `Enable/disable chat` |
| Botão X | `exit-button-small-up/down`, canto superior direito a 3 px; à esquerda, só com a troca, `button-contextmenu-12x12-*` com a dica `Click here to configure the NPC trade.` |
| Redimensionar | `windowresizer.png` no canto inferior direito a 3 px; mínimo 307 de largura (sem troca) e 350 de altura (janela inteira) |
| Troca | separador em (392, 29), painel em (404, 29), 180 × 350 |

- `templates/game_npctrader.html`: a janela de fora é transparente; a moldura (`#dialogFrame`) fica 17 px
  abaixo, e bandeira, pódio e outfit vêm depois dela para ficarem por cima. As medidas saem de
  `controllerNpcTrader:updateDialogGeometry()` (`npc_dialog.lua`), ligadas por `*width`, `*height`,
  `*margin-left` e `*margin-top`.
- Armadilhas do motor HTML encontradas: `margin-top` ligado só funciona em `div` (em `scrollablepanel`,
  `input`, `button` e `label` é ignorado), por isso cada controle fica dentro de um `div` "slot"; o padding
  soma na largura e na altura (a área de conversa recebe largura − 16 e altura − 8); `button` ignora
  `height` do CSS e precisa de `*width`/`*height`; o motor não espelha imagem, então o `windowresizer`
  (espelhado no oficial) é girado 270°, que dá o mesmo desenho por ser um triângulo simétrico.
- Tamanho e posição ficam em `g_settings` (`npcDialog`: `width` sem a troca, `height` da área de conteúdo,
  `x`, `y`), gravados ao mover, ao terminar de redimensionar e ao fechar. Ao abrir, a posição é aplicada
  um quadro depois (o `placement="center"` do HTML centraliza ao carregar); se não couber na tela, fica no
  centro.
- Opacidade 0,9 quando a janela perde o foco e 1,0 com foco (`onFocusChange`). Ao abrir, o foco vai para a
  linha de digitação (`initialFocusItem: chatInput`).
- Botão Chat com o mesmo texto do botão do console (`Chat On`, `Chat On*`, `Chat Off`).
  `game_console.switchChat` avisa a janela (`onChatModeChanged`): a linha liga e desliga junto e, com o
  chat ligado, o foco fica na janela, não no console.
- Shift+↑ / Shift+↓: histórico da linha de digitação (desde a etapa 18, o mesmo do console, 1000 entradas); descer além
  da mais nova guarda o que estava escrito, como `getNewerChatInputHistoryEntry` do oficial.
- Clique direito numa linha abre o mesmo menu do console para NPC (Copy, Select all, Copy Message,
  Copy Name) e o arraste seleciona texto; Ctrl+C copia. O código das linhas do console virou
  `bindMessageLabel(label, buffer, aba, nome, texto)` em `game_console/console.lua`, usado pelos dois.
- Não feito: recuo pendurado das linhas longas (`text-indent` negativo; o `UILabel` não tem) e a moldura
  branca de foco da troca (fica na etapa 5). O painel da troca só foi encaixado na altura nova (lista
  211 px); o resto dele é a etapa 5.
- Teste offline: `-Suite npcdialog` com 39 verificações (17 desta etapa: medidas da moldura, pódio,
  outfit, bandeira, área de conversa, botões 35 × 35, X e redimensionar, cor e limite da digitação, texto e
  dica do botão Chat, foco ao ligar o chat, histórico, opacidade, largura com a troca, tamanho mínimo,
  tamanho e posição lembrados, menu do clique direito, selecionar tudo). Capturas `wtest_npc3.png` (sem
  troca), `wtest_npc4.png` (com troca) e `wtest_npc5.png` (redimensionada e movida).
  **Não testado em jogo.**

### Etapa 5 – feita em 2026-12-06 (itens 11, 12, 14 e 21)

Fontes: `NpcTrade.qml`, `TibiaStyle.qml` e os textos de `client.en.qm` (`npc_trade_*`,
`gold_balance_tooltip`, `gold_coin_short`); regra do máximo nas notas do Summer Update 2022 (tibia.com e
TibiaWiki/Fandom): até 10.000 itens empilháveis por troca, os outros continuam em 100, e acima de 100 o
cliente pede confirmação (pode ser desligado).

| Parte (painel de 180) | Posição e tamanho |
|---|---|
| Topo | (2, 0), 176 × 34: `Currency:` em cima e o nome da moeda embaixo; moeda 34 × 34 em (102, 0) com pilha de 250 sem número; `Buy` e `Sell` 40 × 16 em (138, 0) e (138, 18) |
| Lista | (0, 39), 180 de largura, altura = conteúdo − 105 (245 no tamanho padrão; 227 com a busca), fundo `#404040`, linhas de 35, item 34 × 34, texto de 113, selecionada `#585858` |
| Busca | só com `Show search field`, (2, lista + 44), 176 × 16, até 29 caracteres |
| Rodapé | 61 de altura no fim: slider, `Amount:` (campo à direita), `Price:`, `Gold:`/`Stock:`; à direita o item escolhido 34 × 34 e o botão `Buy`/`Sell` |

- `templates/game_npctrader.html`: painel refeito com "slots" posicionados (mesma técnica da etapa 4); as
  alturas vêm de `updateDialogGeometry` (`tradeListHeight`, `tradeBottomTop`, `tradeAmountTop`) e
  acompanham o redimensionamento da janela.
- `Buy`/`Sell` são botões marcáveis (`setOn`), com as dicas `Buy items from the NPC` / `You are currently
  buying items from the NPC` e `Sell items to the NPC` / `You are currently selling items to the NPC`.
  Trocar de modo limpa a busca e volta ao topo da lista.
- Linha da lista: `Price %1, %2 oz` (peso com 2 casas); nome e preço em `#F4F4F4`, ou `#707070` quando o
  item não pode ser trocado (máximo 0).
- Máximo por item (`getMaxTradeAmount`): 10.000 se empilhável, senão 100; na compra também o dinheiro e,
  sem `Ignore capacity`, a capacidade livre; na venda, o que o jogador carrega (`Sell equipped` conta o que
  está equipado). Espaço nas mochilas não entra (o servidor confere).
- Slider não linear (`sliderValueAt` / `sliderPositionOf`): linear até 50 na primeira metade; na segunda,
  curva exponencial com 10% do resto no meio, arredondada aos passos 5/10/25/100/1000 acima de
  50/100/200/500/2000. Com máximo até 50 o slider é linear de 1 em 1. Refeito na etapa 18 com a fórmula do
  `TibiaSliderNonLinear` oficial. O valor digitado em `Amount:` não é arredondado pelo slider.
- `Gold:` com a dica `Cash: %1` / `Bank: %2` (equipado e banco); outra moeda mostra `Stock:` sem dica.
- Botão `Buy`/`Sell`: dica `Buy %1x %2 for %3 %4` / `Sell ...` (`gold` para ouro, senão o nome da
  moeda) ou `Please select an item you want to buy/sell`; fica desativado 100 ms depois do clique. Acima de
  100 itens abre `You are about to %1 %2 items.
Do you really want to proceed?` (título `NPC Trade`;
  na etapa 17 virou o aviso oficial `Warning` com a caixa `Do not show this dialog again!`), a menos que `Do not show a warning when trading large amounts` esteja marcado.
- Item escolhido: clique esquerdo = Look; direito = menu. Clique direito numa linha: `Look`, `Inspect` (só item
  com a flag `take`, etapa 20) e as opções da troca.
- Menu (`npc_options.lua`): `Sort by name`, `Sort by price`, `Sort by weight`, `Sort by amount` (marcado o
  atual), `Ignore capacity` e `Buy in shopping bags` (só ouro) na compra ou `Sell equipped` na venda,
  `Show search field`, `Do not show a warning when trading large amounts`. Quais entradas aparecem em cada
  modo foi conferido no `client.exe` na etapa 17 (ordenação por modo, sacolas antes da capacidade). As opções ficam em `g_settings` (`npcTrade`).
- A lista segue só a ordenação escolhida (antes a venda punha sempre o que o jogador tem em cima). Depois de
  vender tudo de um item, a seleção passa ao primeiro item que ainda pode ser vendido.
- Não feito: moldura branca de 2 px quando a troca tem o foco (feita na etapa 13); animação da moeda (já existia, etapa 14);
  marcador de tutorial do botão (feito na etapa 15); tradução para português dos textos novos (feita na etapa 11).
- Teste offline: `-Suite npcdialog` com 57 verificações (18 desta etapa: largura e botão marcado, posições
  do painel, linhas de 35 com preço e peso, moeda e dica Cash/Bank, textos do menu nos dois modos, menu do
  item, máximo por item, slider, valor digitado e dica do botão, trava de 100 ms, aviso acima de 100,
  venda, busca, linha destacada, `Stock:`). Captura `wtest_npc6.png`. **Não testado em jogo.**

### Etapa 6 – feita em 2026-12-06 (documentação)

- `docs/referencia/catalogo-modulos.md`: parágrafo da janela de NPC (arquivos, funções, globais usadas por outros módulos e
  pelo vBot, chaves `npcDialog` e `npcTrade` do `g_settings`, suíte de teste).
- `docs/projeto/pendencias-1540.md`: entrada em "Feito" (offline) e lista do que falta em "Falta no cliente".
- `docs/skills/otclient-otui-html-limitacoes.md` (e a cópia em `.claude/skills/`): armadilhas de posicionamento
  do motor HTML achadas na etapa 4.
- Este guia: situação no topo, roteiro em jogo com a troca e pontos em aberto revistos.

### Etapa 7 – feita em 2026-12-06 (conferência com prints do cliente oficial)

O usuário mandou prints da janela oficial (Benjamin; Benjamin e Desmond Cheers; troca com label, letter e
parcel, 195,256 de gold). Conferência por blocos, com o que mudou:

| Bloco | Oficial (print / QML) | Antes | Agora |
|---|---|---|---|
| Título | `Benjamin and Desmond Cheers` | `A, B` | `A and B`; 3+: a primeira versão que cabe (`A, B and C`, `A and others`, `A...`; etapa 18) |
| Título longo | uma linha na bandeira | a label media o texto já quebrado e a bandeira não crescia | largura medida numa label oculta (`measureTextWidth`) |
| Ícone de vários NPCs | 57 × 58, ancorado embaixo à direita como o outfit | esticado a 64 × 64, saía por cima | `image-rect` 7,6 57 × 58 |
| `Talking to` | `Talking to %1` com todos os interlocutores | uma linha por NPC que falava | uma linha com todos os nomes (a versão inteira), escrita quando chega uma lista de ids diferente (etapa 20) |
| Botões Buy/Sell do topo | 43 × 16, fonte pequena (`smallFont` 8 px negrito), sem aspecto de apertado | 40 × 16, Verdana 11, o do modo atual apertado | 43 × 16, `cipsoftFont`, sem `setOn` |
| Moeda e item escolhido | `ContainerSlot` (imagem `containerslot`) 34 × 34 | moldura de 1 px | `/images/inventory/containerslot` (a mesma do rcc), item 32 × 32 nítido dentro |
| Moeda: posição | à esquerda dos botões | x 100 | x 97 (176 − 43 − 2 − 34) |
| Linhas da lista | slot escuro; texto ~7 px depois do slot; corte com `...` em 113 px | sem slot; texto 4 px; corte por 18 letras | slot `containerslot`; texto a 5 px; corte por largura (`elideText`) |
| Seleção | nada selecionado ao abrir (prévia vazia, Amount vazio, Price 0) | primeiro item selecionado; a última linha ficava cinza pelo foco | sem seleção ao abrir e ao trocar de modo (conferido no exe, etapa 18); destaque só no item escolhido (`refreshRowHighlight`) |
| Números | `195,256` | `195256` | `comma_value` no saldo, preço, peso, tooltip do OK e Cash/Bank |
| Campo de busca | visível numa troca nova | escondido | ligado por padrão (conferido no `client.exe` na etapa 17: `showNameFilter` padrão `true`) |
| Botão OK | 43 × 20 | 44 × 20 | 43 × 20 |
| Tooltip após `bye` | some | ficava na tela: a janela é descarregada sem o evento de saída do mouse | `closeNpcDialog` chama `g_tooltip.hide()` se o mouse está sobre a janela |

Diferenças que ficaram: a fonte Qt é mais larga, então `Price 10, 18.00 oz` cabe inteiro em 113 px no nosso
cliente (no oficial vira `18.00 ...`); o campo de busca e o recuo das linhas longas foram acertados na etapa 8.

Teste offline: `-Suite npcdialog` com 60 verificações. Novas: título com `and`, `Talking to` com os dois
nomes, ícone 57 × 58, bandeira em uma linha, troca sem seleção e sem botão apertado, posições 43 px, imagem
do slot, separador de milhar, corte por largura, busca ligada por padrão e a cena do print (`wtest_npc7.png`).
O tooltip após `bye` não tem teste automático (depende do mouse): conferir em jogo.

### Etapa 8 – feita em 2026-12-06 (ajustes finos pelos prints oficiais)

| Bloco | Oficial (print) | Antes | Agora |
|---|---|---|---|
| Linhas longas da conversa | continuam 8 px à direita (`Tenebroso? Ask me...`) | começavam na margem | `NpcDialogLabel` com `text-wrap-indent: 8` (recurso novo do motor, **exige o `otclient.exe` novo**) |
| Campo de busca | um campo afundado 176 × 20, fundo `#363636`, texto de exemplo `#707070` a 6 px | entrada de 16 px e X da Cyclopedia fora do campo | campo 176 × 20 com moldura, entrada dentro, X 18 × 18 com a imagem oficial `button-clear-20x20` dentro da borda direita |
| Espaço da busca | 5 px abaixo da lista, 20 de campo, 2 até o slider | 16 + 2 | 20 + 2 (a lista perde 22 px quando a busca aparece) |

Mudança no C++ (`bitmapfontwrapoptions.h`, `bitmapfont.cpp`, `uiwidgettext.cpp`, `uitextedit.cpp`): opção
`hangingIndent` na quebra de linha, com padrão 0 (as outras telas ficam iguais). Compilado com
`tools\build_local.cmd` e instalado; o executável anterior está em `backup-exe\2026-12-06-antes-recuo-npc\`.

Teste offline: `-Suite npcdialog` com 61 verificações (nova: a fala longa do print quebra com o recuo, o texto
original fica sem quebra e `mail`, depois da quebra, continua link). A captura `wtest_npc7.png` quebra a fala nos
mesmos pontos do print oficial. As suítes `bugreport`, `charactertradewindow`, `cyclopedia` e `taskboard`
continuam passando com o executável novo. Falta em jogo: clicar numa palavra azul depois da quebra e
selecionar ou copiar uma fala longa.

### Etapa 9 – feita em 2026-12-06 (título da bandeira)

| Bloco | Oficial (print) | Antes | Agora |
|---|---|---|---|
| Fonte do título | `TibiaText` com `defaultTextFont` (Verdana 11 px negrito, sem contorno): `Benjamin and Desmond Cheers` mede 200 px | `verdana-11px-rounded` (padrão da label, com contorno escuro, mais grossa) | `Verdana Bold-11px`, a mesma das falas; mede os mesmos 200 px; altura 15 (a da fonte) |
| Largura da bandeira com um nome curto | `Quentin`: a bandeira inteira, 186 px (largura da imagem) | 87 + 70 + 12 = 169 | nunca menos que 186 (`FLAG_MIN_WIDTH`, `ASSUMED(15.40)`: medido no print; o `TibiaDialog.qml` do exe só diz 70 de texto, sem mínimo) |
| Falas da conversa | Verdana 11 px negrito; cores `Talking to` `#FFFFFF`, NPC `#5FF7F7`, palavra-chave `#1F9FFE` | iguais | sem mudança (conferido pixel a pixel no print com dois NPCs) |

Cor do título: revista na etapa 10 (`#C0C0C0`). O print com `Wayland Smythers and Quentin` mostra as letras do título
encavaladas (180 px para um texto de 200); parece defeito de desenho do cliente oficial e não foi imitado.

Teste offline: `-Suite npcdialog` com 62 verificações (nova: fonte do título e largura de 200 px do texto do print).

### Etapa 10 – feita em 2026-12-06 (textos e medidas da troca, print 3)

| Bloco | Oficial (print) | Antes | Agora |
|---|---|---|---|
| Textos da troca (Currency, Gold Coin, nomes, preços, Amount, Price, Gold, busca, quantidade) | `TibiaText`: Verdana 11 px negrito em `textColors["Dialog"]` `#C0C0C0`, sem antialias | `verdana-11px-antialised` `#F4F4F4` | `Verdana Bold-11px` `#C0C0C0` (itens sem condição de troca continuam `#707070`) |
| Cor do título | `#C0C0C0` nos prints 2, 3 e 4 (sessão atual); `#FFFFFF` nos prints 1 e 5 | `#FFFFFF` | `#C0C0C0`, a cor padrão do `TibiaText` (conferida no `TibiaText.qml` do exe, etapa 18) |
| Corte dos textos das linhas | `Price 10, 18.00 ...` (o Qt mantém o espaço antes do `...`) | não cortava | corta em 110 px: a fonte bitmap fica 2 a 3 px mais estreita que a do Qt (`Price 1, 0.10 oz`: 98 no print, 96 aqui), então 110 corta os mesmos textos do print (`ASSUMED(15.40)`) |
| Área de baixo | 59 px (miniatura 34 + 5 + botão 20); o botão termina na mesma linha do campo de chat | 61: lista 2 px mais curta, busca, slider e Amount 2 px acima | 59; Price e Gold a 30 e 45 px do slider; tudo na altura do print |
| Moldura da lista | 180 px de largura na altura toda, 1 px de fundo entre a borda e a primeira linha | 178 × (altura − 2), linhas encostadas na borda | 180 × altura, `padding: 2 1 1 1` (a borda fica dentro do padding) |
| Campo de quantidade | começa 56 px dentro (`Amount:` + 2) e tem 71 px | 77 px (o padding somava): cobria o `:` | 67 + 4 de padding = 71 px |
| `Currency:` | 1 px acima da moldura da moeda | alinhado com a moldura | margem −1 |

Comparação lado a lado com o print 3: busca, slider, Amount, Price, Gold, botão, lista e textos das linhas na
mesma posição, pixel a pixel. Diferenças que ficam: a nossa letra começa 1 px à direita em alguns textos (desenho
da fonte bitmap); os itens aparecem cinza offline porque o jogador simulado não tem capacidade; os botões
mostram `Comprar`/`Vender` porque o cliente está em português (`tr`), e o oficial só tem inglês.

Teste offline: `-Suite npcdialog` com 62 verificações (novas: moldura da lista 180 × altura, primeira linha 1 px
abaixo da borda, campo de quantidade a 56 px e com 71 de largura, fonte e cor dos textos, corte do print).

### Etapa 11 – feita em 2026-12-06 (tradução da troca e da conversa para português)

O cliente oficial só tem inglês; a tradução segue os termos que o `data/locales/pt.lua` já usava
(`Quantidade:`, `Preço:`, `Ordenar por nome`, `Ignorar capacidade`, `Olhar`, `Troca com NPC`).

- `data/locales/pt.lua` (gravado em **cp1252**, como o resto do arquivo): 24 textos novos no bloco
  `-- NPC trade (game_npctrade)` (moeda, estoque, preço e peso das linhas, tooltips das abas, do OK e do Gold,
  menu da troca, `Inspecionar`, aviso de compra grande com `comprar`/`vender`).
- HTML: `Currency:`, `Amount:` e `Price:` passaram a usar `tr()`; o texto de exemplo da busca é trocado pelo
  Lua (`mergeStyle({ placeholder = tr('Type to search') })`), porque o `--placeholder` do CSS é fixo.
- Campo de quantidade: começa depois do texto, como o `RowLayout` oficial (`getAmountFieldWidth`). Em inglês
  continua a 56 px e com 71 de largura (print oficial); `Quantidade:` empurra o campo para 80 px (43 de largura,
  cabem 5 algarismos).
- Conversa (mesmo dia): `Falando com %s`, título `A e B` / `A, B e outros`, `Algum NPC`, dica `Ligar/desligar
  o chat` e o texto de exemplo `Digite aqui para conversar` (trocado pelo Lua em `setupChatInput`).
- Ficou em inglês de propósito: `Gold:` e `gold` (nome da moeda, como a comunidade usa; o nome do item vem do
  servidor, `Gold Coin`); `Chat On`/`Chat Off` (nome do modo de chat, o mesmo texto do console principal e das
  teclas de atalho, que o mostram sem tradução); as dicas dos botões de palavra-chave (`yes`, `bye`, `trade`...),
  porque são a palavra dita ao NPC, que só entende inglês; e as falas, que vêm do servidor.

Teste offline: `-Suite npcdialog` com 64 verificações, agora no idioma do cliente (português). Novo: todos os
textos da troca existem no `pt.lua` com os mesmos `%s`/`%d`. As medidas do print oficial são conferidas em
inglês (`inEnglish` no teste troca o idioma e volta).

### Etapa 12 – feita em 2026-12-06 (posição da janela e atraso da fala, relatados em jogo)

**Posição não era lembrada.** Ao abrir, o motor HTML aplica `placement="center"` numa fila de tarefas; o
`applySavedPosition` movia a janela no quadro seguinte. Offline a fila é curta e a ordem dava certo; em jogo a
centralização rodava depois, a janela voltava ao centro e, ao fechar, o centro era gravado por cima do lugar
escolhido (a config do usuário tinha `x: 761, y: 299`, o centro exato de 1920 × 1009). Correção em
`npc_dialog.lua`:

- `lockedPosition`: o lugar escolhido (arrastado ou restaurado). `watchLockedPosition` (`onGeometryChange`) põe
  a janela de volta sempre que ela sai desse lugar sem arraste; `moveToLockedPosition` faz o movimento.
- `saveDialogSettings` grava só `lockedPosition` (ou o que já estava salvo), nunca a posição que o layout deu.
- `onDialogDropped`: o fim de um arraste (pela faixa do cabeçalho ou pela janela) fixa e grava o lugar.
- Tela menor que o lugar salvo: abre centralizada e o lugar salvo fica guardado para uma tela maior.

Teste offline: 3 verificações novas reproduzem a recentralização tardia (`setPlacement('center')` depois de
abrir) e o arraste pela faixa do cabeçalho; antes da correção a janela ia para o centro (735,274).

**Atraso da fala do NPC.** O cliente mostra a fala assim que o pacote chega (nenhum atraso no módulo). Quem
segura é o Canary: `data/npclib/npc_system/npc_handler.lua` manda toda fala com
`talkDelayTimeForOutgoingMessages = 1` (1 segundo) e, entre mensagens de uma lista, `talkDelay = 300` ms. A
janela abre antes porque o 0x1C sai na hora. Não mexido (servidor é só leitura neste trabalho).

**A bandeira também arrasta.** A bandeira e o título ficavam por cima da faixa de arraste e não moviam a janela
(o motor só começa um arraste no widget mais fundo sob o mouse). Agora `setupWindowDragBehavior` liga o mesmo
arraste em `#dragHandle` e `#captionFlag`, e `#titleSlot`/`#talkPartnerNames` ficam *phantom*: o clique no texto
cai na bandeira. A ponta esquerda da bandeira fica sob o retrato do NPC, que não arrasta (no `NpcDialog.qml` o
retrato é conteúdo, fora da `mouseAreaDrag` do `TibiaDialog.qml`). Teste offline: o widget sob o título e sob a
ponta direita da bandeira é `captionFlag`, arrastável; um arraste por ela move e grava a posição (68 verificações na época).

### Etapa 13 – feita em 2026-12-06 (moldura branca de foco da troca)

Oficial (`NpcDialog.qml`, `highlightFrame`): `Rectangle` transparente com borda branca de 2 px, `anchors.margins:
-marginRelated` (5 px para fora do painel da troca), visível com `controller.tradeHasFocus`. O `NpcTrade.qml` pede
o foco (`requestTakeFocus`) quando a busca ou o campo de quantidade ganha o foco ativo e o devolve
(`requestReleaseFocus`) com ESC nesses campos. Sem imagem: é só borda.

Nosso:

- `#tradeFocusFrame` no html: `tradeLeft - 5`, topo 24, 190 × (altura do conteúdo + 10), borda branca de 2 px,
  *phantom* (cliques passam para a lista, botões e campos).
- `npc_trader.lua`: `setupTradeFocusFrame` liga `onFocusChange` da busca, da quantidade e do painel;
  `updateTradeFocus` (no quadro seguinte) mostra a moldura se um dos dois campos está ativo (`isActive`: o campo
  e todos os pais com o foco). ESC num deles (`releaseTradeFocus`) devolve o foco à linha de digitação ou, com o
  chat desligado, tira o foco do painel.
- A moldura some quando a janela inteira perde o foco: `ASSUMED(15.40)` (o `tradeHasFocus` é mantido no C++
  oficial). Refeito na etapa 18: some com ESC ou um clique fora do painel da troca.

Teste offline: 5 verificações novas (escondida sem foco; com foco na busca: posição −5,−5 190 × altura + 10,
*phantom*, borda `#ffffff` 2 px, clique na linha chega na linha; ESC esconde e devolve o foco à linha de
digitação; foco na quantidade mostra; foco na linha de digitação esconde), 73 no total. Captura
`wtest_npc_focus.png`. Achado: `widget:focus()` só foca o widget dentro do pai; um clique foca a cadeia toda
(`recursiveFocus`, sem binding no Lua), então o teste e o ESC focam cada pai.

### Etapa 14 – feita em 2026-12-06 (animação da moeda: conferida, já existia)

Oficial (`NpcTrade.qml`): o ícone da moeda é um `SingleObjectAppearanceInstanceRenderer` com `animated: true` e
`cumulativeCount: 250`; é o único `animated` dos QML extraídos (linhas e prévia usam `ContainerSlot`).

Nosso: nada a mudar. O `UIItem` desenha as fases do item (`Item::calculateAnimationPhase`, com as durações da
aparência), e o ícone já anima. Nos dados 15.40, a moeda de ouro (3031), a de platina (3035) e a de cristal
(3043) têm **uma fase só**, logo ficam paradas também no oficial; a Tibia Coin (22118) tem 12 fases e
brilha (4 capturas seguidas deram 4 quadros diferentes). A nota anterior ("ícone de moeda sem animação") vinha da
moeda de ouro parada e estava errada.

Teste offline: 1 verificação nova (com Tibia Coin: `canAnimate`, 12 fases; moeda de ouro com 1 fase), 74 no
total.

### Etapa 15 – feita em 2026-12-06 (marcador de tutorial do botão Buy/Sell)

Oficial: no `NpcTrade.qml` o botão tem um `Loader` com `TibiaTutorialMarker` enquanto
`tradeController.okButtonTutorialMarker` não é 0 (`TibiaStyle.noTutorialMarker`). O `TibiaTutorialMarker` é C++
(`TTutorialMarkerQuickItem`); o desenho vem do modelo do overlay de tutorial, extraído do `client.exe` (recurso
zlib em `0x1656905`): `Rectangle` transparente, `anchors.margins: -10` (`tutorialMarkerBorderMargins`), borda 2 px
`#FF00FF00`, raio 5 (`marginRelated`), piscando sem parar (opacidade até 0 em 500 ms e de volta a 1 em 500 ms).
**Quem liga**: só o tutorial embutido no cliente oficial, que reproduz uma gravação de sessão
(`TTutorialSessiondumpGameActionHandler`, `TGameActionAddGUITutorialMarker`, `handleRemoveAllTutorialMarkersGameAction`).
O pacote `0xDC` (`GameserverMessageTutorialHint`) só traz um `u8` e abre o diálogo de dica; nenhum pacote do
servidor marca o botão. O Canary manda `0xDC` em Dawnport e no Carlos, mas isso não acende este marcador.

Nosso (`npc_trader.lua`):

- `setOkButtonTutorialMarker(id)`: com `id ≠ 0` e a troca aberta, cria `okButtonTutorialMarker` (desde 2026-12-11 o
  componente `TibiaTutorialMarker`, filho da janela) em volta do botão; ele segue o botão e pisca sozinho (opacidade
  1 → 0 → 1 em 1 s, ver `docs/referencia/design-system.md`). `0` apaga. Fechar a
  troca remove o marcador; reabrir com o id ainda ligado mostra de novo.
- Nada chama a função ainda: fica pronta para um tutorial nosso.
- Cantos retos: o motor não tem `border-radius` (oficial: raio 5).

Achado no caminho: o rótulo `Gold:` ficava com a largura do primeiro texto (33 px); com outra moeda o texto
`Stock:`/`Estoque:` quebrava em duas linhas e aparecia cortado. Agora a largura segue o texto
(`measureTextWidth`).

Teste offline: 3 verificações novas (sem marcador por padrão; com id 1: retângulo −10,−10 e +20, borda `#00ff00`
2 px, *phantom*, o clique no botão chega no botão; pisca e some com 0) e a largura do rótulo `Estoque:` na
verificação de outra moeda, 77 no total. Captura `wtest_npc_tutorial.png`.

### Etapa 16 – feita em 2026-12-06 (pacote exato do X e do ESC, conferido no `client.exe`)

Caminho no `client.exe` 15.40 (Ghidra, `PARSE-CLIENT\projeto-ghidra`; script novo
`ghidra-scripts\ChamadoresVtable.java`, que descompila quem usa a vtable de uma classe e os chamadores; saída em
`dados-protocolo\decompilado\vt_GameclientMessageCloseNPCChannel.c` e `vt_GameclientMessageCloseNPCTrade.c`):

| Função | O que é | O que faz |
|---|---|---|
| `FUN_14044db40` | `TNpcDialogController`, método virtual 13 (na base `TDialogControllerBase` o mesmo slot, `FUN_140253cf0`, só esconde e emite `dialogClosed`): o fechar do diálogo | esconde; emite `dialogClosed`; pede o handler de chat e chama `FUN_14026ae00`; chama `FUN_140452410` com o controlador da troca; limpa o estado (`FUN_14044f950`) |
| `FUN_14026ae00` | sinal `sendCloseNPCChannel` do handler de chat (índice 4) | manda uma `GameclientMessageCloseNPCChannel` vazia → `0x9E`, só o opcode |
| `FUN_140452410` → slot `0x58` | `TNPCTradeProtocolMessageHandler`, método virtual 11 (`FUN_1406f3aa0`) | manda `GameclientMessageCloseNPCTrade` → `0x7C`, só o opcode; só confere se o objeto existe, então sai **mesmo sem troca aberta** |

Resultado: o X manda `0x9E` e depois `0x7C`. O ESC não fecha o diálogo (o `TibiaDialog` consome a tecla) e não
manda nada; o nosso já era assim (etapa 1).

Nosso: `onCloseButtonClick` passou a mandar `g_game.closeNpcTrade()` depois do `closeNpcChannel()`; o marcador
`ASSUMED(15.40)` saiu. No Canary, `0x7C` vira `playerCloseShop` → `closeShopWindow`, que não faz nada sem loja aberta.

Teste offline: a verificação do X agora confere os dois pacotes e a ordem (`9E,7C`); 77 no total. **Não testado em
jogo.**

### Etapa 17 – feita em 2026-12-06 (pontos `ASSUMED(15.40)` da troca e da conversa conferidos no `client.exe`)

Fontes no `client.exe` 15.40 (Ghidra e leitura direta do exe; saída em `PARSE-CLIENT\dados-protocolo\decompilado`):

| Ponto | Oficial (onde) | Antes | Agora |
|---|---|---|---|
| Números dos ícones | tabela `EnumEntry` do enum protobuf `KeywordButtonIcon`: GENERALTRADE 0, POTIONTRADE 1, EQUIPMENTTRADE 2, SAIL 3, DEPOSITALL 4, WITHDRAW 5, BALANCE 6, YES 7, NO 8, BYE 9 | iguais, marcados como suposição | iguais; marcador saiu |
| Linha de botões vazia | `NpcDialog.qml`: o `Item` em volta tem `preferredHeight: talkButtonLayout.height`; `RowLayout` sem filhos tem altura 0 | guardava 35 px | altura 0; a conversa cresce; os espaços de 5 px ficam (`updateDialogGeometry`) |
| Menu da troca | `FUN_140452ae0` (`contextMenuForObject`) | 4 ordenações nos dois modos; capacidade antes das sacolas | compra: name, price, weight, separador, `Buy in shopping bags` (só ouro), `Ignore capacity`; venda: name, price, amount, separador, `Sell equipped`; depois `Show search field` e o aviso |
| Ordenação | opções `sortFieldWhenBuying` e `sortFieldWhenSelling` (leitor `FUN_14020f2c0`; mapa name 0, price 1, weight 2, amount 3) | uma só para os dois modos, padrão nome | uma por modo (`sortByBuy`, `sortBySell` em `g_settings`), padrão nome na compra e **quantidade na venda** |
| Padrões das opções | `FUN_14020f2c0`: `showNameFilter` **true**; `ignoreCapacityWhenBuying`, `purchaseShoppingBagWhenBuying`, `allowSellingEquippedItems`, `allowLargeTradesWithoutWarning` false | busca ligada por suposição | iguais; marcador saiu |
| Aviso de troca grande | `FUN_140452800`: 101 a 10.000 itens abrem `GenericConfirmWithDontShowAgainDialog` (QML em texto no exe): 400 de largura, título `Warning`, texto `npc_trade_allow_large_trades_without_warning`, separador, caixa `Do not show this dialog again!`, `Yes`/`No`; Enter = Yes, Escape = No; `onLargeTradeConfirmed(dontShowAgain)` grava a mesma opção do menu | caixa genérica com título `NPC Trade`, sem caixa de marcar | janela `NpcLargeTradeWindow` (`styles/largetrade.otui`, medidas da janela igual de containers); a caixa marcada com `Yes` grava `noLargeTradeWarning`; a moldura da caixa cresce com textos traduzidos maiores |
| `Price %1` | papel 0x107 do modelo (`FUN_140450450`): peso 0 → `Price %1`, senão `Price %1, %2 oz` | sempre com peso | `formatPriceAndWeight` igual ao oficial; tradução `Preço %s` |
| `Talking to` | `FUN_14044e7e0` (lista de interlocutores mudou): lista vazia fecha; senão atualiza o título e escreve `Talking to %1` | escreve quando a lista muda | igual; sem mudança |
| Quantidade ao escolher | `FUN_140454410`: compra 1 (se o máximo > 0), venda o máximo | igual | sem mudança |

Continuam como suposição: direção da ordenação por quantidade (maior primeiro); `Inspect` no menu, que no
oficial só aparece com o campo `+0x52` da aparência ligado (significado não identificado: o nosso mostra sempre);
moldura de foco ao perder o foco da janela; uso de `{número|texto}`.

Teste offline: 3 verificações novas (linha de botões que recolhe e volta; preço sem peso; aviso desenhado) e as
do menu e do aviso refeitas (menu completo de cada modo, ordenação por modo e gravada, título `Warning`, largura
400, `No` não troca, caixa marcada + `Yes` troca e desliga os avisos); 80 no total. Captura
`wtest_npc_largetrade.png` (em português: `Alerta`, `Não mostrar esta janela novamente!` inteiro). **Não testado
em jogo.**

### Etapa 18 – feita em 2026-12-06 (os pontos que ainda eram suposição, conferidos no `client.exe`)

Fontes no `client.exe` 15.40: Ghidra (`PARSE-CLIENT\projeto-ghidra`, saída em `dados-protocolo\decompilado`) e os
QML internos que estão no exe em texto ou comprimidos com zlib (`TibiaText`, `TibiaSliderNonLinear`,
`TibiaDialog`).

| Ponto | Oficial (onde) | Antes | Agora |
|---|---|---|---|
| Ordenação por quantidade | `FUN_140450770`: maior primeiro; empate por nome e depois id | maior primeiro (suposição) | igual; marcador saiu |
| Seleção ao abrir Buy/Sell | `switchToBuyItems` / `switchToSellItems` chamam `FUN_1404524d0(this, 0, 0)`: nada selecionado | nada selecionado (venda: suposição) | igual; marcador saiu |
| Quantidade ao escolher | `FUN_140454410`: compra 1, venda o máximo; ao atualizar a lista, a compra mantém o valor (limitado ao máximo) e a venda cai para o máximo se passar dele | igual | sem mudança; marcador saiu |
| Marcação do NPC | linhas do NPC (tipo 1): `} {` junta os trechos e todo `{...}` vira link; `{#cor\|texto}` só vale no tipo 3; `{n\|texto}` só nas mensagens de loot | `{#cor\|texto}` colorido e `{n\|texto}` só texto | `parseNpcMarkup`: junção `} {` e todo `{...}` é link (o texto inteiro, com `#cor\|` ou `n\|`) |
| Cor do link | `#20A0FF` no exe (o print dava `#1F9FFE`, 1 de diferença do desenho) | `#1f9ffe` | `NPC_KEYWORD_COLOR = "#20a0ff"` |
| Moldura de foco da troca | `TUiFocusManager` (`TNpcDialogController` +0x160) e `TClickAreaEventFilter`: ESC ou um clique fora da área da troca, em qualquer lugar do programa, tira o foco | sumia quando a janela perdia o foco | fica enquanto o foco continua dentro do painel; sai ao clicar fora dele ou com ESC. Aproximado: o motor não tem gancho global de mouse para Lua |
| Histórico da digitação | o diálogo usa o mesmo `TChatController` do chat principal: `CHAT/maxChatInputHistoryLength`, padrão 1000; não grava texto vazio nem repetição do mais novo | histórico próprio, 50 | usa o `messageHistory` do console (`getInputHistory`); `MAX_HISTORY = 1000` |
| Histórico da conversa | `CHAT/maxChatBacklogLength`, padrão 1000 (mínimo 5), lido em `FUN_14022e060` ao criar o canal | `npcHistory` 200; diálogo sem limite | `NPC_HISTORY_MAX = 1000` e o diálogo também corta a 1000 linhas |
| Nomes no título | `FUN_14044dc00`: texto do Qt com várias versões separadas por U+009C, da maior para a menor (`A, B, C and D`, `A, B and others`, `A and others`, `A...`); o Qt mostra a primeira que cabe. NPC desconhecido vira `Some NPC` | até 2 nomes e `others`, sempre | `buildTalkPartnerVariants` + `updateFlagWidth`: a bandeira mede a versão inteira e mostra a primeira que cabe; `Talking to` usa a versão inteira, como `FUN_14044f490` |
| Cor do título | `TibiaText.qml`: `styleType: "Dialog"` por padrão → `white5` `#C0C0C0` | `#C0C0C0` (suposição) | igual; marcador saiu |
| Slider | `TibiaSliderNonLinear.qml`: posição 0 a 1 em passos de 1/máximo; modo `nonLinear` (10% do máximo > 100): metade esquerda linear do mínimo a 50, direita `a + b·e^(c·x)` passando por 50, 10% do máximo e o máximo; `biLinear` (máximo > 100): direita linear de 50 ao máximo; `linear` no resto; entre as pontas arredonda ao passo da faixa. Setas: passo da faixa (descendo para outra faixa para no limiar), Shift 10, Ctrl 100; roda ±10% | curva aproximada com 100 posições; setas de 1 posição | fórmula oficial (`sliderValueForPosition` / `sliderPositionForValue`), uma posição por unidade; setas (`sliderArrowValue`) e roda iguais |

Conferido e mantido como suposição, com o motivo no código:

- Largura mínima da bandeira (186): o `TibiaDialog.qml` só pede 87 + max(70, texto) + 12, sem mínimo; o 186 vem
  do print oficial com `Quentin`.
- Corte das linhas em 110 px: o QML diz 113; a fonte bitmap é 2 a 3 px mais estreita que a do Qt, então 110 corta
  os mesmos textos do print.
- `Talking to` repetido para uma atualização com a mesma lista e `Inspect` no menu: resolvidos na etapa 20.

Teste offline: `-Suite npcdialog` com 83 verificações (novas ou refeitas: slider com os valores da fórmula oficial,
setas, Shift e Ctrl; versões dos nomes e a que cabe numa janela estreita; histórico compartilhado com o console,
sem vazio nem repetição; junção `} {` e links da marcação). O limite de 1000 linhas do diálogo não tem verificação
própria. **Não testado em jogo.**

### Etapa 19 – feita em 2026-12-06 (atalhos "Open NPC Channel" e "Open Loot Channel")

Oficial (`client.exe` 15.40): ação de jogo `OpenNPCChannel`, texto `Chat Channel: Open NPC Channel`
(`label_gameactionidentifier_OpenNPCChannel` no `client.en.qm`), no grupo de `Open Loot Channel`, `Open Channel List`
e `Close Current Channel`. Nenhum preset do `clientoptions.json` oficial liga uma tecla a ela (já `OpenChannelList`
aparece em todos), então começa sem tecla.

Nosso (`game_console/console.lua`): `Keybind.new("Chat Channel", "Open NPC Channel", "", "")`, ligado a
`openNpcTab` no painel do jogo (abre a aba NPCs com o histórico ou seleciona a aba já aberta); apagado no
`onTerminate`. Aparece sozinho na tela de atalhos das opções, onde o jogador escolhe a tecla.

Junto, o vizinho `OpenLootChannel` (`Chat Channel: Open Loot Channel`), também sem tecla em nenhum preset oficial:
`Keybind.new("Chat Channel", "Open Loot Channel", "", "")` chama `openLootTab()`, função nova do console que abre a
aba Loot (canal local `0xFFF0`) ou seleciona a que já está aberta; a lista de canais passou a usar a mesma função.

Teste offline: 2 verificações novas (cada atalho registrado, sem tecla padrão, abre e seleciona a aba, segunda vez
só seleciona; a aba NPCs vem com o histórico, a Loot não duplica e fecha), 85 no total. **Não testado em jogo.**

### Etapa 20 – feita em 2026-12-06 (`Talking to` e `Inspect`, conferidos no `client.exe`)

| Ponto | Oficial (onde) | Antes | Agora |
|---|---|---|---|
| Quando sai o `Talking to` | O `TChatStorage` guarda a lista de ids do 0x1C; `FUN_14026ec10` compara com `memcmp` e só emite `npcTalkPartnersChanged` se mudou. O slot `onNpcTalkPartnersChanged` do diálogo (`FUN_14044e7e0`) escreve a linha no canal do NPC (`FUN_14044f490`, versão inteira dos nomes); lista vazia fecha o diálogo | antes da primeira fala do NPC, comparando os nomes | junto com o 0x1C, comparando os ids (`writeTalkingTo` no fim de `initNpcWindow`); a fala do NPC não escreve mais o cabeçalho; a mesma lista não repete |
| Histórico da aba NPCs | a linha vai para o mesmo canal | o console escrevia o seu `Talking to <NPC>` antes da primeira fala de cada NPC | `game_console.addNpcTalkingTo` grava a mesma linha (com a hora) no histórico; com o diálogo em uso (`npcTalkingToByDialog`), o console não escreve o seu |
| `Inspect` no menu da troca | `FUN_140452ae0` testa o byte `+0x52` do tipo de aparência. O conversor `FUN_140608760` o enche com o offset `+0x76` de `AppearanceFlags` (achado pela instância padrão em `0x1424670c8`); o serializador `FUN_140f14bb0` grava esse offset com a tag `0x90` = **campo 18, `take`** (item que se pega). No menu do mapa (`FUN_14070a1e0`) também precisa de `+0xa5` desligado = offset `+0xe9`, tag `0x108` = campo 33, `ignore_look`; o menu da troca não testa esse | sempre | só se `item.ptr:isPickupable()` (a flag `take`) |

Teste offline: 1 verificação nova (`Inspect` some para um item sem `take`) e as do `Talking to` refeitas (sai com o
0x1C, a mesma lista não repete, a fala do NPC não repete, mesma linha no histórico da aba NPCs, reabrir começa só
com o cabeçalho); 86 no total. **Não testado em jogo.**

## 7. Verificação (roteiro para cada etapa)

Offline (`docs/skills/otclient-testes-offline.md`): simular 0x1C com 1 e 3 NPCs, com 0 e 10 botões, e o
fechamento (`fechar = 1`); simular falas com `{trade}`, `{#FF0000|perigo}`, `{3|texto}` e texto longo para
o recuo; comparar capturas com o print do usuário e com as medidas da seção 4.

Em jogo (Canary 15.40):

| Passo | Esperado |
|---|---|
| `hi` para um NPC comum | Janela com nome no título, outfit, `Talking to <nome>`, botões Yes/No/Bye |
| Clicar em `bye` com o mouse parado no botão | Janela fecha e o tooltip `bye` some junto |
| Fala longa do NPC (ex.: `hi` no Benjamin) | Linhas seguintes recuadas 8 px; clicar numa palavra azul da 2ª linha funciona; copiar a fala não traz espaços extras |
| `hi` para comerciante, banqueiro, barqueiro | Botões trade / deposit all, withdraw, balance / sail |
| Clicar numa palavra azul e num botão | A fala do jogador aparece; o NPC responde |
| Falar com 2 NPCs ao mesmo tempo | Título `A and B` (em português `A e B`) em uma linha; janela estreita mostra `A...`; ícone de vários NPCs, `Talking to A and B` (`Falando com A e B`) assim que o segundo NPC entra, antes da fala dele; a mesma linha na aba NPCs; histórico preservado |
| Clique direito num item da troca | `Look` e `Inspect` em itens comuns; item que não se pega (se o NPC vender algum) só `Look` |
| Fechar no X | NPC encerra a conversa (não responde mais sem novo `hi`) |
| `bye` / afastar-se | Janela fecha sozinha; modo de chat volta ao anterior |
| Aba NPCs com a janela aberta | Não abre nem pisca sozinha |
| Opções → atalhos, `Chat Channel: Open NPC Channel` com uma tecla | A tecla abre a aba NPCs com a conversa até ali; com a aba aberta, só a seleciona |
| Opções → atalhos, `Chat Channel: Open Loot Channel` com uma tecla | A tecla abre a aba Loot (e o loot passa a aparecer nela); com a aba aberta, só a seleciona |
| Hotkey de texto e action bar com a janela aberta | Texto vai ao NPC e aparece na janela |
| `trade` | Painel de troca abre sem item escolhido, busca visível, gold com vírgula; textos, tooltips e menu da seção 4 |
| Redimensionar, mover, fechar e reabrir | Tamanho e posição mantidos (também depois de sair e entrar no jogo); não fica menor que 307 × 350 |
| Clicar fora da janela | Janela a 90%; ao clicar nela, volta a 100% |
| Enter no jogo com o chat desligado | Botão vira `Chat On` (ou `Chat On*`), a linha da janela liga e recebe o foco |
| Shift+↑ / Shift+↓ na linha | Percorre o que foi digitado na janela e no chat principal (o mesmo histórico) |
| Clique direito numa fala | Menu Select all, Copy Message, Copy Name; arrastar seleciona, Ctrl+C copia |
| `trade` com pouco dinheiro | Itens que não dá para comprar em cinza; máximo do slider = o que o dinheiro paga |
| Item empilhável com muito dinheiro | Slider vai até 10.000: metade esquerda de 1 a 50, três quartos em 1.000; setas sobem 5/10/25/100/1000 conforme a faixa, Shift 10, Ctrl 100; item comum até 100 |
| Comprar mais de 100 | Aviso `Warning` com `You are about to buy N items...`, caixa `Do not show this dialog again!`, `Yes`/`No`; marcar a caixa e `Yes` compra e desliga os próximos avisos (a mesma opção do menu) |
| NPC sem botões de palavra | A linha de botões some e a conversa ganha a altura dela; voltar a ter botões devolve a linha |
| Ordenação | Compra começa por nome, venda por quantidade; mudar a ordenação de um modo não muda a do outro |
| Item sem peso | Linha mostra só `Price N`, sem `, 0.00 oz` |
| Clicar duas vezes rápido em Buy | Só uma compra (botão fica 100 ms desativado) |
| `Sell` | Lista do que o NPC compra; máximo = o que o personagem carrega; `Sell equipped` no menu |
| Menu da troca e reabrir | Ordenação e opções continuam como foram deixadas |
| Comerciante de outra moeda | `Stock:` no lugar de `Gold:`, sem a dica Cash/Bank |

## 8. Pontos em aberto

Resolvidos pelos prints (etapas 9 e 10): formato das linhas (`18:50 Talking to ...`, `18:50 Nome: ...`), iguais aos
nossos. Resolvidos no `client.exe` (etapa 18): marcação e cor do link (`#20A0FF`), ordenação por quantidade, seleção
e quantidade ao abrir, cor do título, nomes com `others`, slider, históricos e moldura de foco (aproximada); etapa 20:
`Talking to` junto com o 0x1C e `Inspect` só para item com `take`.

- Largura mínima 186 da bandeira e corte das linhas em 110 px: medidos nos prints, não no QML (etapa 18).
- Item 15 (exaustão) continua sem mudança.
- Marcador de tutorial do botão: pronto (`setOkButtonTutorialMarker`), mas nada o liga; no oficial só o tutorial
  embutido do cliente liga. Cantos retos (o motor não tem raio de borda).
- Moldura de foco: o oficial vigia cliques em todo o programa; o nosso só vê o foco entrar e sair do painel.
