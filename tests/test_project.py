"""Suite automatizada de testes de arquitetura, dados canonicos e seguranca do Dark Leaf RPG."""

import json
from pathlib import Path
import re
import tempfile
import unittest
import xml.etree.ElementTree as ET

import build_rbxlx

ROOT = Path(__file__).resolve().parent.parent

EXPECTED_LUAU_FILES = [
    "src/shared/DarkLeafConfig.luau",
    "src/server/DarkLeafServer.server.luau",
    "src/server/WorldBuilder.luau",
    "src/server/PlayerManager.luau",
    "src/server/EnemyAI.luau",
    "src/server/SpellSystem.luau",
    "src/client/DarkLeafClient.client.luau",
]


def extract_string_array(luau_source: str, field_name: str) -> list[str]:
    pattern = rf"DarkLeafConfig\.{re.escape(field_name)}\s*=\s*\{{(.*?)\}}"
    match = re.search(pattern, luau_source, re.DOTALL)
    if not match:
        return []
    return re.findall(r'"([^"]+)"', match.group(1))


def extract_top_level_table_keys(luau_source: str, table_name: str) -> set[str]:
    start_match = re.search(rf"DarkLeafConfig\.{re.escape(table_name)}\s*=\s*\{{", luau_source)
    if not start_match:
        return set()
    idx = start_match.end()
    depth = 1
    keys: set[str] = set()
    lines = luau_source[idx:].splitlines()
    for line in lines:
        stripped = line.split("--")[0]
        if depth == 1:
            key_match = re.match(r"^\t([A-Za-z0-9_]+)\s*=\s*[\{\"]", line)
            if key_match:
                keys.add(key_match.group(1))
        depth += stripped.count("{") - stripped.count("}")
        if depth <= 0:
            break
    return keys


class DarkLeafProjectTests(unittest.TestCase):
    def test_rojo_project_manifest(self) -> None:
        manifest_path = ROOT / "default.project.json"
        self.assertTrue(manifest_path.is_file(), "default.project.json deve existir")
        data = json.loads(manifest_path.read_text(encoding="utf-8"))
        self.assertEqual(data.get("name"), "DarkLeafRPG")

        tree = data.get("tree", {})
        self.assertEqual(tree.get("$className"), "DataModel")

        paths = [
            tree["ReplicatedStorage"]["DarkLeafShared"]["$path"],
            tree["ServerScriptService"]["DarkLeafServer"]["$path"],
            tree["StarterPlayer"]["StarterPlayerScripts"]["DarkLeafClient"]["$path"],
        ]
        self.assertEqual(paths, ["src/shared", "src/server", "src/client"])
        for rel in paths:
            self.assertTrue((ROOT / rel).is_dir(), f"Diretorio Rojo ausente: {rel}")

    def test_strict_luau_and_security_guardrails(self) -> None:
        forbidden_patterns = [
            (r"(?<![.\w])loadstring\s*\(", "Uso proibido de loadstring()"),
            (r"(?<![.\w])getfenv\s*\(", "Uso proibido de getfenv()"),
            (r"(?<![.\w])setfenv\s*\(", "Uso proibido de setfenv()"),
            (r"\.ROBLOSECURITY", "Cookie .ROBLOSECURITY detectado"),
            (r"https://(?:ptb\.|canary\.)?discord(?:app)?\.com/api/webhooks/\d+", "Discord Webhook exposto"),
        ]

        for rel in EXPECTED_LUAU_FILES:
            path = ROOT / rel
            self.assertTrue(path.is_file(), f"Script Luau obrigatorio ausente: {rel}")
            raw_bytes = path.read_bytes()
            self.assertFalse(raw_bytes.startswith(b"\xef\xbb\xbf"), f"BOM UTF-8 indesejado em {rel}")

            text = raw_bytes.decode("utf-8")
            first_line = text.splitlines()[0].strip() if text.splitlines() else ""
            self.assertEqual(first_line, "--!strict", f"{rel} deve iniciar com --!strict")

            for pattern, message in forbidden_patterns:
                self.assertIsNone(re.search(pattern, text), f"{message} em {rel}")

    def test_cross_module_config_references(self) -> None:
        cfg_text = (ROOT / "src/shared/DarkLeafConfig.luau").read_text(encoding="utf-8")
        exported_keys = set(re.findall(r"DarkLeafConfig\.([A-Za-z0-9_]+)", cfg_text))
        self.assertGreaterEqual(len(exported_keys), 20)

        for rel in EXPECTED_LUAU_FILES:
            if rel.endswith("DarkLeafConfig.luau"):
                continue
            txt = (ROOT / rel).read_text(encoding="utf-8")
            referenced = set(re.findall(r"\bConfig\.([A-Za-z0-9_]+)", txt))
            missing = sorted(referenced - exported_keys)
            self.assertEqual(missing, [], f"Chaves Config.* inexistentes referenciadas em {rel}: {missing}")

    def test_canonical_config_and_world_integrity(self) -> None:
        cfg = (ROOT / "src/shared/DarkLeafConfig.luau").read_text(encoding="utf-8")
        world = (ROOT / "src/server/WorldBuilder.luau").read_text(encoding="utf-8")

        grimoire_order = extract_string_array(cfg, "GrimoireOrder")
        grimoires = extract_top_level_table_keys(cfg, "Grimoires")
        self.assertEqual(len(grimoire_order), 7, "Devem existir 7 Grimorios canonicos")
        self.assertEqual(set(grimoire_order), grimoires)

        style_order = extract_string_array(cfg, "FightingStyleOrder")
        styles = extract_top_level_table_keys(cfg, "FightingStyles")
        self.assertEqual(set(style_order), styles)

        sword_order = extract_string_array(cfg, "SwordOrder")
        swords = extract_top_level_table_keys(cfg, "Swords")
        sword_assets = extract_top_level_table_keys(cfg, "SwordAssetMap")
        self.assertEqual(len(sword_order), 7)
        self.assertEqual(set(sword_order), swords)
        self.assertEqual(set(sword_order), sword_assets)

        acc_order = extract_string_array(cfg, "AccessoryOrder")
        accessories = extract_top_level_table_keys(cfg, "Accessories")
        self.assertEqual(set(acc_order), accessories)

        chapters = [int(n) for n in re.findall(r"\bChapter\s*=\s*(\d+)", cfg)]
        self.assertEqual(chapters, [1, 2, 3, 4, 5, 6, 7, 8], "Modo Historia deve conter os capitulos 1..8 em ordem")

        enemies = extract_top_level_table_keys(cfg, "Enemies")
        self.assertGreaterEqual(len(enemies), 14)

        quest_targets = set(re.findall(r'\bTargetEnemy\s*=\s*"([^"]+)"', cfg))
        self.assertTrue(quest_targets.issubset(enemies), f"TargetEnemy invalido em Quests: {quest_targets - enemies}")

        spawns_block = re.search(r"local ENEMY_SPAWNS.*?=\s*\{(.*?)\n\}", world, re.DOTALL)
        self.assertIsNotNone(spawns_block, "Tabela ENEMY_SPAWNS deve existir em WorldBuilder.luau")
        spawn_keys = set(re.findall(r"^\t([A-Za-z0-9_]+)\s*=\s*\{", spawns_block.group(1), re.MULTILINE))
        self.assertTrue(spawn_keys.issubset(enemies), f"Spawn de inimigo sem definicao em Config.Enemies: {spawn_keys - enemies}")

        bad_asset_ids = [
            uri for uri in re.findall(r"rbxassetid://[^\s\"']+", cfg) if not re.fullmatch(r"rbxassetid://\d+", uri)
        ]
        self.assertEqual(bad_asset_ids, [], f"URIs rbxassetid malformadas: {bad_asset_ids}")

    def test_rbxlx_builder_and_place_xml(self) -> None:
        with tempfile.TemporaryDirectory() as tmp_dir:
            out_file = Path(tmp_dir) / "DarkLeaf_ci.rbxlx"
            build_rbxlx.build(output_path=out_file, check_only=False)
            self.assertTrue(out_file.is_file())

            root = ET.parse(out_file).getroot()
            self.assertEqual(root.tag, "roblox")
            embedded = {
                next(s.text for s in item.find("Properties").findall("string") if s.attrib.get("name") == "Name")
                for item in root.findall(".//Item")
                if item.attrib.get("class") in ("Script", "LocalScript", "ModuleScript")
            }
            self.assertEqual(
                embedded,
                {
                    "DarkLeafConfig",
                    "WorldBuilder",
                    "PlayerManager",
                    "EnemyAI",
                    "SpellSystem",
                    "DarkLeafServer",
                    "DarkLeafClient",
                },
            )

        place_path = ROOT / "DarkLeaf.rbxlx"
        self.assertTrue(place_path.is_file(), "DarkLeaf.rbxlx deve existir na raiz")
        top_classes = set()
        with place_path.open("rb") as fh:
            for _, elem in ET.iterparse(fh, events=("start",)):
                if elem.tag == "Item" and "class" in elem.attrib:
                    top_classes.add(elem.attrib["class"])
                elem.clear()
        for expected_service in ("Workspace", "ReplicatedStorage", "ServerScriptService", "StarterPlayer"):
            self.assertIn(expected_service, top_classes)


if __name__ == "__main__":
    unittest.main()
