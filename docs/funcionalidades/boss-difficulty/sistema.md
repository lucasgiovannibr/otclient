---
tipo: funcionalidade
status: em-andamento
area: boss
versao: "15.40"
---

# Sistema de Dificuldade Escalável de Boss (Boss Difficulty System)

Revisão completa de 2026-12-04: regras pesquisadas de novo, código do cliente e do servidor relido, lista de correções e
roadmap até o fim. A seção 9 é o roadmap; as seções 7 e 8 são a lista do que falta.

Legenda de confiança: **[OFICIAL]** notícia ou cliente da CipSoft; **[WIKI]** TibiaWiki/Fandom; **[PRINT]** captura da
janela oficial enviada pelo usuário; **[COMUNIDADE]** fansite, só pista; **[NOSSO]** decisão nossa, sem fonte oficial.

## 1. Fontes e versão de origem

| Fonte | Data | O que dá |
|---|---|---|
| tibia.com, notícia "Make Believe" (teaser 2; PDF em `D:\OT SERVER\TibiaWiki\`) | 2026-06-18 | regras da janela, desbloqueio, nível 0, pity, Phosphorus Record **[OFICIAL]** |
| Print da janela oficial (Mimar Haffar, nível 4) | — | layout, textos, valores 6/6/75% **[PRINT]** |
| Imagem do teaser oficial "SU26_T4 - Boss UI" (Mimar Haffar, nível 5; usada no Fandom, `static.wikia.nocookie.net/tibia/images/4/46/SU26_T4_-_Boss_UI.jpg`) | 2026-06-18 | 1ª lista com marcador vermelho (contras), 2ª com verde (prós); prós na ordem "8% more loot.", "'Radiant attire scraps' added to loot pool.", "Title 'Lamp Breaker' unlocked."; rótulos "Highest Difficulty in Group: 25", "Personal Highest Difficulty: 5", "Current Bad Luck Drop Bonus: 2%" **[OFICIAL]** |
| `client.exe` e `client.en.qm` da 15.40 (`D:\OT SERVER\PARSE-CLIENT\1540\bin`) | 15.40 | nomes dos campos e textos da janela **[OFICIAL]** |
| tibia.com, Highscores | lido em 2026-12-04 | categoria 18 = "Phosphorus Record", coluna "Score" = maior dificuldade (máximo visto: 25) **[OFICIAL]** |
| Notícias "Balancing, Fixes and Changes" (2026-07-28) e "Fixes and Changes" (2026-08-18) | — | ajustes dos bosses; Agony em % deixou de escalar **[OFICIAL]** |
| Fandom "Boss Difficulty System" | lido em 2026-12-04 | textos de cada nível 0 a 30 dos 3 bosses **[WIKI]** |
| Fandom "Updates/15.30.a30dad" e "Updates/15.40.bc14e9" | lido em 2026-12-04 | títulos, HP dos bosses, boss Archfoe da 15.40 com dificuldade ajustável **[WIKI]** |
| TibiaQA (bad luck bonus) | 2026-07 | "100% = dobro da chance" **[COMUNIDADE]**, sem fonte |

**Versão de origem: 15.30 (Summer Update 2026, 2026-07-13).** A 15.40 (Winter Update 2026, 2026-11-30) reaproveita o
sistema num boss Archfoe (Banner's Nemesis, quest Banner's Return) "with adjustable difficulty and a pity tracker that
applies only your first drop" **[WIKI]**. O pacote 0x2F/0xC2 está no `client.exe` 15.40. Manter o comportamento da 15.30
e tratar o boss da 15.40 como uso novo do mesmo sistema, com regra de pity própria.

## 2. Regras do jogo

### 2.1 Janela e fluxo **[OFICIAL]**
1. Puxar a alavanca de um boss com o sistema abre a janela de dificuldade; a luta só começa pela janela.
2. Janela e seleção visíveis para os 5 jogadores dos campos; só o **líder** altera e inicia; para os outros 4 os controles
   ficam desabilitados. O cliente oficial troca o rótulo para **"Selected Difficulty:"** nos outros 4
   (`boss_difficulty_selection_difficulty_selection_passive`); o líder vê "Select Difficulty:".
3. Se alguém entrar ou sair de um dos 5 campos, a janela fecha para todos que estão neles.
4. Ao começar, cada jogador teleportado recebe uma mensagem **no log do servidor** confirmando a dificuldade (pesquisado
   de novo em 2026-12-04, sem resultado). Texto exato
   desconhecido.

### 2.2 Teto e desbloqueio **[OFICIAL]**
5. Nível 1 liberado para todos e padrão.
6. Acima de 1, cada personagem teleportado precisa ter liberado o nível; o teto do grupo é o **menor teto pessoal** entre
   os jogadores dos campos, e a janela o mostra.
7. Digitar acima do teto volta sozinho ao máximo permitido.
8. Vencer o boss libera **até o nível vencido + 3**. Progresso por personagem. **[NOSSO]** progresso separado por boss
   (o print mostra valores por boss; a notícia não diz).
9. Máximo: o wiki lista 0 a 30 e "the sky is the limit" na notícia. O maior valor no highscore oficial hoje é 25.

### 2.3 Nível 0 (aprendizado) **[OFICIAL]**
10. Dano recebido reduzido (**-50%** pelo wiki), **sem loot e sem progresso na Bosstiary**; ainda dá para morrer.
11. **[NOSSO]** nível 0 não libera níveis e consome o tempo de espera (`LEARNING_UNLOCKS`, `LEARNING_USES_COOLDOWN`).

### 2.4 Escala por nível **[WIKI]** (confirmada pelo **[PRINT]** no nível 4: +30% / +15% / 6%)

| Nível | Dano recebido (personagens e summons) | HP dos monstros | Loot |
|---|---|---|---|
| 0 | -50% | igual | sem loot, sem Bosstiary |
| 1 | igual | igual | sem bônus |
| n ≥ 2 | +10% x (n-1) | +5% x (n-1) | +2% x (n-1) |

"Hit points **of monsters**": o texto fala de monstros no plural, não só do boss. **[NOSSO]** aplicar a todos os
monstros da sala da luta.

Mecânicas, itens e títulos (limiar = primeiro nível em que a linha aparece no wiki):

| Nível | Mimar Haffar | Maior Domus | Phosphorus |
|---|---|---|---|
| 1 | título Lamp Breaker | título Pit Fighter | título Light Reaver |
| 5 | Radiant attire scraps | — | Radiant attire scraps |
| 7 | — | Radiant attire scraps | — |
| 10 | Cloud in a Bottle; jogadores trocados de andar ao acaso (aviso 4 a 15 s antes); minions mais rápidos | Cloud in a Bottle; guardiões em volta das soul plates; duas maldições com raio maior; soul plate causa root | Cloud in a Bottle; fase 1: protetores na fase de dano, augurs onde o rival nasce; fase 2: campos de tempestade (Lesser Hex ~12 s); fase 3: Sanctified Draining Rifts (40% da HP máx. como Agony) |
| 20 | título Djinn Dominator | título Armor Breaker | título Eclipse Bringer |
| 25 | barreiras quebram mais; custodians explodem | guardiões com efeito de morte; soul plates carregadas dão dano em % | fase 3: magias de área na sala (Holy a cada 10 s, Death a cada 15 s); mais rifts; auric moon sigil +1,25% |
| 26 a 30 | só a fórmula | só a fórmula | auric moon sigil +0,05% por nível |

As duas listas da janela são **contras** e **prós**, não "efeitos" e "recompensas": os ícones do cliente oficial são
`bds_con_icon` e `bds_pro_icon`, o teaser mostra vermelho e verde, e o wiki marca as linhas com `diff-con` e `diff-pro`.
Por isso, no nível 0, "No Boss Loot." e "No Bosstiary Progress." ficam na 1ª lista e "50% less damage" na 2ª **[WIKI]**.

Ordem dos prós:
- **[OFICIAL]** teaser, nível 5: loot %, Radiant attire scraps, título de entrada (título **no fim**).
- **[WIKI]** nível 25 do Phosphorus: título de entrada, loot %, sigil, Cloud in a Bottle, Radiant attire scraps, título
  do nível 20. O wiki põe o título de entrada no começo, o teaser no fim; vale o teaser.
- Seguido (2026-12-04): loot %, sigil, Cloud, Radiant, título de entrada, título do nível 20; a posição do sigil, do
  Cloud e do título 20 vem só do wiki (`ASSUMED(15.30)`).

Linha de título: **[PRINT]** no nível 4 a lista tem só "6% more loot.", sem "Title 'Lamp Breaker' unlocked."; o teaser
do nível 5 tem a linha para um personagem que ainda não tinha vencido. Isso apoia a hipótese de a linha sumir quando o
personagem já tem o título; implementada assim (F9), ainda sem confirmação direta.

Agony em % da vida (Draining Rift): **não escala** com a dificuldade e ignora Barrier, Magic Shield e Gift of Life
(correção oficial de 2026-08-18).

### 2.5 Pity (Current Bad Luck Drop Bonus)
12. **[OFICIAL]** A cada vitória **sem receber peça Moonsilver**, a chance na próxima aumenta; ao receber uma peça, volta
    ao valor inicial. O bônus de cada boss aparece na janela.
13. **[PRINT]** 75% com o personagem que liberou até 6 (provavelmente 3 vitórias). **[COMUNIDADE]** um jogador relatou
    51% depois de vencer no nível 4. Passo, valor inicial e teto **desconhecidos**; os dois números não fecham uma regra
    só (pode depender do nível vencido).
14. **[COMUNIDADE]** o bônus multiplica a chance: 100% = dobro. Sem fonte oficial.
15. **[WIKI]** Banner's Nemesis (15.40): o pity vale só até o **primeiro** drop; depois, só a chance base.
16. **[COMUNIDADE]** o valor aparece também na aba do boss na Bosstiary ("Bad luck drop bonus xx.xx%"). Não há texto
    para isso no `client.en.qm`; a confirmar.

### 2.6 Recompensas fora do loot
17. **[OFICIAL]** Highscore **Phosphorus Record**: quem venceu o end boss, ordenado pela maior dificuldade de uma única
    vitória. No tibia.com é a categoria 18, coluna "Score", empates com o mesmo rank.
18. **[WIKI]** Títulos: Lamp Breaker, Pit Fighter, Light Reaver (garantidos) e Djinn Dominator, Armor Breaker, Eclipse
    Bringer (nível 20). **[OFICIAL]** "new achievements" ligados às lutas; quais e com que condição, a confirmar.
19. **[WIKI]** Classes na Bosstiary: Mimar Haffar e Maior Domus Archfoe (3.500.000 HP); Phosphorus Nemesis (16.000.000 HP).

## 3. Protocolo

Fontes: `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540\...\bestiary_bosstiary\` e o `client.exe` 15.40 lido
no Ghidra (Fase 6, 2026-12-04):
- `14065e240`: parser do 0x2F;
- `1402e7050`: tradutor protobuf → `TBossDifficultySelectionDialogData`, que decide o tipo;
- `140146cf0`: `qt_static_metacall` do `TBossDifficultySelectionDialogController` (propriedade → offset, Start e Cancel);
- `140343960`: timer que envia a mudança de nível;
- `140688330`: escritor do 0xC2.

```
S→C 0x2F
  u8 tipo
  tipo 0 (BossDifficultySelectionDetailed)            campo protobuf → propriedade do controller
    u32  id da seleção (+0x40 → +0xac)                 devolvido em todo 0xC2; não é propriedade QML
    bool (+0x44)                                        isActiveUser = (bool == 0): **0 = líder**
    u16  raceId (+0x48 → +0xb0)
    u16  lowestDifficulty (+0x4c → +0xb4)               mínimo do seletor
    u16  highestDifficultyOfGroup (+0x50 → +0xb8)       teto do grupo, máximo do seletor
    u16  personalHighestDifficulty (+0x54 → +0xbc)
    u32  currentBadLuckDropBonus (+0x58 → +0xc0)        float = u32 / 1000.0 (constante lida: 1000.0)
    string16 x5  playerNames (+0x18..+0x38 → +0xc8)     ASSUMED(15.40): nomes dos jogadores dos campos
  tipo 1: fecha a janela (sem payload; o tradutor emite o sinal de fechar)
  tipo 0 e tipo 2 (BossDifficultySelectionUpdate)
    u16  selectedDifficulty
    u8 n + n string16  conModifiers (ícone bds_con_icon, vermelho)
    u8 n + n string16  proModifiers (ícone bds_pro_icon, verde)

C→S 0xC2 (GameclientMessageBossDifficultySelection)
  u32 id da seleção, u8 ação, [u16 nível nas ações 0 e 2]
  ação 0 = Start Fight, com o nível selecionado (só se isActiveUser)
  ação 1 = Cancel, sem nível (qualquer jogador; o cliente não confere se é líder)
  ação 2 = o nível mudou, com o nível (após um QTimer de espera depois de setSelectedDifficulty)
  ação 3 = o cliente oficial não envia
```

Não há campo de "nível máximo": o seletor vai de `lowestDifficulty` a `highestDifficultyOfGroup`.
`ASSUMED(15.40)` que resta: o que o servidor oficial põe no u32 de seleção (usamos o raceId) e no u16
`personalHighestDifficulty` (usamos o nível liberado pessoal).

Extensão só nossa (não existe no oficial):
- **Opcode estendido 229**: buffer em texto com a máscara de cooldown (bit i-1 = jogador da string i), enviado logo
  depois do tipo 0. **Nunca** acrescentar bytes ao 0x2F: o `getUnreadSize()` conta os pacotes seguintes do mesmo quadro,
  e isso desalinhou o fluxo ("You cannot use this object." e máscara errada, corrigido em 2026-12-04).

## 4. O que existe hoje

### 4.1 Cliente (`modules/game_bossdifficulty/`)
- Janela 841x559 refeita pelo print, imagens oficiais (`bossdifficultysel/`, pódio, `animation-fire-bowl` com 9 quadros
  de 32x48), chamas animadas, nome e roupa do boss pelo `g_things.getRaceData(raceId)`.
- Lê 0x2F tipos 0, 1 e 2; envia 0xC2 (ações 0 Start, 1 Cancel, 2 mudança de nível; Fase 6). Só o líder edita; valor acima do teto volta ao máximo.
- 5 casas sempre visíveis (`TibiaSunkenPillLabel`), na ordem do QML oficial (`BossDifficultySelectionDialog.qml`): 1ª
  string na casa de baixo, no centro; 2ª à esquerda em cima; 3ª à direita em cima; 4ª à esquerda embaixo; 5ª à direita
  embaixo (`PLATE_OF_STRING = {3,1,5,2,4}`). Nome longo cortado com "..." e inteiro na dica.
- Cooldown (opcode 229): casa desativada com borda vermelha de 1px; Start Fight desativado com tooltip.
- Textos em `data/locales/pt.lua`; testes em `tests/lua/bossdifficulty` (21/21, cliente real, pacotes simulados).
- Rótulo "Select Difficulty:" para o líder e "Selected Difficulty:" para os outros (texto do cliente oficial).
- Seleção do nível: `TibiaSpinBox` do design system (2026-12-10), como no QML oficial (`spinBoxComponent`): ir ao
  mínimo, menos, campo, mais, ir ao máximo, com os ícones `icon-arrowskiptoend`/`icon-arrow` (os da direita
  espelhados). Os limites do campo são `minLevel` e o teto do grupo; para quem não é líder o campo e os botões ficam
  desativados.

### 4.2 Servidor (Canary local; Lua, mais o C++ da Fase 5)

| Arquivo (`canary-main/data`) | Função |
|---|---|
| `libs/systems/boss_difficulty.lua` | regras: modificadores, desbloqueio, teto, KV `boss-difficulty`, escala de HP e dano, nível 0 |
| `libs/systems/boss_difficulty_window.lua` | 0x2F, 0xC2, opcode 229, textos por boss, vigia dos campos, cooldown |
| `libs/functions/boss_lever.lua` | `difficulty = true` na config; alavanca só abre a janela; `onUse(player, nível)` começa a luta e passa a zona da sala a `beginFight` |
| `scripts/creaturescripts/monster/boss_lever_death.lua` | vitória registrada na morte do boss |
| `scripts/creaturescripts/monster/boss_difficulty.lua` | `onHealthChange` (dano, também o absorvido pelo Magic Shield), `onManaChange` (mana drain) e `onLogout` |
| `scripts/talkactions/player/boss_difficulty.lua` | `!difficulty boss, nível` para clientes sem a janela |
| `scripts/talkactions/god/boss_difficulty_set.lua` | `/bossdifficulty jogador, boss, nível vencido` |
| `modules/scripts/boss_difficulty/boss_difficulty.lua` + `modules/modules.xml` | recebe o 0xC2 (byte 194) |
| `scripts/systems/reward_chest.lua` | nível 0 sem loot; `lootFactor` x bônus do nível; itens por nível e pity no sorteio (`BD.lootItemFactors`) e pity no resultado; boss do sistema morto fora da janela conta como nível 1 |
| `data-otservbr-global/monster/quests/make_believe/` (`mimar_haffar.lua`, `maior_domus.lua`, `phosphorus.lua`), `.../banners_return/banners_nemesis.lua` | os 4 bosses (Fase 7), só dados, sem sala |
| `libs/functions/monster.lua`, `libs/functions/monstertype.lua` | `getBossReward(..., itemFactors)` e `config.itemFactors` no `generateLootRoll` (fator de chance por item) |

Também da sessão: correção do crash de desligamento (`src/lib/thread/thread_pool.hpp`), compilada e instalada; fechar o servidor sem dump faz parte da preparação do roteiro 25, que o usuário relatou que os testes passaram (sem resultado por caso) em 2026-12-05.

Testado em jogo pelo usuário: janela abre pela alavanca da The Pale Worm (`difficulty = true`, só para teste), o comando
de GM libera níveis, a vida do boss sobe. Em 2026-12-05 o roteiro completo (`docs/funcionalidades/boss-difficulty/roteiro-teste.md`,
Fases 1 a 6) foi rodado em jogo: o usuário relatou que os testes passaram (sem resultado por caso).

## 5. Correções (defeitos no que já existe)

| # | Onde | Defeito | Correção |
|---|---|---|---|
| F1 | servidor, `boss_difficulty.lua` | **Nível 0 deve estar entregando loot** (lido no código, não visto em jogo): `setDropLoot(false)` não impede o baú de recompensa (`scripts/systems/reward_chest.lua` gera loot de todo boss com `isRewardBoss`) | **feito em 2026-12-04** (`BD.monsterLevels`; `reward_chest.lua` sai sem loot no nível 0) |
| F2 | servidor | `BossLeverOnDeath` apaga a luta (`BD.onBossDeath`) e o `BossDeath` do baú pode rodar depois sem saber o nível | **feito em 2026-12-04** (`BD.levelOfMonster`; o nível fica 10 s depois da morte) |
| F4 | servidor, `dropWindowPlayer` (o `onLogout` é global no Canary e roda sempre) | quem sai do jogo fecha a janela no servidor com `notify = false` para **todos**: os outros continuam com a janela aberta no cliente | **feito em 2026-12-04** (`closeWindow(window, true, idDeQuemSaiu)`) |
| F0 | servidor, `BD.scaleDamage` | **o aumento de dano nunca era aplicado**: o Canary entrega o dano negativo ao `onHealthChange` (o `abs` vem depois, em `Game::combatChangeHealth`) e a função saía com `damage <= 0` | **feito em 2026-12-04** (conta com o valor absoluto e devolve com o sinal de entrada) |
| F5 | servidor | dano de quem absorve com Magic Shield não escala | **feito em 2026-12-04**. No Canary o `onHealthChange` roda antes de o dano ser dividido entre vida e mana (e o `onManaChange` desse caminho não roda quando há evento de vida), então o Magic Shield já sai escalado com o F0. Ficou o mana drain: evento `BossDifficultyMana` (`onManaChange`), só com monstro atacante e tipo `COMBAT_MANADRAIN`, `ASSUMED(15.30)` que "damage taken" inclui mana drain |
| F6 | servidor | dano sem atacante (campos e magias da sala, como as de Phosphorus) não escala | **feito em 2026-12-04**: sem atacante, escala só se o jogador está na zona da sala (`fight.zoneName`, de `BossLever:getZone()`); Agony e cura ficam fora. Dano de jogador ou de summon de jogador nunca escala |
| F7 | servidor | summons não recebem mais dano ("characters and their summons") | **feito em 2026-12-04**: a vigia da luta (`BD.watchFight`, a cada 1 s) registra `BossDifficultyDamage` nos summons dos jogadores, inclusive os invocados durante a luta |
| F8 | servidor | HP sobe só no boss; o texto é "monsters" | **feito em 2026-12-04**: a vigia aplica o HP uma vez a cada monstro da zona que não seja summon de jogador, mantendo a proporção da vida atual. `ASSUMED(15.30)`: os summons do boss contam como monstros da sala |
| F9 | servidor, `describe` | linha "Title ... unlocked." aparece em todo nível ≥ 1; o print não a mostra no nível 4 | **feito em 2026-12-04**: `BD.describe(boss, nível, player)` esconde o título que o personagem já tem (`BD.hasTitle`, por `player:getTitles()`); até os títulos existirem no Canary (Fase 5) a linha aparece sempre |
| F10 | servidor, `describe` | ordem dos prós e nível 0 com as listas trocadas | **feito em 2026-12-04**: listas como contras/prós (nível 0 corrigido) e ordem do item 2.4 (teaser oficial, completada pelo wiki); itens agora numa lista ordenada (`items = { {level, text} }`) |
| F11 | servidor | mensagem de início em `MESSAGE_EVENT_ADVANCE`; a notícia diz "server log message" | **aberto (P5)**. Texto e tipo ficaram em constantes (`BD.MSG_TYPE`, `BD.MSG_FIGHT_START`, `ASSUMED(15.30)`); `MESSAGE_EVENT_ADVANCE` já vai ao Server Log. Trocar quando houver print |
| F12 | servidor | cabeçalho de `boss_difficulty_window.lua` ainda diz "string x5 (boss, lider, 3 vazias)" | **feito em 2026-12-04** |
| F13 | cliente | rótulo sempre "Select Difficulty:"; o oficial mostra "Selected Difficulty:" para quem não é líder | **feito em 2026-12-04** (tradução "Dificuldade selecionada:") |
| F14 | servidor | The Pale Worm com `difficulty = true` (teste; a The Pale Worm real não usa o sistema) | **feito em 2026-12-05**, depois do teste em jogo. Antes ficou mantido de propósito (Fase 8): é o único boss com a janela. Junto, `boss_difficulty_test_pale_worm.lua` (título e pity de teste). Desfazer pelo último passo de `docs/funcionalidades/boss-difficulty/roteiro-teste.md`; original da alavanca em `D:\OT SERVER\backup\boss-difficulty-2026-12-04\actions_the_pale_worm_lever.lua` |
| F15 | guias | guia fora do `CLAUDE.md` e do catálogo | **feito em 2026-12-04** |

## 6. Comportamento nosso a confirmar (pode estar diferente do oficial)

| # | Item | Situação |
|---|---|---|
| A1 | Jogador em cooldown | o oficial deve barrar na alavanca com "You have to wait..." (como as alavancas antigas) e não ter tooltip de cooldown: não há texto disso no `client.en.qm`. A janela com cooldown é pedido do usuário (2026-12-04) e fica como extensão |
| A2 | Fechar a janela (tipo 1) | **confirmado em 2026-12-04**: o tradutor oficial fecha a janela no tipo 1 |
| A3 | Ordem das casas e líder no centro | **resolvido em 2026-12-12**: ordem lida no QML oficial 15.40 (`playerNames[0]` no centro) |
| A4 | Ação 2 do 0xC2 | **resolvido em 2026-12-04**: é a mudança de nível do líder (não pré-visualização); o servidor manda o tipo 2 a todos. Cancel de quem não é líder fecha para todos: `ASSUMED(15.40)` |
| A5 | Nível escolhido lembrado por líder e boss (em memória) | sem fonte |
| A6 | Mensagem "You unlocked difficulty N against X." | inventada; o oficial pode não ter. Em `BD.MSG_UNLOCKED` (`nil` desliga) |
| A7 | Criatura sobre o pódio, tamanho do Cancel (42x20) | conferir com print maior |

## 7. Falta implementar

### Servidor
1. ~~**Bônus de loot**~~ **feito em 2026-12-04** (Fase 4): `lootFactor` x `BD.lootFactor(nível)`.
2. ~~**Itens por nível**~~ **feito em 2026-12-05** (Fase 7): `BD.lootItemFactors` zera a chance do item abaixo do limiar
   da janela (`items = { {level, text, itemId} }`) e aplica a chance do sigil por nível (`levelItems`).
3. ~~**Pity**~~ **feito em 2026-12-04** (Fase 4), com valores `ASSUMED(15.30)` até P3. Peças de cada boss registradas na
   Fase 7 (`boss_difficulty_window.lua`).
4. ~~**Nível 0 sem Bosstiary**~~ **feito em 2026-12-04** (Fase 5, compilado e instalado).
5. ~~**Títulos**~~ **feito em 2026-12-04** (Fase 5, compilado e instalado). IDs oficiais desconhecidos (P9).
6. **Achievements** das lutas: descobrir quais (P10) e criar.
7. ~~**Phosphorus Record**~~ **feito em 2026-12-04** (Fase 5, compilado e instalado).
8. **Bosses**: os 4 monstros existem desde 2026-12-05 (Fase 7, só dados). **Falta a sala**: Moonstone Crater, a sala da
   Maior Domus e Radiant Ascendancy não estão no `otservbr.otbm`; sem sala não há alavanca com `difficulty = true` e a
   janela não abre para eles.
9. **Mecânicas por nível**: o gancho existe (`BD.levelOfMonster(monsterId)`); as mecânicas dos níveis 10 e 25 (minions,
   troca de andar, soul plates, campos da sala) dependem da sala e dos minions, que não existem. Ficam para quando houver mapa.

### Cliente
10. ~~F13 (rótulo passivo)~~ **feito em 2026-12-04**.
11. ~~Highscores~~ **feito em 2026-12-04**: `SCORE_CATEGORIES[18]` em `game_highscore.lua` (coluna "Score").
12. Se P7 confirmar o bônus na Bosstiary: mostrar na aba do boss.

## 8. Pesquisas em aberto

| # | Pergunta | Como fechar |
|---|---|---|
| P1 | Qual `u16` do 0x2F é qual campo | **resolvido em 2026-12-04** (seção 3): raceId, lowestDifficulty, highestDifficultyOfGroup, personalHighestDifficulty; o u32 é um id de seleção e o bool é 0 para o líder. A pista do teaser (grupo 25 x pessoal 5) parece dado de demonstração |
| P2 | Sentido do `bool` e das ações 0 a 3 do 0xC2 | **resolvido em 2026-12-04**: bool 0 = líder; ações 0 Start, 1 Cancel, 2 mudança de nível, 3 não usada |
| P3 | Pity: valor inicial, passo, teto; depende do nível? | print/relato com o valor antes e depois de uma vitória; fórum oficial (CM posts julho/2026). Busca de 2026-12-04: notícia e TibiaQA sem números; Fandom recusou acesso (HTTP 402). Usado: início 0, +25 por vitória, sem teto (`BD.PITY_*`) |
| P4 | Linha de título: some quando o personagem já tem o título? | **apoiada** pelo teaser (nível 5, personagem sem vitória, linha presente) contra o print (nível 4, personagem com vitória, sem linha); falta um print do mesmo personagem antes e depois |
| P5 | Texto e tipo da mensagem "server log" do início | print do Server Log oficial (notícia, Fandom e busca de 2026-12-04 não trazem o texto) |
| P6 | Como o oficial fecha a janela e trata cooldown | **resolvido em parte em 2026-12-04**: fecha com o tipo 1. Cooldown: o cliente não tem nada; o servidor oficial deve barrar na alavanca (A1 segue como extensão nossa) |
| P7 | Bônus de azar na Bosstiary | print da aba do boss na Cyclopedia oficial |
| P8 | Máximo de dificuldade (30?) e se há algo acima | highscore e wiki ao longo do tempo |
| P9 | IDs oficiais dos títulos | lista de títulos do cliente 15.40 / pacote da Cyclopedia |
| P10 | Achievements das lutas | página "Achievements" do Fandom, filtro 15.30 |
| P11 | Banner's Nemesis (15.40) usa a mesma janela 0x2F? Usa "scorch level" junto? Textos da janela? | Fandom "Banner's Return Quest" (página vazia em 2026-12-05), notícia da 15.40. Até lá o boss não tem `registerBossInfo` |
| P12 | Bônus de loot: multiplicador da chance de cada item ou mais itens? | sem fonte; implementado como fator no `lootFactor` (`ASSUMED(15.30)`) |

## 9. Roadmap

Ordem pensada para cada fase deixar algo testável em jogo antes da seguinte.

**Fase 1 — Correções do que já existe (Lua, sem compilar)**
**Feita em 2026-12-04** (testada em jogo em 2026-12-05). Arquivos: `libs/systems/boss_difficulty.lua`, `libs/systems/boss_difficulty_window.lua`,
`scripts/systems/reward_chest.lua` (Canary; originais em `D:\OT SERVER\backup\boss-difficulty-2026-12-04\*.before-fase1.lua` e
`reward_chest.original.lua`), `modules/game_bossdifficulty/bossdifficulty.lua`, `data/locales/pt.lua`. Testes: cliente 21/21
(`tests/lua/bossdifficulty`); servidor simulado em LuaJIT (regra e janela, inclusive logout e cooldown); `reward_chest.lua` só
conferido de sintaxe.
F1, F2, F4, F12, F13 e testes. Teste em jogo: nível 0 sem loot no baú; sair do jogo com a janela aberta fecha para
os outros; rótulo "Selected Difficulty:" no segundo jogador.

**Fase 2 — Escala completa do combate (Lua)**
**Feita em 2026-12-04** (testada em jogo em 2026-12-05). F0 (achado nesta fase), F5, F6, F7, F8. Arquivos (Canary):
`libs/systems/boss_difficulty.lua` (`scaleDamage` com sinal, `scaleManaDamage`, `inFightZone`, `watchFight`,
`scaleMonsterHealth`, `beginFight(monster, players, level, zone)`), `libs/functions/boss_lever.lua` (passa `zone`),
`scripts/creaturescripts/monster/boss_difficulty.lua` (`BossDifficultyMana`, dano sem atacante liberado). Originais em
`D:\OT SERVER\backup\boss-difficulty-2026-12-04\*.before-fase2.lua`. Testes: servidor simulado em LuaJIT (dano negativo e
positivo, sem atacante dentro e fora da sala, Agony, dano de jogador e de summon de jogador, mana drain e poção, summon
registrado, HP de monstro novo com proporção, vigia parada no fim) e sintaxe (`luajit -b`).
Teste em jogo: no nível 4, conferir que o dano do boss sobe 30% (comparar com o nível 1), também com Magic Shield (utamo
vita); summon do druida recebendo mais dano; monstro que surge na sala com mais vida; nível 0 com metade do dano.

**Fase 3 — Textos e mensagens (Lua)**
**Feita em 2026-12-04** no que tinha fonte (testada em jogo em 2026-12-05). F9 e F10 feitos; F11 e A6 seguem abertos (sem
texto oficial), agora em constantes. Arquivos (Canary): `libs/systems/boss_difficulty_window.lua` (`describe` com
`player`, `hasTitle`, contras/prós, ordem), `libs/systems/boss_difficulty.lua` (constantes de mensagem). Originais em
`D:\OT SERVER\backup\boss-difficulty-2026-12-04\*.before-fase3.lua`. Testes: servidor simulado em LuaJIT (nível 0, ordem do teaser
no nível 5, ordem do Phosphorus 25, título já obtido escondido, nível 1 com título obtido = lista vazia) e sintaxe.
Teste em jogo: no nível 0 a janela mostra "No Boss Loot." e "No Bosstiary Progress." com o ícone vermelho e "50% less
damage" com o verde; no nível 5 a ordem é loot, Radiant, título.

**Fase 4 — Loot e pity (Lua)**
**Feita em 2026-12-04** (testada em jogo em 2026-12-05). Itens 7.1 e 7.3 e o `u32` da janela com o valor real.
- Bônus de loot: `BD.lootFactor(nível)` = 1 + loot/100 multiplica o `lootFactor` do baú (chance de cada item, P12).
- Pity (`ASSUMED(15.30)`, P3): KV `pity.<raceId>` por personagem, em pontos percentuais. Começa em `BD.PITY_START` (0),
  sobe `BD.PITY_STEP` (25; o print oficial mostra 75% depois de cerca de 3 vitórias) a cada vitória sem peça, sem teto
  (`BD.PITY_MAX = nil`), e volta ao início ao receber uma peça. Bônus de X% = chance x (1 + X/100) (TibiaQA). Só vale
  para os itens registrados em `BD.registerPityItems`; boss sem itens não tem pity e mostra 0%.
- Banner's Nemesis (15.40): `registerPityItems(raceId, itens, true)` faz o pity parar de vez depois do 1º drop
  (KV `pity-done.<raceId>`).
- Janela: `BD.getPityBonus` manda o valor em milésimos (75% = 75000; o cliente divide por 1000).
- Arquivos (Canary): `libs/systems/boss_difficulty.lua`, `libs/systems/boss_difficulty_window.lua`,
  `scripts/systems/reward_chest.lua`, `libs/functions/monster.lua`, `libs/functions/monstertype.lua`. Originais em
  `D:\OT SERVER\backup\boss-difficulty-2026-12-04\` (`*.before-fase4.lua`, `monster.original.lua`,
  `monstertype.original.lua`).
- Testes: servidor simulado em LuaJIT (fator de loot, pity sobe, zera, teto opcional, só até o 1º drop, itens com
  count 0, u32 da janela); `reward_chest.lua`, `monster.lua` e `monstertype.lua` só de sintaxe.
- Teste em jogo: no boss de teste, registrar um item comum do loot dele como peça (ex.: em um script de teste,
  `BossDifficulty.registerPityItems(<raceId>, { <itemId> })`), vencer sem o item e reabrir a janela: "Current Bad Luck
  Drop Bonus" passa a 25%; receber o item volta a 0%. Loot maior em nível alto só aparece em muitas lutas.

**Fase 5 — C++ do servidor (uma compilação)**
**Compilado e instalado em 2026-12-04** (`D:\canary-build\bin\canary.exe`, sem erro; exe anterior em `backup-exe\2026-12-04-fase5-boss-difficulty\`). Testado em jogo em 2026-12-05 (roteiro 25). Antes de trocar o
`canary.exe`: servidor fechado, backup em `backup-exe/`, versão de protocolo conferida e backup do banco (a migração 62
altera a tabela `players`).
- Nível 0 sem Bosstiary: `Monster::m_bosstiaryProgress` + `Monster:setBosstiaryProgress(bool)` /
  `hasBosstiaryProgress()` (`monster.hpp`, `monster_functions.cpp/.hpp`); `Player::onKilledMonster` só chama
  `addBosstiaryKill` com a flag ligada. `BD.beginFight` desliga no nível 0 (só se o método existir, então o exe antigo
  continua funcionando).
- Títulos: `Title(94..99, OTHERS, ..., permanent = true)` em `game.cpp` (Lamp Breaker, Djinn Dominator, Pit Fighter,
  Armor Breaker, Light Reaver, Eclipse Bringer; ids e descrições `ASSUMED(15.30)`). O Canary guarda o título pelo nome
  (KV), então trocar o id depois não perde nada. `BD.grantVictoryRewards` concede na vitória os títulos de limiar ≤ nível
  (`BD.TITLE_IDS`); nível 0 não dá título.
- Phosphorus Record: `HighscoreCategories_t::PHOSPHORUS_RECORD = 18` (id do tibia.com), nome, lista e coluna
  `phosphorus_record` em `game.cpp`; coluna em `schema.sql` (db_version 62) e `data-otservbr-global/migrations/62.lua`.
  A vitória contra Phosphorus grava `GREATEST(phosphorus_record, nível)`. Empates já saem com o mesmo rank (consulta do
  Canary). Como nas outras categorias, quem tem 0 também aparece na lista.
- Cliente: `SCORE_CATEGORIES[18]` em `modules/game_highscore/game_highscore.lua`.
- Originais em `D:\OT SERVER\backup\boss-difficulty-2026-12-04\fase5-src\`.
- Testes: servidor simulado em LuaJIT (títulos por limiar, ids, recorde só no Phosphorus e só com nível ≥ 1, Bosstiary
  desligada só no 0, vitória completa); cliente 21/21; sintaxe de `62.lua` e `game_highscore.lua`. C++ compilado sem erro e
  instalado; o servidor ainda não subiu com ele.
- Teste em jogo (com o exe novo): nível 0 não soma kill na Bosstiary; vencer no nível ≥ 1 dá o título de entrada (para
  testar no boss de teste, incluir `titles` em `BD.registerBossInfo` dele); Highscores mostra "Phosphorus Record".

**Fase 6 — Pesquisa de protocolo (Ghidra)**
**Feita em 2026-12-04** (testada em jogo em 2026-12-05). P1, P2 e P6 resolvidos pelo `client.exe` (seção 3).
- **Corrigido no cliente** (`modules/game_bossdifficulty/bossdifficulty.lua`): layout do tipo 0 (u32 de seleção, bool 0 =
  líder, u16 raceId, sem o u16 de máximo que não existe), ações 0/1/2 oficiais, Start envia o nível, Cancel de qualquer
  jogador envia a ação 1.
- **Corrigido no servidor** (`libs/systems/boss_difficulty_window.lua`, original em `*.before-fase6.lua`): o mesmo
  layout e as mesmas ações; o Start usa o nível do pacote, limitado ao teto do grupo.
- Testes: cliente 21/21 (layout oficial, ações 0/1/2, Cancel do não líder); servidor simulado (bytes do tipo 0, ações,
  Start limitado, Cancel de qualquer jogador).
- Teste em jogo: abrir a janela com dois personagens (líder e outro); mudar o nível no líder atualiza o outro; Start
  inicia no nível escolhido; Cancel do segundo fecha para os dois.
- Cliente e servidor mudaram juntos: os dois precisam estar atualizados (só Lua, sem compilar).

**Fase 7 — Conteúdo (projeto à parte)**
Bosses Make Believe e Banner's Nemesis (7.8, 7.9, 7.2, 7.6). Depende de mapa, monstros e itens.
**Feita em 2026-12-05 só com dados, sem sala** (decisão do usuário: o mapa não tem as áreas). Testada em jogo em
2026-12-05 (casos 29 a 34 do roteiro 25): o usuário relatou que os testes passaram (sem resultado por caso).
- Fonte: TibiaWiki/Fandom (páginas dos bosses, dos itens e da quest, e a tabela da janela, lidas em 2026-12-05) e o
  `staticdata` do client 15.40 (raceId e roupa). Lacunas aproximadas e marcadas (decisão do usuário).

| Boss | raceId / lookType | Oficial | `ASSUMED` |
|---|---|---|---|
| Mimar Haffar | 2812 / 1953 | vida 460.000, XP 3,5 mi, Archfoe, loot (Battle Visor, Spirit Mask, figurine, dirty turban, loot comum com chances das estatísticas) | ataques, defesas, resistências ("100%?"), corpo, chance das peças; Nimbus Hat aqui |
| Maior Domus | 2815 / 1959 | XP 3,5 mi, mitigation 2.53, resistências, falas, Archfoe, loot (Strike Helm, Trail Hood, figurine) | vida (a da Mimar), ataques, loot comum, corpo |
| Phosphorus | 2826 / 1963 | ataques da forma inicial, resistências, fala, XP e loot da forma final (Claymore, Epee, Sceptre, Channeler, Bow, figurine, sigil), Nemesis | vida, um monstro só (sem os 3 estágios), as outras 6 armas Moonsilver aqui |
| Banner's Nemesis | 2902 / 1992 | mitigation 3.69, terra 60% | vida, XP, ataques, Bosstiary e todo o loot (botas "corrupted moonsilver", pity só até o 1º drop) |

- Itens novos no `items.xml`: 54268-54270 (figurines), 54640 (scraps of a radiant attire), 54651 (cloud in a bottle);
  ids, nomes e pesos do `appearances.dat`/Fandom.
- Itens por nível: limiares do texto da janela (Radiant 5, Domus 7; Cloud 10). **Divergência**: a página do item no
  Fandom diz Cloud só da Mimar e da Phosphorus a partir do 15, e Radiant só da Mimar e da Domus; é registro de drops
  vistos, a janela (conferida em jogo pela wiki até 25/15/28) manda o contrário. Ficou a janela.
- Sigil: só no nível 25+ (post citado no Fandom); chance 1,25% + 0,05% por nível, do texto da janela (`ASSUMED(15.30)`:
  chance absoluta).
- Sem sala, boss invocado pelo GM e morto fora da janela conta como nível 1 no baú.
- Testes: sintaxe dos 7 arquivos, nomes e ids do loot conferidos no `items.xml`, corpos conferidos como containers,
  servidor simulado (limiares por boss, sigil no 25 e no 30, pity combinado, texto do sigil) e os testes antigos.
- Backups: `D:\OT SERVER\backup\boss-difficulty-2026-12-04\fase7` e `items.before-fase7.xml`.
- Teste em jogo possível sem sala: `/m Mimar Haffar` (e os outros), conferir roupa, nome, vida, ataques, resistências
  e o baú de recompensa (sem Radiant scraps, Cloud nem sigil); Cyclopedia > Bosstiary com os 4 bosses.

**Fase 8 — Fechamento**
F14 (reverter The Pale Worm), guias (pendências da 15.40), roteiro de teste em jogo
(`docs/funcionalidades/boss-difficulty/roteiro-teste.md`) e commit quando o usuário pedir.
**Feita em 2026-12-05**, com o teste em jogo:
- Roteiro: `docs/funcionalidades/boss-difficulty/roteiro-teste.md` (28 casos: janela, textos, combate, recompensas, cooldown;
  backup do banco antes da migração 62).
- Boss de teste: The Pale Worm segue com `difficulty = true`, e
  `data-otservbr-global/scripts/quests/feaster_of_souls/boss_difficulty_test_pale_worm.lua` (novo, só de teste) dá a ela o
  título "Lamp Breaker" no nível 1 e o Ring of Souls (32621) como peça de pity (raceId 1881). Testado no servidor simulado
  (LuaJIT): janela no nível 1 e 4, títulos por limiar, pity registrado.
- Teste em jogo (2026-12-05): o usuário relatou que os testes passaram (sem resultado por caso).
- F14 desfeito em 2026-12-05 com o servidor fechado: alavanca da Pale Worm restaurada do backup (igual à do fork) e
  `boss_difficulty_test_pale_worm.lua` apagado; cópias dos dois em
  `D:\OT SERVER\backup\boss-difficulty-2026-12-04\teste-pale-worm\`. Para testar de novo, copiar de volta.
- Guias: `docs/projeto/pendencias-1540.md` (feito e falta), `docs/referencia/catalogo-modulos.md`, `CLAUDE.md` e este guia.
- Commit: só quando o usuário pedir.
