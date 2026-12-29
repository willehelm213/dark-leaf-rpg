# AGENTS.md — Guia de Repositório para Agentes de Código

Este arquivo define a arquitetura, regras de engenharia Luau/Roblox, guardrails de segurança e comandos de verificação obrigatórios para agentes de IA e contribuidores atuando no repositório **Dark Leaf RPG (`dark-leaf-rpg`)**.

## 1. Visão Geral da Arquitetura
- **Tipo:** Action RPG para **Roblox Studio** inspirado em *Black Clover*, desenvolvido em **Luau estrito (`--!strict`)** com suporte a sincronização via **Rojo (`default.project.json`)** e empacotamento standalone XML (`build_rbxlx.py` / `DarkLeaf.rbxlx`).
- **Mapeamento do DataModel (`default.project.json`):**
  - `ReplicatedStorage.DarkLeafShared` (`src/shared/`):
    - `DarkLeafConfig.luau` — Fonte única canônica de dados e balanceamento: curvas de XP e Maestria (`Nv. 1 → 100`), 7 Grimórios canônicos, 3 Estilos de Combate Físico, 7 Espadas (+ `SwordAssetMap`), 6 Mantos/Acessórios, 3 Técnicas Universais (`ManaSkin`, `KiSensing`, `ManaStep`), 6 Regiões do Continente de Clover, 8 Capítulos do Modo História, 15 Inimigos/Chefes e 7 Contratos.
  - `ServerScriptService.DarkLeafServer` (`src/server/`):
    - `DarkLeafServer.server.luau` — Orquestrador principal do servidor: cria `DarkLeafRemotes`, inicializa subsistemas, gerencia baús 3D com respawn, NPCs de história/contratos, treinadores, Torre dos Grimórios e handlers de combate/menus.
    - `WorldBuilder.luau` — Construção do continente contínuo do Reino de Clover, zonas seguras (`IsInSafeZone`), estradas/terreno, arenas de chefes, NPCs R15, árvores 3D e 15 baús de tesouro.
    - `PlayerManager.luau` — Perfis de jogador, persistência `DataStoreService`, atributos (`Melee`, `Defense`, `Sword`, `Grimoire`), trilhas de maestria individuais e acoplamento de modelos 3D reais (`ReplicatedStorage.DarkLeafAssets`) via `WeldConstraint`.
    - `EnemyAI.luau` — Spawn, rigs R15 articulados com animações, IA (`Melee`, `Ranged`, `Beast`, `BossAoE`), agrupamento em hitstun, esquiva de Sentido de Ki e drops percentuais de chefes.
    - `SpellSystem.luau` — Combo M1 de 5 golpes adaptado ao slot ativo, validação de cooldown/energia/maestria, magias `Z`/`X`/`C` e transformações `V`.
  - `StarterPlayer.StarterPlayerScripts.DarkLeafClient` (`src/client/`):
    - `DarkLeafClient.client.luau` — HUD, hotbar de 4 slots, animações R15, partículas `VFXPack1`, sons, voo livre 3D, bussóla/marcador do Modo História e menus interativos.

## 2. Convenções de Código, Reuse-First e Segurança
1. **Tipagem Estrita (`--!strict`):** todo script `.luau` em `src/` **deve** começar com `--!strict` na primeira linha, utilizar indentação por tabulação (`\t`) e compilar sem erros no `luau-compile`.
2. **Fonte Única de Dados (`DarkLeafConfig.luau`):** nunca espalhar números mágicos de dano, cooldown, preço em Yul, XP ou IDs de itens pelos scripts de servidor/cliente. Registre qualquer novo Grimório, Espada, Inimigo, Região ou Capítulo em `DarkLeafConfig.luau` e mantenha as listas `*Order` sincronizadas com suas tabelas.
3. **Pipeline Reuse-First (Assets 3D, VFX e Animações):**
   - Priorizar modelos 3D reais, meshes da Creator Store / IA em `ReplicatedStorage.DarkLeafAssets` (`SwordAssetMap`, `FantasyTreesPack`, `LootChestMesh`, `MagicGrimoireBook`, `VFXPack1`) e animações R15 publicadas (`rbxassetid://`), sempre mantendo guardas seguras (`template: Instance?`) caso um asset opcional não esteja carregado no ambiente de teste.
   - Evitar esculpir armas complexas, árvores ou animações por keyframes manuais em Luau quando um asset 3D/animação R15 cobre o caso.
4. **Autoridade no Servidor (Anti-Exploit):**
   - Todo `RemoteEvent` recebido do cliente (`CombatInput`, `MenuAction`) é **não confiável**: valide tipos (`typeof(aimPos) == "Vector3"`, `type(action) == "string"`), distância máxima (`clampAim`), cooldowns (`isReady`), saldo de Yul/Giros, requisitos de Maestria e posse de itens exclusivamente no servidor.
   - Nunca aceitar dano, Yul, XP ou IDs de recompensa enviados diretamente pelo cliente.
5. **Segurança e Proteção do `.rbxlx`:**
   - Proibido `loadstring()`, `getfenv()`, `setfenv()`, cookies `.ROBLOSECURITY`, chaves Open Cloud ou URLs de Discord Webhook no código.
   - Não sobrescrever `DarkLeaf.rbxlx` acidentalmente durante testes automatizados — use `python build_rbxlx.py --output <arquivo_temporario.rbxlx>`.

## 3. Comandos de Validação Local
```bash
# 1. Executar suíte completa de testes (Rojo JSON, coerência de Config, integridade canônica e XML)
python -m unittest discover -s tests -v

# 2. Testar empacotamento XML sem tocar no DarkLeaf.rbxlx principal
python build_rbxlx.py --check

# 3. (Com Luau / Rojo instalados) Compilar todos os scripts .luau e validar build do DataModel
luau-compile --binary src/shared/DarkLeafConfig.luau
rojo build default.project.json -o DarkLeaf_test.rbxlx
```

## 4. Governança de Documentação
- Atualize sempre [`CHANGELOG.md`](./CHANGELOG.md) ao concluir novas mecânicas, correções ou balanceamentos.
- Mantenha [`ROADMAP.md`](./ROADMAP.md) sincronizado com o escopo atual e próximos marcos do jogo.
