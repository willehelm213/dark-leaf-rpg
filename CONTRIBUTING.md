# Contribuindo com o Dark Leaf RPG

Obrigado pelo interesse em contribuir com o **Dark Leaf — Reino de Clover**! Este guia reúne o fluxo local com Roblox Studio e Rojo, os testes obrigatórios de CI e as regras de arquitetura do projeto.

## 1. Pré-requisitos e Setup Local

Você pode trabalhar no projeto de duas formas:

### Opção A — Fluxo com Rojo (Recomendado para edição de código)
Requer [Python 3.10+](https://www.python.org/) (para a suíte de validação) e [Rojo 7.x](https://rojo.space/) + plugin do Rojo no Roblox Studio:

```bash
git clone https://github.com/willehelm213/dark-leaf-rpg.git
cd dark-leaf-rpg

# Iniciar servidor de sincronização em tempo real (porta 34872)
rojo serve default.project.json
```

Abra o `DarkLeaf.rbxlx` (ou seu place com `ReplicatedStorage.DarkLeafAssets`) no **Roblox Studio**, conecte o plugin do Rojo e pressione **`F5`** para testar.

### Opção B — Abrir Direto no Roblox Studio
Abra `DarkLeaf.rbxlx` diretamente no Roblox Studio ou gere um `.rbxlx` limpo de teste em arquivo separado com:

```bash
python build_rbxlx.py --output DarkLeaf_dev.rbxlx
```

## 2. Validação antes de abrir um Pull Request

Todo Pull Request passa automaticamente por 3 jobs no GitHub Actions (`validate-project`, `editorconfig-check` e `secret-scan`). Antes de enviar, execute localmente:

```bash
# 1. Suíte automatizada de integridade (Rojo, Config canônica, spawns, URIs de assets e XML)
python -m unittest discover -s tests -v

# 2. Validação não-destrutiva do empacotador .rbxlx
python build_rbxlx.py --check
```

Se tiver os binários do **Luau** e **Rojo** instalados localmente, valide também a compilação de bytecode:

```bash
rojo build default.project.json -o DarkLeaf_test.rbxlx
```

## 3. Regras Essenciais de Qualidade e Segurança

1. **Luau Estrito (`--!strict`) & Indentação:** todos os arquivos `.luau` devem manter `--!strict` no topo e usar indentação com **tabs** (conforme `.editorconfig`). Arquivos `.py` usam 4 espaços e `.json`/`.yml` usam 2 espaços.
2. **Servidor Autoritativo:** toda validação de cooldown, custo de energia/Yul, requisito de maestria, compra, gacha e cálculo de dano acontece no servidor (`src/server/`). Nunca confie em parâmetros enviados pelo cliente sem validar tipo e alcance.
3. **Configuração Centralizada:** novos Grimórios, Espadas, Estilos, Inimigos, Regiões e Capítulos devem ser declarados em [`src/shared/DarkLeafConfig.luau`](./src/shared/DarkLeafConfig.luau) respeitando as tabelas `*Order`.
4. **Zero Segredos:** jamais inclua cookies `.ROBLOSECURITY`, chaves da Roblox Open Cloud ou webhooks privados em scripts ou commits.
5. **Documentação:** atualize [`CHANGELOG.md`](./CHANGELOG.md) e [`ROADMAP.md`](./ROADMAP.md) sempre que alterar mecânicas, capítulos ou balanceamento.
