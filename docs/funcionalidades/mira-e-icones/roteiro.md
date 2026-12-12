---
tipo: analise
status: em-andamento
area: magias
versao: "15.40"
---

# Roteiro: mira de magias e ícones (15.40)

Análise de **2026-12-05** dos itens de "Falta no cliente" do `docs/projeto/pendencias-1540.md`. Nada de código foi alterado
nesta análise. Cada achado diz como foi obtido: **arquivo oficial** (lido de `client.en.qm`, do
`graphics_resources.rcc` ou do `proficiencies-*.json` da pasta `D:\OT SERVER\PARSE-CLIENT\1540`), **leitura de
código** (não reproduzido em execução) ou **suposição**.

## 1. Estado real da mira

O texto antigo do o guia de pendências dizia "ainda não existe no cliente". Está desatualizado: a mira por botão existe e foi
confirmada em jogo em 2026-12-02.

| Parte | Onde | Estado |
|---|---|---|
| Byte de opção e posição no `TALK` 0x96 | `src/client/protocolgamesend.cpp` (`sendTalk`), `Game::talkAimed` | feito, **jogo** |
| Target Options na janela Assign Spell | `modules/game_actionbar/logics/ActionAssignmentWindows.lua`, `html/spells.html` | feito, **offline** e **jogo** |
| Lógica dos modos | `modules/game_spellaim/spellaim.lua` | feito |
| Crosshair | `modules/game_interface/gameinterface.lua` (`startSpellAim`) e `modules/corelib/ui/uitargetselection.lua` | feito, clique real no mapa **sem teste** |
| Servidor | Canary `parseSay`, `spells.cpp` (`applyInstantSpellDirection`), `spell_aim.lua` | feito, **jogo** |

## 2. Achados da mira

### 2.1 Textos oficiais das opções (arquivo oficial: `client.en.qm`)

| Chave oficial | Texto oficial | No cliente hoje |
|---|---|---|
| `assign_spell_dialog_option_crosshair` | Cast with crosshair | igual |
| `assign_spell_dialog_option_mousecursor` | Cast at cursor position | igual |
| `assign_spell_dialog_option_target` | Cast at target | igual (corrigido em 2026-12-05; era "Cast at target feet") |
| `assign_spell_dialog_option_towards_facing` | Cast in facing direction | igual |
| `assign_spell_dialog_option_towards_mousecursor` | Cast towards cursor position | igual |
| `assign_spell_dialog_option_towards_target` | Cast towards target | igual |
| `assign_spell_dialog_option_yourself` | Cast on yourself | igual (acrescentado em 2026-12-05) |
| `assign_spell_dialog_label_target_options` | Target Options: | igual |
| `assign_spell_dialog_no_spell_selected` | No spell selected | conferir na janela |

"Cast on yourself" combina com o byte `4` do `TALK` achado no Ghidra (opções 3 e 4 sem posição). Fica reforçado
que 3 = alvo e 4 = em si mesmo, mas ainda sem captura de tráfego. Em quais magias a opção aparece: desconhecido
(está em `TAssignSpellActionDialogController` do `client.exe`).

### 2.2 Defeitos e riscos (leitura de código)

1. **Clique do crosshair fora do mapa.** `onMouseGrabberRelease` chama `clickedWidget:getTile(...)` em qualquer
   widget; só `UIMap` tem `getTile`. Clicar em painel, minimapa ou battle list com o crosshair ativo deve dar erro
   de Lua antes de `selectedThing = nil`, de restaurar o cursor e de `ungrabMouse`. O `waiting` do `game_spellaim`
   fica `true` e as magias de crosshair param até reiniciar o módulo. É o item "testar o clique real do crosshair".
2. `waiting` não é zerado ao sair do jogo nem quando a mira é interrompida por outro caminho.
3. O cursor oficial `cursor-crosshair-reject` está carregado (`target-reject`) e sem uso. O `cursor-crosshair` em
   uso é idêntico ao oficial (23x23); o hot-spot `9 9` não é o centro (11 11): conferir.
4. Battle list: com item, clicar na criatura da lista usa nela. Com magia, o clique na lista hoje cai no defeito 1.
5. **Chat e hotkeys antigas.** `game_spellaim` troca o `g_game.talk` global, então digitar `exevo mort ora` no
   console abre o crosshair. No oficial o caminho de mira parte da ação do botão (`FUN_140269bf0`); texto digitado
   provavelmente vai como `TALK` comum (byte 0). **Suposição**, falta conferir.
6. A janela mostra Target Options em qualquer versão de protocolo. Antes da 15.40 só as magias de posição têm
   efeito (opcode 228); as opções de direção não fazem nada.
7. Servidor: posição inválida (outro andar, mais de 7 sqm, sem tile) faz o `SpellAim.consume` devolver a posição
   do jogador, então a magia sai nos próprios pés em vez de ser recusada. Não há checagem de linha de visão.
   Limite de 7 sqm e regra da diagonal (empate vai para leste/oeste) não têm fonte anotada: **suposição** sem
   marcador `ASSUMED(15.40)` no Canary.
8. Servidor: a opção 4 não é tratada de forma explícita (cai na posição do jogador por acaso).
9. Lista das 17 magias de direção e das 2 de posição: vem do anúncio; as flags A/B por magia do `client.exe`
   confirmariam. Valor padrão oficial do botão (0 ou 1) para ondas: **suposição**.
10. `pacotes 1540/cliente_para_servidor/chat/0x96_TALK.txt` está como "somente opcode": falta registrar o layout
    lido no Ghidra.

## 3. Achados dos ícones

### 3.1 Folha de magias (arquivo oficial: `images/spells/spell-icons-32x32.png` e `20x20`)

A oficial tem **201 tiles** (0 a 200); a do cliente tem **204** (0 a 203). Até o tile 108 são iguais. Depois a
ordem do cliente é própria (109 e 110 repetem os oficiais 200 e 199; de 111 em diante há deslocamento de 2 e,
depois do 120, de 3). Isso não é defeito por si: o `clientId` do `spells.lua` aponta para a folha do cliente.

Tiles do cliente e o tile oficial de mesma imagem (comparação pixel a pixel):

| Magia | `clientId` | Tile oficial |
|---|---|---|
| Lesser Mystic Repulse | 194 | 183 |
| Thousand Fist Blows | 191 | 184 |
| Divine Barrage | 188 | 185 |
| Ethereal Barrage | 187 | 186 |
| Master of Flames | 197 | 187 |
| Master of Thunder | 198 | 188 |
| Master of Decay | 196 | 189 |
| Elemental Synthesis | 199 | 190 |
| Shared Conservation | 200 | 191 |
| Death Echo | 190 | 192 |
| Divine Defiance | 201 | 194 |
| Shield Bash | 195 | 195 |
| Shield Slam | 189 | 196 |
| Forked Glacier | 193 | 197 |
| Forked Thorns | 192 | 198 |
| Aura of Sapped Strength | 202 | 199 |
| Aura of Exposed Weakness | 203 | 200 |

- As 17 imagens são oficiais; o que é incerto é **qual magia usa qual tile** (a ligação está dentro do
  `client.exe`). Os oficiais 183 a 200 são 18 tiles para 17 magias: sobra o **193** (o "tile 193 sem magia").
- O tile oficial **181** não existe na folha do cliente. Na posição dele o cliente tem o tile 184 (Mass Spirit
  Mend), com imagem que **não existe na folha oficial**. O mesmo vale para o tile 120 (Sharpshooter). São duas
  imagens fora da regra "só imagens oficiais", ou de uma versão anterior da folha.
- Nomes oficiais (`spell_name_*` do `client.en.qm`) que diferem do `spells.lua`: Avatar of Enlightenment (cliente:
  Avatar of Balance), Summon Knight/Paladin/Sorcerer/Druid/Monk Familiar, Invisible, Paralyse Rune, Practise
  Healing, Devestating Knockout (grafia oficial). Palavras confirmadas das novas: Forked Glacier, Forked Thorns,
  Death Echo, Ethereal Barrage, Divine Barrage, Thousand Fist Blows. A lista do `.qm` não traz todas as magias
  (faltam até antigas), então ausência ali não prova nada.

### 3.2 Ícones da Proficiência (arquivo oficial: `proficiencies-*.json`)

- O `rcc` não tem `icons-9`: a folha é do cliente, montada com os tiles de magia ampliados 2x.
- O JSON usa 72 ids de magia. **Só um não tem ícone: o 21**, no Moonsilver Wand e no Stellar Moonsilver Wand
  (`AugmentType` 17), ao lado do 310 (Death Echo). O item antigo "ícones das magias novas além da 304" se resume
  a esse id. Qual magia é a 21 no oficial: a confirmar (no `spells.lua` o id 21 é Sudden Death Rune).
- Ids 262 e 317 estão na tabela `SpellAugmentIcons` e **nenhuma arma os usa**. O 263 é usado (Soul rod).
- **Conflito de id**: a tabela diz 263 = Ice Burst e 262 = Terra Burst; `spells.lua` e o Canary dizem 262 = Ice
  Burst e 263 = Terra Burst. Um dos dois está trocado.
- **Terra Burst tem ícone oficial**: é o tile de magia do `clientId` 154 (oficial 151). Dá para trocar o ícone
  da TibiaWiki por esse tile ampliado, como as outras células.
- A célula do Avatar of Balance (id 283, offset `960 128`) não bate com nenhum tile oficial.
- As 7 células novas são ampliação pura do tile; as antigas têm um tratamento a mais (diferença média de cor por
  volta de 20). Conferir se ficam iguais na tela.

## 4. Resultado da Fase 3: dados oficiais achados no `client.exe` (2026-12-05)

O `client.exe` 15.40 guarda, em recursos Qt comprimidos, o **`spells.json` oficial** (198 magias) e o **código QML da
janela Assign Spell**. Foram extraídos para `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\`
(`spells.json`, `AssignSpellActionDialog.qml`, `SpellList.qml`). São **arquivo oficial**; substituem as suposições das
seções 2 e 3 onde houver conflito. Continua sem captura de tráfego.

### 4.1 Mira

- Enum `ESpellCastOptionalTargetType` = byte final do `TALK`: **0 None, 1 Crosshair, 2 AtMousePosition,
  3 AtTargetOrSelf, 4 OnYourself**. Posição só com 1 e 2. Layout registrado em
  `pacotes 1540\cliente_para_servidor\chat\0x96_TALK.txt`.
- A janela escolhe o bloco pela magia: `crossHairTarget` verdadeiro mostra **quatro** opções (Cast with crosshair,
  Cast at cursor position, Cast at target, Cast on yourself; **padrão crosshair**); chave `aimattarget` mostra três
  (Cast in facing direction = 0, **padrão**; Cast towards cursor position = 2; Cast towards target = 3); as demais
  mostram "None".
- **Magias com crosshair (5, não 2):** Divine Grenade, Death Echo, **Thousand Fist Blows, Divine Barrage e Ethereal
  Barrage**. No cliente só as duas primeiras têm opções.
- **Magias de onda/feixe (17):** a lista do `spellaim.lua` é igual à oficial.
- "Cast at target" é `AtTargetOrSelf`: no alvo, ou em si mesmo quando não há alvo.
- Ainda sem fonte: o que o cliente oficial faz quando a magia é digitada no chat (item 2.2.5) e as regras do
  servidor (alcance, linha de visão, diagonal).

### 4.2 Ícones

- `iconIndex` do `spells.json` é o tile da folha oficial. Comparado com a folha do cliente, **só 4 magias estão com
  ícone diferente do oficial**:

| Magia | Tile oficial | No cliente |
|---|---|---|
| Lesser Ethereal Spear | 156 | usa o do Ethereal Spear (tile 17) |
| Lesser Front Sweep | 157 | usa o do Front Sweep (tile 19) |
| Mass Spirit Mend | 181 | imagem que não existe na folha oficial |
| Sharpshooter | **193** | imagem que não existe na folha oficial |

- Os "ícones incertos" (Ethereal Barrage, Thousand Fist Blows, Forked Thorns, Forked Glacier) e os das outras
  magias novas **estão certos**. O tile 193 é o ícone novo do Sharpshooter.
- Tiles oficiais sem magia: 127, 136, 137, 153 e 162.

### 4.3 Ids, nomes e Proficiência

- **Terra Burst é 262 e Ice Burst é 263** no oficial. A tabela da Proficiência está certa; `spells.lua` e o Canary
  estão trocados.
- Ids oficiais das magias novas (os do cliente e do Canary são outros): Lesser Mystic Repulse 300, Thousand Fist
  Blows 301, Divine Barrage 302, Ethereal Barrage 303, Master of Flames 304, Master of Thunder 305, Master of
  Decay 306, Shared Conservation 309, Death Echo 310, Aura of Sapped Strength 311, Aura of Exposed Weakness 312,
  Sharpshooter 313 (era 135), Divine Defiance 314, Shield Bash 315, Shield Slam 316, Forked Glacier 317, Forked
  Thorns 318, Elemental Synthesis 319. Também: Mud Attack 172 (cliente 174), Bruise Bane 175 (cliente 170).
- Proficiência: **302 é Divine Barrage e 303 é Ethereal Barrage** (a tabela `SpellAugmentIcons` está com os dois
  trocados). O id **21 é Sudden Death Rune** (tile oficial 63): é o ícone que falta.
- Nomes oficiais diferentes do cliente: Invisible, Paralyse Rune, Practise Healing, Practise Magic Missile Rune,
  Summon Knight/Paladin/Sorcerer/Druid/Monk Familiar. O nome oficial é **Avatar of Balance** e **Devastating
  Knockout** (o `.qm` traz textos antigos; o que a seção 3.1 disse sobre esses dois não vale).
- Magias oficiais que o cliente não tem: Find Fiend (`exiva moe res`, id 248, tile 144) e duas runas de tutorial
  sem ícone (179, 180). O cliente tem 8 que o oficial não lista (Conjure Bolt e afins, Enchant Staff, Mentor Other).
- Há 50 magias com nível, mana, recarga ou premium diferentes do `spells.json` (parte é só critério: as da Roda têm
  nível 0 no oficial). Lista: rodar a comparação de novo na Fase 5.

## 5. Roteiro

Ordem sugerida. Cada fase termina com teste e com o guia atualizado.

**Teste em jogo (2026-12-05, servidor Canary local 15.40):** o usuário testou as Fases 1 a 6 e informou "correto", sem
detalhar caso a caso; cada fase e cada rodada abaixo traz a sua nota de teste em jogo.
Depois o usuário testou também a segunda e a terceira rodada da Fase 5 (dados de magia do Canary, runas de tutorial,
Avatar of Balance, grupos de recarga, posturas, Swift Foot e magias da Roda, já com o `canary.exe` dos grupos) e
informou "correto", também sem detalhar caso a caso.

**Fase 1: crosshair (só Lua). Feita em 2026-12-05, offline; testada em jogo pelo usuário em 2026-12-05.**
- **Trocado em 2026-12-12 (offline, sem novo teste em jogo)**: a espera do clique é o `TargetSelection` (ver
  `docs/referencia/design-system.md`), o mesmo de todas as miras. `cancelSpellAim`, `finishSpellAim` e
  `onMouseGrabberRelease`, citados abaixo, não existem mais. Esc cancela ao **soltar** a tecla, como no `client.exe`.
- Feito em `game_interface/gameinterface.lua`: `getSpellAimPosition` (mapa devolve o tile, entrada da battle list
  devolve a posição da criatura, qualquer outro widget cancela) e `cancelSpellAim`, chamado no `onGameEnd`.
  O clique na battle list é `ASSUMED(15.40)`. Cancelar com Esc não foi feito (falta conferir no oficial).
- Testado **offline** (jogador e envio simulados, sem mapa carregado): clique em widget que não é o mapa, clique
  no mapa sem tile, botão direito, clique em entrada da battle list (enviou `exevo mort ora`, opção 1, posição da
  criatura) e cancelamento ao sair; em todos o mouse foi solto e a mira voltou a iniciar. **Não testado**: tile
  real sob o mouse, o que só dá para ver em jogo.
- Plano original da fase:
- Corrigir `onMouseGrabberRelease`: só chamar `getTile` em `UIGameMap`; clique em `UICreatureButton` mira na
  posição da criatura; qualquer outro widget cancela. Limpar estado sempre.
- Zerar `waiting` ao sair do jogo e ao cancelar. Cancelar com Esc (conferir no oficial).
- Teste offline com mapa simulado e depois **em jogo**: Death Echo e Divine Grenade nos três modos, clique no
  mapa, na battle list, em painel, botão direito, troca de andar.

**Fase 2: Target Options iguais ao oficial. Feita em 2026-12-05, offline; testada em jogo pelo usuário em 2026-12-05.**
- Feito: "Cast at target feet" virou o oficial "Cast at target" (`game_spellaim/spellaim.lua`; em `data/locales/pt.lua`
  a chave nova traduz para "Lançar no alvo"). Em protocolo anterior à 15.40 `getAimOptions` não devolve opções para
  as magias de direção (a janela mostra "None"); as de posição continuam com as três (opcode 228).
  "No spell selected" já existia na janela.
- Testado **offline** (janela real, botão simulado), em inglês e português na 15.40 e em inglês na 11.00: Death Echo,
  Divine Grenade, Energy Wave e Light Healing mostram as opções certas, a padrão vem marcada, nenhum texto corta,
  janela 375x646; Apply grava a opção escolhida (3 no Death Echo, 2 no Energy Wave, nenhuma no Light Healing) e
  reabrir um botão com opção 2 salva marca a segunda. **Não testado**: multi-ação, arrastar e copiar botão.
- Fica para depois da Fase 3: "Cast on yourself" e o caminho do chat (item 2.2.5).
- Plano original da fase:
- Trocar "Cast at target feet" por "Cast at target"; conferir as traduções; estado "No spell selected".
- Esconder Target Options das magias de direção em protocolo anterior à 15.40.
- Decidir o caminho do chat (item 2.2.5) depois da leitura da Fase 3.
- Conferir estados: marcado e desmarcado, magia sem opção ("None"), multi-ação, arrastar e copiar botão.

**Fase 3: leitura do `client.exe`. Feita em 2026-12-05 (resultado na seção 4); só leitura, nenhum código do cliente mudou.**
- Plano original da fase:
- `TAssignSpellActionDialogController`: quais opções cada magia mostra e o valor padrão; onde entra "Cast on
  yourself".
- Flags A/B por magia: lista definitiva das magias com mira.
- Tabela magia → índice do ícone: resolve os ícones incertos e o tile 193 de uma vez.
- Registrar o layout do `TALK` em `pacotes 1540`.

**Fase 4: aplicar a Fase 3. Feita em 2026-12-05 só com Lua (cliente e Canary); sem C++, sem troca de exe. Testada em jogo pelo usuário em 2026-12-05.**
- Cliente (`game_spellaim/spellaim.lua`, `game_actionbar/html/spells.html`, `data/locales/pt.lua`): opção 4 "Cast on
  yourself" ("Lançar em si mesmo"); as cinco magias de crosshair com quatro opções (entraram Thousand Fist Blows, Divine
  Barrage e Ethereal Barrage; padrão crosshair); o bloco das opções cresceu 18 px e o separador subiu, mantendo a janela
  em 375x646. O `ASSUMED(15.40)` das opções 3/4 saiu; ficou só o do chat (magia digitada usa a opção padrão).
- Canary (originais em `D:\OT SERVER\backup\spellaim-opcoes-2026-12-05`): `spell_aim.lua` ganhou
  `SpellAim.areaPosition(player, words, range)` (1 e 2 = posição mirada; 3 ou sem opção = alvo, ou o próprio jogador sem
  alvo; 4 = o próprio jogador; posição ou alvo fora de alcance, em outro andar, sem tile ou sem linha de visão recusa
  com "destination out of reach") e a opção 4 no `consume`. `ethereal_barrage.lua`, `divine_barrage.lua` e
  `thousand_fist_blows.lua` passaram a `needTarget(false)` e usam essa posição. **Mudança de regra**: sem alvo, as três
  agora saem ao redor do jogador (fonte: tibiaqa.com, "below your target, or if you have no target below your
  character", para as Barrages; para o Thousand Fist Blows vem só do `crossHairTarget` do `spells.json`).
  `ASSUMED(15.40)`: alcance (7 nas Barrages, 1 no Thousand Fist Blows, os valores que os scripts já tinham) e a
  exigência de linha de visão.
- Testado: cliente **offline** (as 5 magias mostram 4 opções em inglês e português, nada corta, janela 375x646; Apply
  grava 4; os casts mandam `exori dir moe|4`, `exori mas amp pug|3`, `exevo vis hur|0`; Divine Barrage sem opção abre o
  crosshair). Servidor: teste isolado `tests/lua/test_spell_aim.lua` (8 casos, todos passam, rodado com o `luajit` da
  build) e **sintaxe** dos três scripts. **Não testado**: servidor no ar (precisa reiniciar o Canary para carregar os
  scripts) e em jogo.
- Plano original da fase:
- Cliente: quatro opções nas magias de crosshair (com "Cast on yourself" = 4) e incluir Thousand Fist Blows, Divine
  Barrage e Ethereal Barrage; trocar o `ASSUMED(15.40)` das opções 3/4 pela fonte. Canary: tratar a opção 4 e a mira
  dessas três magias.
- Opção 4 no cliente e no servidor; lista de magias corrigida; `ASSUMED(15.40)` retirado do que for confirmado.
- Servidor: recusar posição inválida em vez de lançar nos pés; marcar as suposições restantes. Build local do
  Canary e troca do exe com backup.

**Fase 5: ícones e dados de magia. Feita em 2026-12-05 (cliente em Lua e imagens; Canary em Lua e uma tabela C++). `canary.exe` novo instalado no mesmo dia. Testada em jogo pelo usuário em 2026-12-05.**
- Folhas de magia: `data/images/game/spells/spell-icons-32x32.png` e `20x20` agora são **os arquivos oficiais**
  (201 tiles, cópia direta do `rcc`), e o `clientId` de toda magia do `spells.lua` é o `iconIndex` do `spells.json`.
  Saem as duas imagens que não eram oficiais (tiles antigos 120 e 184); Lesser Ethereal Spear (156), Lesser Front
  Sweep (157), Mass Spirit Mend (181) e Sharpshooter (193) ganham o ícone certo. Magias que o oficial não lista
  (Enchant Staff, Mentor Other) foram levadas para o tile oficial de mesma imagem. O Conjure Sniper Arrow já apontava
  para um tile que não existe (240) e ficou como estava.
- `spells.lua` (dados do `spells.json`): ids oficiais (Terra Burst 262, Ice Burst 263, Mud Attack 172, Bruise Bane
  175, Sharpshooter 313, Practise Magic Missile Rune 168 e as 18 magias novas, 300 a 319); nomes oficiais (Invisible,
  Paralyse Rune, Practise Healing, Practise Magic Missile Rune, Summon ... Familiar); mana, recarga e premium de 44
  magias; entrou Find Fiend (`exiva moe res`, id 248). O **nível não foi mexido**: o oficial traz 0 nas magias da Roda
  e nas Lesser, e o cliente usa o nível para dizer se o personagem pode lançar.
- Proficiência (`game_proficiency`): células novas na `icons-9` e na `icons-9-off` para o id 21 (Sudden Death Rune,
  tile oficial 63) e para o Terra Burst (tile oficial 151), feitas como as outras células novas (tile ampliado 2x; a
  cinza é `0,906 * luminância + 22`, fórmula medida nas células existentes, erro máximo 1). Os arquivos
  `icons-9-terraburst*.png` (ícone da TibiaWiki) foram apagados. 302 passou a Divine Barrage e 303 a Ethereal Barrage.
  O `ASSUMED(15.40)` da lista de magias dos perks moldados saiu.
- Canary (originais em `D:\OT SERVER\backup\spell-ids-oficiais-2026-12-05`): 22 scripts de magia com o id oficial e a
  tabela `SHAPED_AUGMENT_SPELLS` de `weapon_proficiency.cpp` com os ids oficiais (antes traduzia para os ids próprios).
  Efeito: o `proficiencies.json` oficial (que usa os ids oficiais) passa a aplicar os aumentos na magia certa; antes,
  por exemplo, o 310 (Death Echo) caía no Elemental Synthesis. Mud Attack deixou de dividir o id 174 com Magic Patch.
  Build local feita (`D:\canary-build\bin\canary.exe`, sem erro); **exe trocado em 2026-12-05** com o ok do usuário (servidor fechado, os dois
  exes são 15.40, anterior e `.pdb` em `backup-exe\2026-12-05-spell-ids-oficiais`). O servidor subiu com o exe novo:
  "Allowed client protocols: 15.40, 10x and 8.6", "Weapon proficiencies loaded!", nenhum aviso de magia ou script,
  "server online"; depois foi encerrado.
- Testado: cliente **offline** (as 204 magias desenhadas com ícone 32 e 20 px, uma captura conferida; busca por id e
  por palavras devolve os dados novos; os dez ícones da Proficiência conferidos em cor e cinza). Verificação por script:
  todo `clientId`, id e nome do `spells.lua` igual ao `spells.json`. Canary: **sintaxe** dos 22 scripts e compilação.
  **Não testado**: servidor no ar e em jogo (ícone de recarga das magias novas depende do cliente e do servidor com o
  mesmo id).
- **Pendências da fase fechadas em 2026-12-05 (segunda rodada):**
  - Canary, dados de magia iguais ao `spells.json` (originais em `D:\OT SERVER\backup\spell-dados-oficiais-2026-12-05`),
    27 scripts: premium (Haste, Magic Rope e Levitate deixam de ser premium; Strong Ice Wave, Ignite, Curse, Electrify,
    Inflict Wound, Envenom, Holy Flash, Recovery, Restoration, Cancel Magic Shield e os cinco Familiars passam a ser);
    mana (Challenge 40, Wound Cleansing 60, Intense Wound Cleansing 300, Fair Wound Cleansing 135, Arrow Call 30, Mass
    Spirit Mend 400, Shield Slam 110, Enlighten Party 75); recarga (Wound Cleansing e Fair Wound Cleansing 2 s, Intense
    Wound Cleansing 120 s, Bruise Bane 2 s, Mass Spirit Mend 12 s).
  - Runas de tutorial no Canary: Lightest Missile 179, Light Stone Shower 180 e Lightest Magic Missile 168 (ids oficiais;
    antes dividiam os ids 7 e 116 com outras runas).
  - Proficiência: a célula do Avatar of Balance (id 283) foi refeita com o tile oficial 168 ampliado 2x (a antiga tinha
    uma borda que não existe no tile); cinza pela mesma fórmula.
  - Conjure Sniper Arrow: a magia não existe no `spells.json` e a folha oficial não tem ícone para ela (os tiles
    oficiais sem magia são 127, 136, 137 e 153, nenhum identificado como dela). O `clientId` 240 desenhava lixo; passou
    a 105 (Conjure Arrow), como as outras magias de conjurar antigas, que já usam ícone emprestado.
  - Testado: **sintaxe** dos scripts e servidor **subido** (log sem aviso de magia; só o aviso antigo
    `Event onGetFormulaValues not found`, que vinha do `flurry_of_blows.lua`: corrigido na quarta rodada). **Testado em jogo pelo usuário (2026-12-05): correto.**
- **Terceira rodada (2026-12-05): grupos de recarga, Swift Foot e nível das magias da Roda.**
  - Ids oficiais dos grupos, lidos no `client.exe` 15.40 (mapa dos nomes de grupo do `spells.json`, decompilado em
    `dados-protocolo\decompilado\str_SPELLGROUP_STANCE.c`): 1 ATTACK, 2 HEALING, 3 SUPPORT, 4 POWERSTRIKES,
    6 CRIPPLING, 7 FOCUS, 8 ULTIMATESTRIKES, **9 GREATBEAMS, 10 BURSTS_OF_NATURE**, 11 STANCE. O Canary tinha 9 e 10
    trocados (o cliente já estava certo): corrigido em `creatures_definitions.hpp` e `utils/tools.cpp`, que também
    aceita o nome `"stance"` para o 11 (no Canary o 11 se chama `virtue`). `canary.exe` novo **instalado em 2026-12-05**
    (anterior em `backup-exe\2026-12-05-spell-grupos-oficiais`; os dois são 15.40).
  - Posturas no Canary: Protector, Blood Rage, Sharpshooter, Divine Defiance, Elemental Synthesis, Shared Conservation e
    as três Master of ganharam o grupo secundário 11 com a recarga oficial (2, 2, 10, 10, 10, 10 e 30 s). O servidor
    passa a conferir e a **enviar ao cliente** a recarga do grupo; a conferência que existia em Lua
    (`StanceGroup.lastCast` em `on_combat_stances.lua`) saiu. Efeito colateral corrigido: uma Master of não bloqueia mais
    as Auras do sorcerer (grupo crippling, separado no oficial).
  - Swift Foot: grupo focus de 10 s para **2 s**, como no `spells.json`.
  - Magias da Roda (Avatars, Divine Empowerment, Divine Grenade, Executioner's Throw, Ice/Terra Burst, Spiritual
    Outburst): nível 300 para **0** no Canary (continuam com `needLearn`, quem libera é a Roda) e no `spells.lua`. No
    Magical Archive, magia de nível 0 mostra "Wheel of Destiny" em vez de "Spell learnt at level 0"
    (`ASSUMED(15.40)`: o texto do oficial não foi conferido).
  - Cliente, `spells.lua`: o campo `group` de 38 magias passou a trazer o grupo secundário e os tempos oficiais (a
    barra de ação escurece o botão também pelo grupo secundário).
  - Originais do Canary em `D:\OT SERVER\backup\spell-grupos-oficiais-2026-12-05`. Build local feita sem erro.
  - Testado: **sintaxe**; servidor **subido com o exe novo** e os scripts novos (15.40, "Weapon proficiencies
    loaded!", sem aviso de magia, "server online"). **Testado em jogo pelo usuário (2026-12-05): correto.**
- **Quarta rodada (2026-12-05): o que tinha ficado em aberto.**
  - Linha "Source" do Magical Archive: regra e textos **oficiais** (QML do Magical Archive dentro do `client.exe` e
    `client.en.qm`): "Wheel of Destiny" e "The Three-Fold Path" pela chave `source` do `spells.json`, "Initial spell"
    até o nível 2, senão "Spell learnt at level N". Implementado em `Spells.getSourceText` e na tabela `SpellSources`
    (`gamelib/spells.lua`); o `ASSUMED(15.40)` saiu. Tradução nova no `pt.lua`: "Magia inicial" e "Magia aprendida no
    nível %s". O oficial ainda tem a restrição ("Level N" ou "No Restriction"): feita na sexta rodada.
  - Nível 0 (oficial) no Lesser Ethereal Spear e no Lesser Front Sweep, cliente e Canary; Swift Jab e Tiger Clash no
    cliente (no Canary já eram 0).
  - Aviso `Event onGetFormulaValues not found` na subida do Canary: vinha de `flurry_of_blows.lua`, que registrava o
    mesmo nome de função global em dois combates; o `setCallback` consome a global, então o segundo combate (a área
    ampliada pela Roda) ficava **sem fórmula de dano**. Corrigido com uma função por combate. O aviso sumiu do log.
  - Proficiência: a célula do Wrath of Nature (id 56, usada pelo Crypt 1H Rod) estava **vazia** nas duas folhas;
    preenchida com o tile oficial 47 ampliado 2x.
  - Células antigas da Proficiência: **não padronizadas**. Elas são o mesmo desenho dos tiles oficiais, mas ampliado
    com um filtro que suaviza (vieram assim do projeto de origem); as 12 novas são ampliação simples. O `rcc` só tem os
    ícones em 32 px, então não há arquivo oficial em 64 px para copiar. Para escolher o método certo falta um print da
    janela de Proficiência do cliente oficial mostrando um ícone de magia.
    **Resolvido na quinta rodada**, abaixo.
  - Teste da quarta rodada: cliente **offline** (texto da origem em inglês e português para dez magias; grupos de seis magias);
    servidor **subido** (log sem nenhum aviso) e **sintaxe**. **Testado em jogo pelo usuário (2026-12-05): correto**
    (registrado na décima rodada).
- **Quinta rodada (2026-12-05)** — células da Proficiência padronizadas pelo print do cliente oficial 15.40 (grand
  sanguine battleaxe, Fierce Berserk, enviado pelo usuário). O print foi só referência de método; a imagem vem dos tiles
  oficiais do `rcc`.
  - Medido no print: o ícone de magia é o tile de 32 px ampliado **2x sem suavização** (blocos 2x2 idênticos); o cinza é
    a **luminância Rec. 601 arredondada** (`0.299R + 0.587G + 0.114B`), sem o ajuste `0.9059*lum + 22.24` das folhas
    antigas; com o mouse em cima de um perk não ativo, a cor é **metade cinza, metade colorido**.
  - `icons-9.png` e `icons-9-off.png`: as 74 células usadas pelo `SpellAugmentIcons` foram refeitas com essa regra
    (mapa célula → id → `clientId` do `spells.lua`; nenhuma célula antiga divergia do tile esperado).
  - `proficiency.lua`: opacidade do cinza no hover de 0.45 para 0.5.
  - Conferência com o print: célula cinza idêntica em 3004 de 3136 pixels (o resto é o selo sobreposto); mistura do
    hover dentro de 1 unidade em 1008 de 1008 pixels. **Testado em jogo pelo usuário (2026-12-05): correto.**
  - Os demais ícones de perk (`icons-0` a `icons-8`) não foram tocados: a versão cinza deles vem pronta na própria
    folha.
- **2026-12-12:** as folhas `icons-9.png`/`icons-9-off.png` deixaram de ser usadas: a Proficiência desenha a célula da folha
  oficial de magias (2x sem suavizar) e o cinza sai do shader, com a mesma regra medida na quinta rodada.
- **Sexta rodada (2026-12-05)** — Magical Archive: restrição e runas como no cliente oficial 15.40 (QML do Magical
  Archive e `spells.json`, campo `runeParams`).
  - Regra oficial: o cabeçalho e a aba Combat Stats mostram os dados de **uso** (para runa, a runa em si); a aba Rune
    Spell mostra a **magia que cria a runa**. No `spells.lua` a entrada de uma runa só tinha os dados da magia.
  - `spells.lua`: tabela `SpellRuneParams` (36 runas: magic level de uso, quantidade criada, mana de uso, vocações,
    grupo e cooldowns) e `Spells.getUsageInfo(info)`. As runas 179 e 180 do arquivo oficial não existem na lista do
    cliente e ficaram de fora.
  - Cabeçalho: runa mostra "Magic Level N" (antes mostrava o nível da magia que a cria); magia com nível 0 mostra
    "No Restriction"; os ícones de vocação da runa são os de quem pode usá-la.
  - Combat Stats: rótulo "Mana / SP" quando há soul points, valor "mana / soul"; para runa, grupo e cooldowns do uso.
  - Rune Spell: quatro colunas como no oficial: Mana / SP, Spell group, **Restriction** ("Level N") e Amount;
    Cooldown, Group Cooldown e Vocations (ícones).
  - Rótulos em inglês e "Base Power"/"Scales with" vazios: resolvidos na sétima rodada.
  - Testado: cliente **offline** (seis magias: Sudden Death Rune, Paralyse Rune, Intense Healing Rune, Light Healing,
    Avatar of Steel, Conjure Explosive Arrow; textos lidos e captura da aba Rune Spell). **Testado em jogo pelo usuário (2026-12-05): correto.**
- **Sétima rodada (2026-12-05)** — Magical Archive: Base Power, Scales with, Magic Type e rótulos em português.
  - `spells.lua`: tabela `SpellCombatStats` (119 magias) gerada do `spells.json` oficial: `mean` (Base Power),
    `scaling` (Scales with) e `damagetype` (Magic Type); para runa, `mean` e `damagetype` são os do uso
    (`runeParams`). Nomes do `client.en.qm` (`spell_scaling_*`, `damagetype_*`). `Spells.getCombatStatTexts(info)`.
  - O nome exibido para `DAMAGE_HIT` ("Physical") e para os tipos de dano contínuo (`*_DOT`, mesmo nome do elemento)
    era suposição; confirmado na oitava rodada.
  - Magical Archive: as três linhas deixam de mostrar "-" quando o oficial tem o dado; "Scales with" longo é cortado
    com "..." e o texto inteiro fica no tooltip da coluna. A Spell List usa o mesmo Magic Type.
  - Rótulos e restrição com `tr()` e tradução no `pt.lua` (o cliente oficial só tem inglês, então a tradução é nossa).
    Os valores que são termos do jogo (grupo, tipo de magia, escala) ficam em inglês.
  - Runas 179 (Lightest Missile) e 180 (Light Stone Shower): **não incluídas** na lista do cliente. No arquivo oficial
    elas não têm ícone (`iconIndex` nulo), descrição nem vocação.
  - Testado: cliente **offline**, em inglês e português, com seis magias (Sudden Death Rune, Soulfire Rune, Light
    Healing, Avatar of Steel, Flurry of Blows, Brutal Strike). **Testado em jogo pelo usuário (2026-12-05): correto.**
- **Oitava rodada (2026-12-05)** — nomes de Magic Type conferidos no `client.exe` 15.40 (Ghidra,
  `dados-protocolo/decompilado/str_DAMAGE_FIRE_DOT.c` e `str_damagetype_physical.c`).
  - Tabela de nomes do cliente: `DAMAGE_HIT` = 0, FIRE 1, EARTH 2, ENERGY 3, ICE 4, HOLY 5, DEATH 6, HEALING 7,
    DROWNING 8, LIFEDRAIN 9, MANADRAIN 10, AGONY 11; cada `*_DOT` tem **o mesmo número** do elemento. A função
    `140629f00` converte o número em `damagetype_*`, e o 0 cai em `damagetype_physical`. As duas suposições da sétima
    rodada ("Physical" e dano contínuo com o nome do elemento) estão **confirmadas**; o marcador saiu.
  - Achado novo, `ASSUMED(15.40)`: sem tipo de dano o oficial escreve "-" (`spelllist_label_damage_type_none`) ou
    "Variable" (`spelllist_label_damage_type_variable`); a condição que escolhe entre os dois não foi decodificada
    (`str_spelllist_label_damage_type_variable.c`, funções `1404bfef0` e `1404c3120`). O cliente escreve sempre "-".
  - Runas 179 e 180: a lista do Magical Archive oficial é montada em C++ e o QML não mostra o filtro; **não foi
    possível confirmar** se o oficial as lista. Seguem fora. Um print do Magical Archive oficial buscando "Lightest"
    com todas as vocações resolve.
  - Só leitura do cliente oficial e comentário no `spells.lua`; nenhum comportamento mudou.
- **Nona rodada (2026-12-05)** — print do Magical Archive oficial 15.40 (busca "Light", Avatar of Light aberto).
  - Runas 179 e 180: o `spells.json` tem dez magias com "light" no nome e a lista oficial mostra **oito**; faltam
    exatamente Lightest Missile Rune e Light Stone Shower Rune. **Confirmado**: o oficial também não as lista; seguem
    fora, agora sem dúvida.
  - Avatar of Light no print: Mana 1500, Support, Base Power "-", Scales with "-", Cooldown **120min**, Group Cooldown
    2s, Magic Type "-", Range "-", "No Restriction". Tudo igual ao cliente, menos o cooldown, que saía "7200s".
  - Formato do cooldown lido no `client.exe` (função `140621ce0`, textos `time_second_short`, `time_minutes_short`,
    `time_minutes_and_seconds_short`): abaixo de 60 s "%1s"; minutos inteiros "%1min"; senão "%1min %2s". Não usa
    horas. Implementado em `Spells.formatCooldown` (`gamelib/spells.lua`), usado no Magical Archive (cooldown,
    cooldown de grupo, aba Rune Spell) e na Spell List.
  - Magic Type sem tipo de dano: o print mostra "-" para uma magia de suporte. A condição do "Variable" continua
    `ASSUMED(15.40)`.
  - Testado: a função isolada (1s, 59s, 1min, 1min 30s, 2min, 120min) e **sintaxe**. **Testado em jogo pelo usuário
    (2026-12-05): correto.**
- **Décima rodada (2026-12-05)** — "Variable" no Magic Type, pelo print do oficial (Brutal Strike) e pelo
  `client.exe`.
  - Print: Brutal Strike mostra Mana 30, Attack, Base Power 39, "Sword/Axe/Cl...", Cooldown 6s, Group Cooldown 2s,
    Magic Type **Variable**, Range 1. Avatar of Light (nona rodada) mostra "-".
  - Regra lida no `client.exe`: a tabela de nomes de escala (`str_weaponskills.c`) numera weaponskills 0,
    magiclevel 1, distanceskill 2, fistskill 3, **weapon 4**, shieldingskill 5; a função `1404bfef0` usa o nome do
    tipo de dano quando existe e, sem ele, procura o **4** na lista de escala: achou, "Variable"; não achou, "-".
  - `Spells.getCombatStatTexts` aplica a regra; 23 magias do cliente passam a mostrar "Variable" (golpes de knight e
    de monk). Shield Bash e Shield Slam têm Base Power mas não escalam com a arma: seguem "-". O último
    `ASSUMED(15.40)` do `spells.lua` saiu.
  - Testado: a função isolada com sete magias e **sintaxe**. **Testado em jogo pelo usuário (2026-12-05): correto**
    ("Variable" no Brutal Strike; e, da quarta rodada, dano do Flurry of Blows na área expandida pela Roda e nível 0
    das duas Lesser).
- Plano original da fase:
- Com a seção 4: trazer os tiles oficiais 156, 157, 181 e 193 para as quatro magias; ícone do id 21 e troca 302/303
  na Proficiência; Terra Burst com o tile oficial; ids 262/263 e nomes oficiais no `spells.lua` (ids das magias novas
  mexem também no Canary: decidir antes); Find Fiend; revisar as 50 diferenças de nível, mana, recarga e premium.
- Ajustar `clientId` das magias novas conforme a Fase 3 (se a leitura não sair, comparar com os ícones da
  biblioteca de magias do tibia.com).
- Trazer os tiles oficiais 181 e 193 para a folha; decidir o que fazer com os tiles 120 e 184.
- Proficiência: ícone do id 21; resolver 262/263; Terra Burst com o tile oficial; célula do id 283; remover
  317 e 262 se confirmados sem uso; padronizar o tratamento das células.
- Corrigir os nomes de magia para os oficiais.

**Fase 6: conferência no jogo oficial. Feita em 2026-12-05 por observação do usuário no jogo oficial (sem captura de tráfego). Testada em jogo no servidor local pelo usuário em 2026-12-05.**
- Captura de tráfego: não há nenhuma em `D:\OT SERVER\PARSE-CLIENT` nem ferramenta para isso. O tráfego é cifrado
  (XTEA) e o cliente oficial roda com BattlEye; ler os pacotes exigiria injetar código no cliente, o que não será feito
  (risco de banimento da conta). Os valores 0 a 4 do byte do `TALK` já vêm de **arquivo oficial** (enum
  `ESpellCastOptionalTargetType` e o escritor `FUN_140684ff0` do `client.exe`), então a captura só repetiria isso.
- O que continua `ASSUMED(15.40)` é **comportamento do servidor**, que se confere jogando, sem ferramenta. Roteiro para o
  usuário observar no oficial (anotar o resultado e a data):
  1. Divine Barrage, Ethereal Barrage e Thousand Fist Blows com crosshair: a que distância máxima o clique é aceito, e
     a mensagem quando é longe demais.
  2. As mesmas, com parede entre o personagem e o ponto mirado: lança ou recusa.
  3. As mesmas, sem alvo, com "Cast at target": sai ao redor do personagem ou recusa.
  4. Magia de crosshair **digitada no chat** (sem botão): abre o crosshair, lança no alvo ou em si mesmo.
  5. Com o crosshair ativo, clicar numa criatura da battle list: mira na criatura ou cancela. E a tecla Esc.
  6. Magia de onda com "Cast towards cursor position" e o cursor na diagonal: para que lado o personagem vira.
- Com as respostas: ajustar `SpellAim.areaPosition` e os alcances no Canary, o caminho do chat no `spellaim.lua` e o
  clique na battle list no `gameinterface.lua`, e tirar os `ASSUMED(15.40)` correspondentes.
- **Respostas do usuário (observado no jogo oficial, 2026-12-05) e o que mudou:**
  1. Alcance do crosshair: **7 tiles** (mensagem de erro não anotada). Barrages já usavam 7. O Thousand Fist Blows passou
     de 1 para 7 no Canary; o usuário confirmou os 7 tiles para essa magia em separado.
  2. Com parede no caminho: **recusa**. Igual ao que o Canary já fazia.
  3. Sem alvo, "Cast at target": **sai ao redor do personagem**. Igual.
  4. Magia de crosshair digitada no chat: **abre o crosshair**. Igual (o chat usa a opção padrão da magia).
  5. Clique na battle list **mira na criatura** (igual) e **Esc cancela o crosshair**: implementado em
     `gameinterface.lua` (a tecla de "Stop All Actions" só cancela o crosshair quando ele está ativo; `cancelSpellAim`
     devolve `true` quando cancelou).
  6. Onda mirada na diagonal: **prioriza leste/oeste**. Igual ao `getAimedDirection` do Canary (`spells.cpp`).
- Os `ASSUMED(15.40)` da mira saíram do `spellaim.lua`, do `gameinterface.lua`, do `spell_aim.lua` e dos três scripts
  de magia; os comentários citam a observação e a data.
- Testado: **offline**, o Esc (sem mira continua parando o ataque; com mira solta o mouse, não para o ataque e a mira
  volta a iniciar); teste isolado do servidor (8 casos) e **sintaxe** dos scripts. Sem C++: não precisa de build.
  **Testado em jogo pelo usuário (2026-12-05): correto.**