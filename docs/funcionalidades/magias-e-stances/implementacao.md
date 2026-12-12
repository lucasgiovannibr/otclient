---
tipo: funcionalidade
status: vivo
area: magias
versao: "15.40"
---

# Magias, stances e mira de magias: notas de implementação

Seções movidas de `docs/projeto/ambiente-local.md` em 2026-12-06 (texto original, cada seção com a data em que foi escrita).

## Magias novas da 15.40 no cliente

Ethereal Barrage, Divine Barrage, Shield Slam, Death Echo, Thousand Fist Blows e Forked Thorns (ids oficiais desde 2026-12-05: 303, 302, 316, 310, 301 e 318; antes 298–303) estão em `modules/gamelib/spells.lua`. Os ícones oficiais foram **acrescentados** no fim das folhas `spell-icons-32x32.png` e `spell-icons-20x20.png` (tiles 187–192), sem trocar a folha: a folha oficial da 15.40 reordenou os tiles a partir do 109 e trocá-la obrigaria a refazer todos os `clientId`. Os mesmos ícones entraram nas folhas `icons-9.png` e `icons-9-off.png` do `game_proficiency` (tiles de 64 px na linha 192, a partir de x=320) e em `SpellAugmentIcons`. Forked Glacier (id 304, `exevo fur frigo`, ícone tile 193 e offset `704 192`) cadastrada do mesmo jeito; o script do Canary é `forked_glacier.lua`.

## Magias e efeitos da 15.40: estado e pendências

- Magias registradas (cliente `spells.lua` + Canary `data/scripts/spells`): ids oficiais 300–319 desde 2026-12-05 (antes 298–314; tabela em `docs/funcionalidades/mira-e-icones/roteiro.md`, seção 4.3). As folhas `spell-icons-*` passaram a ser os arquivos oficiais inteiros e o `clientId` é o `iconIndex` oficial. Ataque: Ethereal Barrage, Divine Barrage, Shield Slam, Death Echo, Thousand Fist Blows, Forked Thorns, Forked Glacier, Lesser Mystic Repulse, Shield Bash. Stances (só alternam o estado em `_G.ActiveStances`; o efeito no combate falta): Master of Decay/Flames/Thunder, Elemental Synthesis, Shared Conservation, Divine Defiance, Aura of Sapped Strength, Aura of Exposed Weakness. Ícones acrescentados nas folhas de 32 e 20 px (tiles 187–203).
- Efeitos: todos os ids do assets 1540 (até 353) têm `CONST_ME_*` no Canary (`utils_definitions.hpp`); os sem nome são `CONST_ME_EFFECT_<id>` (40 em 2026-12-08; os nomes vêm da página Effects/IDs da TibiaWiki). Precisa compilar o Canary para valer.
- A lista completa de pendências está em `docs/projeto/pendencias-1540.md`.

## Modos de mira das magias (15.40)

- Regra do jogo (wiki, Vocation Adjustments 2026): magias com posição podem ser lançadas **com crosshair** (clique no mapa), **na posição do cursor** ou **nos pés do alvo** (nos do jogador, sem alvo). Só o Death Echo usa isso hoje; o Thousand Fist Blows não tem modos de mira, só atinge o alvo e a área ao redor (alcance não confirmado, deixei 1).
- Cliente: módulo `modules/game_spellaim` troca `g_game.talk` e, para as palavras de `AIMED_SPELLS`, descobre a posição pelo modo (a opção global **Spell aim mode** foi removida em 2026-12-02: o modo agora é escolhido por botão em Target Options; sem escolha, crosshair) e a envia por extended opcode **228** (`x,y,z,palavras`) antes de falar a magia. O crosshair usa `startSpellAim` em `game_interface/gameinterface.lua`, sobre o `TargetSelection` (clique esquerdo escolhe, qualquer outro clique cancela).
- Servidor (Canary): `data/scripts/creaturescripts/others/spell_aim.lua` guarda a posição (vale 1,5 s, no máximo 7 sqm e no mesmo andar) e o `death_echo.lua` a consome com `SpellAim.consume`. O evento `SpellAim` é registrado no `login.lua`.
- Para uma magia nova com mira: acrescentar as palavras em `AIMED_SPELLS` (cliente) e chamar `SpellAim.consume(player, palavras)` no script.
- **Mira no TALK (15.40, implementado 2026-12-02)**: o cliente 1540 não usa mais o opcode 228. `g_game.talkAimed(palavras, opção, posição)` (`Game::talkAimed`, `sendTalk`) fecha o `TALK` (0x96) com o byte da opção (0 facing, 1 crosshair, 2 cursor, 3 alvo) e, só para 1 e 2, a posição (x u16, y u16, z u8). A opção é por botão: na janela Assign Spell o bloco **Target Options** (rádios; "None" nas magias sem mira) grava `aimOption` no `ApiJson` (`actionsetting.aimOption`) e em `button.cache.aimOption`/`multiActions`. `game_spellaim.castSpell(palavras, opção)` envia; magias de direção (17) oferecem facing/cursor/alvo, as de posição (Death Echo, Divine Grenade) crosshair/cursor/pés do alvo. Clientes antigos continuam no opcode 228. Canary: `parseSay` lê o byte e `Player:getSpellAim()`; `spells.cpp` aplica a direção (`getAimedDirection`); `spell_aim.lua` usa o aim do talk antes do opcode. Originais em `D:\OT SERVER\backup\spellaim-talk-2026-12-02\`. **Testado**: janela offline (en e pt) e, em 2026-12-02, **em jogo** com o Canary recompilado (`backup-exe/2026-12-02-spellaim-talk/` guarda o exe anterior): funcionou. **Não testado**: captura do tráfego do cliente oficial. `ASSUMED(15.40)`: sentido das opções 3/4 e qual valor é "facing".
- Testado offline (lógica dos três modos, cancelamento e o caminho de soltar o mouse do crosshair, com o tile simulado). Falta testar com o mapa real e o servidor.
- Opções oficiais (2026-12-05, **offline**): os valores do byte são o enum `ESpellCastOptionalTargetType` do `client.exe` (0 None, 1 Crosshair, 2 AtMousePosition, 3 AtTargetOrSelf, 4 OnYourself). Magias de posição (Death Echo, Divine Grenade, Thousand Fist Blows, Divine Barrage, Ethereal Barrage) têm quatro opções; no Canary as três últimas usam `SpellAim.areaPosition` (`spell_aim.lua`). Detalhes em `docs/funcionalidades/mira-e-icones/roteiro.md`.
- Crosshair (2026-12-05, **offline**): `getSpellAimPosition` decide a posição do clique (tile do mapa, criatura da entrada da battle list, ou cancela em qualquer outro widget) e o `TargetSelection` (`corelib/ui/uitargetselection.lua`, desde 2026-12-12) solta a mira ao sair do jogo. Achados e roteiro: `docs/funcionalidades/mira-e-icones/roteiro.md`.

## Efeitos das stances (Canary)

`data/scripts/eventcallbacks/creature/on_combat_stances.lua` aplica o efeito das 8 stances no callback `creatureOnCombat` (depois que o crítico já foi sorteado, por isso os críticos do Master of Thunder e do Master of Decay são aproximações): Masters (bônus do elemento e conversão da próxima magia, janela de 150 ms), Elemental Synthesis e Divine Defiance (ML extra como fração do dano), Shared Conservation (+10% de cura própria e cura de 30% em outro membro da party, com o contexto marcado em `heal_friend.lua` e `nature's_embrace.lua`), Auras (condições de -10% de dano causado e +8% de dano recebido nos monstros atingidos). O desvio de 12% da Divine Defiance é o evento `StanceDodge` e a limpeza no logout é o `StanceLogout` (ambos registrados no `login.lua`). Testar em jogo.

## Regras das stances (exclusividade, recarga e magias removidas)

Regra da wiki: só uma stance ativa por vez, exceto o sorcerer (uma elemental e uma crippling), e todas dividem o grupo de recarga "stance". `StanceGroup.toggle` (em `on_combat_stances.lua`) cuida disso para as 8 stances novas: confere a recarga compartilhada (a da stance lançada), desliga as outras do mesmo conjunto e alterna a stance (a Divine Defiance também tira o buff do Sharpshooter). Expose Weakness e Sap Strength foram tirados de `data/scripts` (cópias em `backup-removed-spells/` do Canary) e da lista do cliente, porque as Auras os substituem. Blood Rage, Protector, Sharpshooter e as Virtues ainda são as magias antigas, não entram no conjunto.

## Stances antigas (Blood Rage, Protector, Sharpshooter)

Na 15.25 viraram stances (nível 20, sem duração): Blood Rage (+30% sword/axe/club, +15% de dano recebido), Protector (+30% shielding, -15% de dano causado e recebido) e Sharpshooter (+40% distance fighting, palavras `utori con`, mana 250). São condições permanentes de atributos, o estado vem da própria condição, e `StanceGroup.toggle` (`on_combat_stances.lua`) cuida da exclusividade (Blood Rage ou Protector; Sharpshooter ou Divine Defiance) e da recarga. A condição é removida no logout. As Virtues dos monks já eram stances no Canary (condição permanente + `setVirtue`).

