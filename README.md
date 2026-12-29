<div align="center">

# ♣ Dark Leaf — Reino de Clover (Roblox Action RPG)

**Action RPG em mundo contínuo inspirado em *Black Clover* para Roblox Studio — escrito em Luau estrito (`--!strict`) com arquitetura Rojo, 8 capítulos canônicos, 7 Grimórios com Despertar e combate R15.**

[![CI — Qualidade, Luau, Rojo e Segurança](https://github.com/willehelm213/dark-leaf-rpg/actions/workflows/ci.yml/badge.svg)](https://github.com/willehelm213/dark-leaf-rpg/actions/workflows/ci.yml)

![Versão](https://img.shields.io/badge/versão-v5.0.1-0ea5e9?style=for-the-badge)
![Linguagem](https://img.shields.io/badge/Luau---!strict-00a2ff?style=for-the-badge&logo=roblox&logoColor=white)
![Rojo](https://img.shields.io/badge/Rojo-7.8%20Compatível-e11d48?style=for-the-badge)
![Conteúdo](https://img.shields.io/badge/História-8%20Capítulos%20%C2%B7%207%20Grimórios-10b981?style=for-the-badge)
![Licença](https://img.shields.io/badge/Licença-MIT-22c55e?style=for-the-badge)

[Como Jogar](#-como-jogar-e-sincronizar) •
[Arquitetura](#-arquitetura) •
[Controles](#-controles) •
[Grimórios](#-os-7-grimórios-canônicos) •
[Modo História](#-modo-história-8-capítulos) •
[ROADMAP](./ROADMAP.md) •
[CHANGELOG](./CHANGELOG.md) •
[CONTRIBUTING](./CONTRIBUTING.md) •
[AGENTS](./AGENTS.md)

</div>

---

## 🎯 Visão Geral

**Dark Leaf — Reino de Clover** é um Action RPG completo para **Roblox Studio** ambientado em um continente único e contínuo do Reino de Clover:

- **Modo História Fiel em 8 Capítulos (`Nv. 1 → 100`):** da Cerimônia na Torre dos Grimórios de Vila Hage (onde você pode **escolher** ou **sortear** seu Grimório inicial) até o confronto contra **Zagred** no Palácio das Sombras.
- **Hotbar de 4 Slots com Maestria Individual (`1 → 100`):** alterne em tempo real entre `[1]` Combate Físico, `[2]` Grimório, `[3]` Espada e `[4]` Vassoura Mágica, destravando habilidades `[Z]`, Voo `[F]`, `[X]`, `[C]` e Despertar `[V]`.
- **Arquitetura Limpa & Auditável:** todo o balanceamento vive em fonte única (`src/shared/DarkLeafConfig.luau`), com autoridade total no servidor (`src/server/`), tipagem `--!strict` e validação automatizada via **Luau Compiler + Rojo + Python `unittest`** no GitHub Actions.

---

## 🚀 Como Jogar e Sincronizar

### 1. Abrir Direto no Roblox Studio
1. Abra [`DarkLeaf.rbxlx`](./DarkLeaf.rbxlx) no **Roblox Studio**.
2. Pressione **`F5`** (ou clique em **Play ▶**).
3. Siga a bússola dourada do **Modo História** a partir de **Vila Hage** e da **Torre dos Grimórios**.

### 2. Desenvolvimento com Rojo (Live Sync)
```bash
# Sincronizar src/ em tempo real com o Roblox Studio (porta 34872)
rojo serve default.project.json

# Gerar um arquivo .rbxlx via Rojo CLI
rojo build default.project.json -o DarkLeaf_rojo.rbxlx
```

### 3. Comandos de Validação e Empacotamento
```bash
# Executar suíte automatizada (Rojo JSON, Config canônica, coerência de módulos e XML)
python -m unittest discover -s tests -v

# Validar geração XML standalone sem sobrescrever DarkLeaf.rbxlx
python build_rbxlx.py --check
```

---

## 🏗 Arquitetura

```mermaid
flowchart LR
    CLIENT["DarkLeafClient.client.luau<br/>HUD · Hotbar 4 Slots · Voo 3D · VFX"] <-->|"DarkLeafRemotes<br/>(RemoteEvents)"| SERVER["DarkLeafServer.server.luau<br/>Orquestrador · Baús 3D · NPCs"]
    CFG["DarkLeafConfig.luau<br/>Fonte Única Canônica (--!strict)"] --> CLIENT
    CFG --> SERVER
    SERVER --> WORLD["WorldBuilder.luau<br/>Continente Contínuo · 6 Regiões"]
    SERVER --> PLAYER["PlayerManager.luau<br/>Perfis · DataStore · Loadout 3D R15"]
    SERVER --> SPELLS["SpellSystem.luau<br/>Combo M1 (5x) · Z/X/C · Despertar V"]
    SERVER --> ENEMY["EnemyAI.luau<br/>Rigs R15 · Hitstun · Boss AoE & Drops"]
```

---

## 🎮 Controles

| Tecla / Comando | Ação |
| --- | --- |
| **`1` / `2` / `3` / `4`** | Alternar Hotbar: `[1]` Estilo Físico · `[2]` Grimório · `[3]` Espada · `[4]` Vassoura Mágica |
| **`Clique Esquerdo (M1)`** | Combo de **5 golpes** adaptado ao slot ativo (golpes 1–4 agrupam em hitstun; 5º é finalizador) |
| **`Z` / `X` / `C`** | Habilidades/Magias do slot ativo (miradas na direção do cursor; destravadas por Maestria) |
| **`V`** | **Despertar / Transformação** do Grimório (Maestria 40–48) |
| **`F`** | Alternar **Voo Livre 3D** (Vassoura Mágica ou voo elemental do Grimório na Maestria 5) |
| **`Q` / `LeftShift` / `Espaço` no ar** | Dash rápido · Correr · **Passo de Mana** (saltos aéreos múltiplos) |
| **`J` / `H`** | Ativar **Mana Skin** (`+22%` Dano/Defesa) · Ativar **Sentido de Ki** (até 5 esquivas automáticas + `+14%` Crítico) |
| **`E`** | Interagir com NPCs, Torre dos Grimórios, Treinadores, Portais de Finral e Baús 3D |
| **`M` / `B` / `N`** | Menus de **Atributos** (`M`), **Inventário & Coleção** (`B`) e **Mapa & Portais** (`N`) |

---

## 📖 Os 7 Grimórios Canônicos

| Grimório | Folhas & Raridade | Voo `[F]` | Despertar `[V]` | Magias (`[Z]` · `[X]` · `[C]`) |
| --- | --- | --- | --- | --- |
| **Fogo** | 3 Folhas · Comum | Propulsão Carmesim | *Espírito da Salamandra* | Rugido do Leão Carmesim · Espiral de Chamas Reais · Garra da Salamandra |
| **Relâmpago** | 3 Folhas · Incomum | Impulso Relâmpago | *Armadura Ceranos* | Orbe Trovejante · Flecha Trovão: Investida · Ira de Ceranos |
| **Água Real** | 3 Folhas · Raro | Planar da Valquíria | *Vestido da Valquíria* | Lança Hidráulica · Berço do Dragão do Mar · Rugido do Dragão do Mar |
| **Vento** | 4 Folhas · Épico | Voo Celestial de Sylph | *Spirit Dive (Yuno)* | Foice de Kamaitachi · Tornado & Espada de Zephyr · Spirit Storm |
| **Trevas** | 3 Folhas · Lendário | Salto Gravitacional | *Zona de Mana: Luz Negra* | Corte de Luz Negra (Avidya) · Buraco Negro · Corte Dimensional: Equinox |
| **Tempo** | Sem Capa · Mítico | Aceleração Cronológica | *Chrono Anastasis (Julius)* | Chrono Stasis · Feixe de Decaimento Secular · Chrono Stasis Grigora |
| **Anti-Magia** | 5 Folhas · Mítico Supremo | Surfe na Demon-Slayer | *Black Asta — Devil Union* | Black Slash · Black Hurricane · Black Meteorite & Divider |

---

## 🗺 Modo História (8 Capítulos) & Regiões de Clover

| Cap. | Região | Objetivo / Chefe Principal | Drops Notáveis |
| --- | --- | --- | --- |
| **1** | Vila Hage (`HageVillage`) | Despertar seu Grimório com **Mestre Drev** na Torre dos Grimórios | Grimório Inicial + Giros |
| **2** | Crânio do Demônio (`HageVillage`) | **Revchi das Correntes** (`Nv. 12`) | *Sabre de Correntes* (`45%`), *Manto de Correntes* (`45%`) |
| **3** | Capital Real & QG Touros Negros (`CloverCapital`) | Apresentar-se ao **Capitão Yami** (lojas de *Katana de Yami*, *Manto dos Touros Negros* e *Sentido de Ki*) | Yul + XP + Giro |
| **4** | Floresta Nebulosa de Saussy (`SaussyForest`) | **Heath Grice** (`Nv. 28`) + Treinadora **Mestra Mereoleona** (*Mana Skin* & *Punhos Vermillion*) | *Florete Glacial* (`40%`), *Manto Glacial* (`40%`) |
| **5** | Masmorra de Cristal — Fronteira Diamond (`CrystalDungeon`) | **Mars do Reino Diamond** (`Nv. 46`) + Altar da *Demon-Dweller* | *Espada de Diamante* (`35%`), *Manto Real de Diamante* (`38%`) |
| **6** | Distrito Oeste da Capital (`CloverCapital`) | **Rades Spirito** (`Nv. 58`) | `+2 Giros` (`60%`) |
| **7** | Santuário de Sephirah (`SephirahLair`) | **Vetto, o Desespero** (`Nv. 72`) & **Patri Desperto** (`Nv. 78`) | *Espada Habitante do Demônio* (`35%`), *Túnica de Sephirah* (`38%`) |
| **8** | Palácio das Sombras (`ShadowPalace`) | **Zagred — Magia de Kotodama** (`Nv. 100`) | *Lança de Kotodama* (`35%`), *Coroa do Submundo* (`35%`), `+3 Giros` (`100%`) |

---

## 📁 Estrutura de Diretórios

| Caminho | Função |
| --- | --- |
| [`default.project.json`](./default.project.json) | Manifesto **Rojo** mapeando `ReplicatedStorage`, `ServerScriptService` e `StarterPlayerScripts`. |
| [`src/shared/DarkLeafConfig.luau`](./src/shared/DarkLeafConfig.luau) | Fonte canônica (`--!strict`) de Grimórios, Espadas, Estilos, Acessórios, Regiões, História, Inimigos e Contratos. |
| [`src/server/DarkLeafServer.server.luau`](./src/server/DarkLeafServer.server.luau) | Orquestrador do servidor, `RemoteEvent`s, baús 3D, diálogos/NPCs, lojas e gacha. |
| [`src/server/WorldBuilder.luau`](./src/server/WorldBuilder.luau) | Construtor do continente contínuo do Reino de Clover, spawns, zonas seguras e props 3D. |
| [`src/server/PlayerManager.luau`](./src/server/PlayerManager.luau) | Perfis, `DataStoreService`, escalonamento de atributos/maestrias e acoplamento de modelos 3D R15. |
| [`src/server/EnemyAI.luau`](./src/server/EnemyAI.luau) | IA de combate R15 (`Melee`, `Ranged`, `Beast`, `BossAoE`), hitstun, esquiva de Ki e drops. |
| [`src/server/SpellSystem.luau`](./src/server/SpellSystem.luau) | Combo M1 de 5 golpes, skills `Z`/`X`/`C`, transformações `V` e disparo de VFX/áudio. |
| [`src/client/DarkLeafClient.client.luau`](./src/client/DarkLeafClient.client.luau) | HUD, hotbar, inputs, voo 3D, animações R15, flipbooks de VFX e menus do jogador. |
| [`build_rbxlx.py`](./build_rbxlx.py) / [`DarkLeaf.rbxlx`](./DarkLeaf.rbxlx) | Empacotador XML standalone (`--output` / `--check`) e arquivo de place para Roblox Studio. |
| [`tests/test_project.py`](./tests/test_project.py) | Suíte automatizada de testes (`unittest`) executada localmente e no GitHub Actions CI. |
| [`CONTRIBUTING.md`](./CONTRIBUTING.md) / [`AGENTS.md`](./AGENTS.md) | Guia de contribuição, regras de autoridade no servidor e diretrizes para agentes de código. |

---

> Estado atual e próximos marcos em **[ROADMAP.md](./ROADMAP.md)** • Histórico de versões em **[CHANGELOG.md](./CHANGELOG.md)** • Distribuído sob a licença **[MIT](./LICENSE)**.
