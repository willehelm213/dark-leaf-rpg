## Resumo
Descreva de forma objetiva o que este PR altera no gameplay, mundo, UI, balanceamento ou infraestrutura.

## Tipo de mudança
- [ ] Correção de bug (`fix`)
- [ ] Nova mecânica / Grimório / Região / Chefe (`feat`)
- [ ] Ajuste de balanceamento, drops ou spawns em `DarkLeafConfig` (`data`)
- [ ] Melhoria de UI / VFX / documentação (`docs` / `style`)
- [ ] Refatoração / testes / CI / governança (`chore` / `refactor`)

## Módulos afetados
- [ ] `src/shared/DarkLeafConfig.luau` (Grimórios, Espadas, Estilos, Acessórios, História, Inimigos, Quests)
- [ ] `src/server/DarkLeafServer.server.luau` (Orquestrador, RemoteEvents, NPCs, Baús 3D, Gacha/Lojas)
- [ ] `src/server/WorldBuilder.luau` (Mapa contínuo do Reino de Clover, Spawns, Zonas Seguras)
- [ ] `src/server/PlayerManager.luau` (Perfis, DataStore, Atributos, Maestrias, Loadout 3D R15)
- [ ] `src/server/EnemyAI.luau` (Rigs R15, IA Melee/Ranged/Beast/BossAoE, Drops)
- [ ] `src/server/SpellSystem.luau` (Combo M1, Magias `Z`/`X`/`C`, Transformações `V`)
- [ ] `src/client/DarkLeafClient.client.luau` (HUD, Hotbar, Voo 3D, Animações, VFX, Menus)
- [ ] `default.project.json` / `build_rbxlx.py` / `tests/` / `.github/`

## Checklist obrigatório antes do merge
- [ ] Todos os arquivos `.luau` mantêm `--!strict` no topo e compilam sem erros (`luau-compile` / `rojo build`).
- [ ] `python -m unittest discover -s tests -v` passou 100% localmente.
- [ ] Toda ação sensível (dano, cooldown, Yul, Giros, Maestria e drops) é validada no **servidor** (sem confiar no cliente).
- [ ] Novos itens/inimigos em `DarkLeafConfig.luau` estão sincronizados com suas tabelas `*Order`, `SwordAssetMap` e `ENEMY_SPAWNS`.
- [ ] Nenhum cookie `.ROBLOSECURITY`, chave Open Cloud ou webhook privado foi incluído.
- [ ] `CHANGELOG.md` e/ou `ROADMAP.md` atualizados.

## Evidências / Prints no Roblox Studio (se aplicável)
<!-- Cole prints/vídeos do Playtest (F5) ou a saída dos testes no terminal -->
