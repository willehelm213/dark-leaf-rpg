# CHANGELOG — Dark Leaf RPG

Todas as mudanças relevantes de arquitetura, mundo, combate, progressão e governança do repositório **Dark Leaf** são documentadas neste arquivo. Para o escopo atual e próximos passos, consulte [ROADMAP.md](./ROADMAP.md).

---

## [v5.0.1] — 29/12/2026 — Governança GitHub, Suíte de Testes e CI Luau/Rojo

- **GitHub Actions CI (`.github/workflows/ci.yml`):** pipeline automatizado em 3 jobs (`validate-project` com Python `unittest` + compilador oficial **Luau `0.751`** + build oficial **Rojo `v7.8.1`**, `editorconfig-check` e `secret-scan` com Gitleaks).
- **Suíte Automatizada (`tests/test_project.py`):** valida estrutura do `default.project.json`, diretiva `--!strict` e segurança estática nos 7 módulos `.luau`, coerência cruzada de chaves `Config.*` entre servidor/cliente, integridade canônica de Grimórios/Estilos/Espadas/Acessórios/Capítulos/Quests/Spawns, URIs `rbxassetid://` e geração XML não-destrutiva do `build_rbxlx.py`.
- **Empacotador Seguro (`build_rbxlx.py`):** adicionados argumentos `--output <caminho>` e `--check` para validar a geração do `.rbxlx` em memória/arquivo temporário sem sobrescrever `DarkLeaf.rbxlx`.
- **Governança e Padronização:** adicionados `LICENSE` (MIT), `.gitignore`, `.gitattributes`, `.editorconfig`, `.env.example`, `AGENTS.md`, `CONTRIBUTING.md`, `ROADMAP.md`, `.github/PULL_REQUEST_TEMPLATE.md` e `.github/ISSUE_TEMPLATE/` (`bug_report.md`, `data_correction.md`, `feature_request.md`).

---

## [v5.0.0] — 28/12/2026 — Continente Único do Reino de Clover, 8 Capítulos & 7 Grimórios Canônicos

- **Mundo Contínuo (`src/server/WorldBuilder.luau`):** migração de ilhas oceânicas para um **continente único e conectado do Reino de Clover** com terreno contínuo, estradas reais, rio com ponte, 6 grandes regiões, zonas seguras (`IsInSafeZone`), 15 baús de tesouro 3D com respawn individual (`65s`), árvores mágicas 3D (`FantasyTreesPack`), NPCs R15 e Portão da Fronteira dos Reinos ao norte.
- **Modo História Canônico em 8 Capítulos (`src/shared/DarkLeafConfig.luau`):**
  1. *A Cerimônia dos Grimórios* (Vila Hage — Mestre Drev, com opção de **Escolher** ou **Sortear** o Grimório)
  2. *Emboscada sob o Crânio do Demônio* (Chefe **Revchi das Correntes**)
  3. *Os Touros Negros da Capital* (Capital Real — **Capitão Yami**)
  4. *Névoa Glacial na Aldeia de Saussy* (Chefe **Heath Grice**)
  5. *A Masmorra na Fronteira Diamond* (Chefe **Mars do Reino Diamond**)
  6. *Cerco à Capital Real* (Chefe **Rades Spirito**)
  7. *O Olho do Sol da Meia-Noite* (Chefes **Vetto, o Desespero** & **Patri Desperto**)
  8. *O Demônio do Palácio das Sombras* (Chefe Final **Zagred — Magia de Kotodama**, Nv. 100)
- **7 Grimórios Canônicos (`Fire`, `Lightning`, `Water`, `Wind4Leaf`, `Darkness`, `Time`, `AntiMagic5Leaf`):** cada um com estilo de M1 próprio, voo livre dedicado (`[F]` na Maestria 5), 3 magias (`[Z]`, `[X]`, `[C]`) e Despertar/Transformação (`[V]` — *Salamandra*, *Ceranos*, *Vestido da Valquíria*, *Spirit Dive*, *Zona de Mana*, *Chrono Anastasis* e *Black Asta — Devil Union*).
- **Progressão Limpa (`Nv. 1 → 100` e Maestria `1 → 100`):** hotbar de 4 slots (`[1]` Combate Físico, `[2]` Grimório, `[3]` Espada, `[4]` Vassoura Mágica), 3 Estilos Marciais, 7 Espadas mapeadas para modelos 3D com VFX (`SwordAssetMap`), 6 Mantos/Acessórios, 3 Técnicas Universais (*Mana Skin* `[J]`, *Sentido de Ki* `[H]` e *Passo de Mana*) e 7 Contratos repetíveis.

---

## [v1.0.0] — 19/12/2026 — Commit Inicial (Roblox Studio + Rojo + `DarkLeaf.rbxlx`)

- Estrutura inicial Rojo (`default.project.json`) separando `src/shared`, `src/server` e `src/client`.
- Place `DarkLeaf.rbxlx` e gerador XML `build_rbxlx.py` prontos para execução local no Roblox Studio.
