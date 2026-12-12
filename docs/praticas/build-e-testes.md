---
tipo: pratica
status: vivo
area: build
versao: "15.40"
---

# Build, testes e CI

Para mudanças só em Lua, OTUI, HTML ou imagens **não é preciso compilar**.

## Windows

Requisitos (`docs/building/`): Visual Studio 2026 com C++, vcpkg próprio com `VCPKG_ROOT` definido.

### CMake (presets)

Rodar no "Developer PowerShell" do Visual Studio:

```powershell
cmake --preset windows-release -DTOGGLE_BIN_FOLDER=ON -DOPTIONS_ENABLE_IPO=OFF
```

```powershell
cmake --build --preset windows-release
```

Com `TOGGLE_BIN_FOLDER=ON` o executável sai em `build/windows-release/bin/`. **Sem essa opção ele é gravado na raiz e substitui o `otclient.exe`.** As duas opções são as mesmas do CI. Outros presets: `windows-debug`, `windows-release-asan`, `windows-tests`, `windows-debug-msbuild`, `linux-*`, `macos-*`.

Nesta máquina use `tools/build_local.cmd` (ver `docs/projeto/ambiente-local.md`).

### Solução Visual Studio

`vc18/otclient.sln`, configurações `Debug`, `OpenGL`, `DirectX` (Win32 e x64).

### Atenção

Arquivos `.cpp`/`.h` novos precisam entrar em `src/CMakeLists.txt` **e** `vc18/otclient.vcxproj`. A build usa unity build e precompiled header: um `#include` esquecido pode passar localmente e quebrar em outra configuração.

## Outras plataformas

- Linux: `docs/building/ubuntu.md`, `debian.md`, `wsl-*.md`
- Android: `android/BUILDING.md`
- Web: `Dockerfile.browser`
- Docker: `Dockerfile`

### Problemas já vistos nesta máquina

- `LNK1235` (`otclient_core.lib` corrompida): apagar a lib e o `.obj` recém-gerado em `otclient-build/src` e compilar de novo.
- vcpkg mais novo que o `builtin-baseline` falha ao compilar `angle`.
- Instalar o executável só com o cliente fechado, guardando o anterior em `backup-exe/<data>-<motivo>/`.

## Conferir Lua sem abrir o cliente

O CI compila cada `.lua` de `data/`, `modules/` e `mods/` com LuaJIT. Localmente:

```powershell
& "D:\OT SERVER\CLIENTES\otclient-build\vcpkg_installed\x64-windows-static-release\tools\luajit\luajit.exe" -b "modules\game_store\game_store.lua" NUL
```

Telas são verificadas pelo teste offline com capturas (skill [otclient-testes-offline](../skills/otclient-testes-offline.md)).

## Testes (GoogleTest)

```powershell
cmake --preset windows-tests
```

```powershell
cmake --build --preset windows-tests
```

```powershell
ctest --test-dir build/windows-tests --output-on-failure
```

Cobertura atual é pequena (nada cobre as telas): `tests/map` (spectators), `tests/otml` (aliases), `tests/stdext` (codificação), `tests/ui` (nomes de estilo por dispositivo). 
### Testes de Lua (Proficiência)

`tests/lua/proficiency/zz_lua_tests.lua` roda dentro do próprio cliente (LuaJIT do motor), sem servidor nem jogador:

```powershell
powershell -File toolsun_lua_tests.ps1
```

O script copia o módulo de teste para `mods/zz_lua_tests`, abre e fecha o `otclient.exe`, lê as linhas `LUATEST PASS|FAIL`
no `otclient.log`, apaga o módulo e devolve código 0 (tudo passou) ou 1. 21 casos: custos de Shape e Refine, as 184
opções válidas, o mapa do X (augment, bestiary, gerais), valores lineares do rank 0 ao 10, nome, texto e ícone de cada
opção, selo de augment (helper, cartão do Shape e linha do Options) e a imagem oficial do destaque. Novo caso: uma
função `test('nome', function() ... end)` no arquivo. Ele já achou o Terra Burst (id 262) sem nome.

A linha `LUATEST SUMMARY` é escrita com `g_logger.warning`: o log só vai para o disco a partir de `warning`, e o cliente
fecha sem gravar o que ficou pendente. Com `info`, a suíte passa e o resumo some.

Suíte `bugreport` (`-Suite bugreport`, 27 casos): o id da fala lido pelo C++ no `0xAA`, o `0x81` do Report Text
abrindo a janela, os bytes do `0xF2` (Report Statement, Report Name, Report Bot/Macro, Report Text) e a janela Edit
Text com o botão "Report Text". No fim grava a captura `wtest_textwindow.png` na pasta de dados do cliente. Os títulos são
comparados com `tr()`, porque o cliente de teste pode estar em português.
Ela também confere um **envio feito no C++** (`0x9D`): `ProtocolGame:setTestCapture(true)` guarda o que as funções
de envio escrevem em vez de mandar à conexão e `takeTestSent()` devolve os bytes.

Suíte `cyclopedia` (`-Suite cyclopedia`, 5 casos): o leitor C++ do `0xDA` tipos 13, 14 e 15 (Offence, Defence, Misc)
no formato oficial 15.40, com `ProtocolGame:parseTestBuffer`; cada pacote é seguido de outro para acusar byte a mais
ou a menos. Para testar um executável ainda não instalado: `-Exe "..\otclient-build\bin\otclient.exe"`.

Suíte `targetselection` (`-Suite targetselection`, 15 casos): a mira que espera o clique (`TargetSelection`): botão que
escolhe, cancelar, Esc, sair do jogo, o que cada posição escolhe e cada tela que pede um alvo.

Suíte `graph` (`-Suite graph`, 20 casos): o gráfico `TibiaGraph` (números, medidas, escala, linha, séries) e os cinco
analisadores que o usam (nomes, reset, valores da sessão, menu, DPS no mesmo instante do golpe).

Suíte `gauge` (`-Suite gauge`, 17 casos): o medidor `TibiaGauge` (conta do desvio, posição do ponteiro, linha do alvo,
espelho, dica) e os quatro analisadores que o usam.

Suíte `calendarday` (`-Suite calendarday`, 19 casos): `TibiaCalendarDay` e `TibiaCalendar` (cores, estados, eventos que
cabem, marcadores, grade do mês) e o Event Schedule (ordem, dicas, setas, colunas do login antes e depois do server save).

Suíte `iconselection` (`-Suite iconselection`, 12 casos): `TibiaIconSelectionButton` (estados, posição do ícone, grupo) e
as três telas que o usam: "Edit Mark" do minimapa, "Edit VIP" e filtro de marcas do mapa da Cyclopedia.

Suíte `minimaprose` (`-Suite minimaprose`, 11 casos): `TibiaMinimapRose` (direções, centro, céu sem falha em todas as
horas, hora do jogo) e os três mapas que a usam (distância de cada clique e volta ao centro).

Suíte `maplayers` (`-Suite maplayers`, 15 casos): `TibiaMapLayersSlider` (clique, arrasto, roda, faixa, sem mapa), medidas
do painel do minimapa, botões de zoom e os três mapas, com a faixa de andares de todas as casas dos assets.

Suíte `itemgrid` (`-Suite itemgrid`, 16 casos): `TibiaItemSelectionGrid` (medidas, borda, clique, rolagem, tier, quantidade,
estrelas) e as quatro grades da Forge com lista simulada do servidor.

Suíte `autorepeat` (`-Suite autorepeat`, 25 casos): `TibiaAutorepeatIconButton` e `g_mouse.bindAutoRepeat` (tempos, teclas,
parar ao soltar, sair ou desativar) e quem usa: slider, barra de rolagem, spin box, pontos da Roda e setas das barras de ação.

Suíte `storeconfirm` (`-Suite storeconfirm`, 16 casos): janela "Confirmation of Purchase" aberta pelo botão Buy da Store com
produtos simulados (medidas, quantidades, New/Sale/Time, moedas, tokens, nome longo, Buy/Cancel/Enter/Esc, português).

Suíte `storelist` (`-Suite storelist`, 11 casos): cartões das listas e da Home e painel de compra da Store (faixas, cores, preço
riscado, tooltips, Free, falta de saldo, botão azul/cinza). Os dados são tabelas Lua: a leitura do pacote 0xFC não é testada.

Suíte `houses` (`-Suite houses`, 27 casos): `TibiaKeyValueRowLayout`, `TibiaDatePicker`, `ServerTime` e a aba Houses da
Cyclopedia com uma lista simulada (detalhes de cada estado, as sete telas de ação, o código e a data enviados, avisos dos
campos e textos de resultado). A leitura dos pacotes 195 e 199 não é testada.

## CI (`.github/workflows/`)

- Build para Windows, Linux, macOS, Android, Web e Docker
- Sintaxe Lua: `luajit -b` em todos os `.lua` de `data/`, `modules/`, `mods/`
- reviewdog: cppcheck, luacheck, xmllint (`.reviewdog.yml`)

## Estilo

- `.editorconfig`: 4 espaços em C++ e Lua; OTML/OTUI com 2.
- C++20 (MSVC); GCC/Clang usam C++23.
- Nomes: classes `PascalCase`, métodos `camelCase`, membros `m_`, globais `g_`, ponteiros `XxxPtr`.
