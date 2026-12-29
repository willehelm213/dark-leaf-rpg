# ROADMAP — Dark Leaf RPG

> **Fonte única de estado atual e próximos marcos de desenvolvimento** do **Dark Leaf — Reino de Clover**. Para histórico de entregas anteriores, consulte [CHANGELOG.md](./CHANGELOG.md).

---

## 📊 Escopo Atual Implementado (`v5.0`)

| Sistema | Estado Atual |
| --- | --- |
| **Tipagem & Compilação Luau** | `7 / 7` módulos com `--!strict`, aprovados no `luau-compile` (`0.751`) e `rojo build` (`v7.8.1`) ✅ |
| **Continente do Reino de Clover** | `6` regiões conectadas por estradas/terreno + `15` baús 3D com respawn (`65s`) ✅ |
| **Modo História Canônico** | `8` capítulos completos (Vila Hage → Palácio das Sombras / Zagred Nv. 100) ✅ |
| **Grimórios & Despertares `[V]`** | `7` Grimórios canônicos (`3`, `4`, `5` Folhas e Sem Capa) + Voo `[F]` + 3 magias cada ✅ |
| **Arsenal & Técnicas** | `3` Estilos Marciais, `7` Espadas 3D (`SwordAssetMap`), `6` Mantos/Acessórios e `3` Técnicas Universais (`[J]`, `[H]`, Passo de Mana) ✅ |
| **Inimigos, Chefes & Contratos** | `15` arquétipos R15 articulados (`7` chefes com drops `%`) + `7` contratos de esquadrão ✅ |

---

## 🎯 Próximos Alvos (`v5.1` → `v6.0`)

1. **Sincronização Completa de Assets no `.rbxlx` / Pacote `.rbxm` (`v5.1`):**
   - Exportar e documentar o manifesto de `ReplicatedStorage.DarkLeafAssets` (`VFXSwordPack`, `FantasyTreesPack`, `LootChestMesh`, `MagicGrimoireBook`, `VFXPack1`) para garantir paridade visual imediata tanto via `rojo serve` quanto em builds limpos.
2. **Persistência & Versionamento de Perfil (`DataStoreService` — `v5.1`):**
   - Adicionar `SchemaVersion` explícito, retry com backoff exponencial (`pcall`) e trava de sessão (`SessionLock`) em `PlayerManager.luau` para proteger inventários, Yul e Grimórios desbloqueados em servidores públicos.
3. **Eventos Dinâmicos de Esquadrão no Continente (`v5.2`):**
   - Invasões periódicas na Capital Real e Masmorras de Mérito dos Cavaleiros Mágicos com ranking de contribuição por dano e recompensas de Estrelas de Esquadrão.
4. **Expansão além da Fronteira Norte — Reinos Vizinhos (`v6.0`):**
   - Abrir o **Portão da Fronteira dos Reinos** (`Z = -615`) rumo ao **Reino Diamond**, **Reino Heart** (Runas de Mana Verdadeira) e **Reino Spade** (`Nv. 100 → 150`, Tríade Negra).
