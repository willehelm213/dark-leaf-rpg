"""Empacota os scripts Luau de Dark Leaf em um arquivo .rbxlx pronto para abrir no Roblox Studio."""

import argparse
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).parent


def cdata(text: str) -> str:
    return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def read_src(rel_path: str) -> str:
    return (ROOT / rel_path).read_text(encoding="utf-8")


def script_item(class_name: str, name: str, source: str, referent: str, indent: int = 8) -> str:
    pad = " " * indent
    return (
        f'{pad}<Item class="{class_name}" referent="{referent}">\n'
        f"{pad}  <Properties>\n"
        f'{pad}    <string name="Name">{name}</string>\n'
        f'{pad}    <ProtectedString name="Source">{cdata(source)}</ProtectedString>\n'
        f"{pad}  </Properties>\n"
        f"{pad}</Item>"
    )


def generate_xml() -> str:
    config_src = read_src("src/shared/DarkLeafConfig.luau")
    world_src = read_src("src/server/WorldBuilder.luau")
    player_src = read_src("src/server/PlayerManager.luau")
    enemy_src = read_src("src/server/EnemyAI.luau")
    spell_src = read_src("src/server/SpellSystem.luau")
    server_src = read_src("src/server/DarkLeafServer.server.luau")
    client_src = read_src("src/client/DarkLeafClient.client.luau")

    xml_content = f"""<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
  <External>null</External>
  <External>nil</External>
  <Item class="Workspace" referent="RBX_WORKSPACE">
    <Properties>
      <string name="Name">Workspace</string>
      <bool name="FilteringEnabled">true</bool>
    </Properties>
    <Item class="Camera" referent="RBX_CAMERA">
      <Properties>
        <string name="Name">Camera</string>
        <CoordinateFrame name="CFrame">
          <X>0</X>
          <Y>14</Y>
          <Z>38</Z>
          <R00>1</R00>
          <R01>0</R01>
          <R02>0</R02>
          <R10>0</R10>
          <R11>0.985</R11>
          <R12>0.173</R12>
          <R20>0</R20>
          <R21>-0.173</R21>
          <R22>0.985</R22>
        </CoordinateFrame>
      </Properties>
    </Item>
    <Item class="Folder" referent="RBX_PREVIEW">
      <Properties>
        <string name="Name">EditModePreview</string>
      </Properties>
      <Item class="Part" referent="RBX_PREVIEW_FLOOR">
        <Properties>
          <string name="Name">PreviewGround</string>
          <bool name="Anchored">true</bool>
          <Vector3 name="Size">
            <X>120</X>
            <Y>2</Y>
            <Z>120</Z>
          </Vector3>
          <CoordinateFrame name="CFrame">
            <X>0</X>
            <Y>-1</Y>
            <Z>0</Z>
            <R00>1</R00><R01>0</R01><R02>0</R02>
            <R10>0</R10><R11>1</R11><R12>0</R12>
            <R20>0</R20><R21>0</R21><R22>1</R22>
          </CoordinateFrame>
          <Color3uint8 name="Color3uint8">4283074626</Color3uint8>
        </Properties>
      </Item>
      <Item class="Part" referent="RBX_PREVIEW_BOARD">
        <Properties>
          <string name="Name">WelcomeBoard</string>
          <bool name="Anchored">true</bool>
          <Vector3 name="Size">
            <X>28</X>
            <Y>12</Y>
            <Z>1.5</Z>
          </Vector3>
          <CoordinateFrame name="CFrame">
            <X>0</X>
            <Y>10</Y>
            <Z>0</Z>
            <R00>1</R00><R01>0</R01><R02>0</R02>
            <R10>0</R10><R11>1</R11><R12>0</R12>
            <R20>0</R20><R21>0</R21><R22>1</R22>
          </CoordinateFrame>
          <Color3uint8 name="Color3uint8">4279505948</Color3uint8>
        </Properties>
        <Item class="SurfaceGui" referent="RBX_PREVIEW_SGUI">
          <Properties>
            <string name="Name">WelcomeGui</string>
            <token name="Face">5</token>
          </Properties>
          <Item class="TextLabel" referent="RBX_PREVIEW_TEXT">
            <Properties>
              <string name="Name">Title</string>
              <UDim2 name="Size">
                <XS>1</XS><XO>0</XO>
                <YS>1</YS><YO>0</YO>
              </UDim2>
              <float name="BackgroundTransparency">1</float>
              <string name="Text">DARK LEAF — REINO DE CLOVER&#10;&#10;Aperte F5 (ou clique em Play) para gerar o Reino de Clover e jogar!</string>
              <bool name="TextScaled">true</bool>
              <Color3 name="TextColor3">
                <R>1</R><G>0.84</G><B>0.28</B>
              </Color3>
            </Properties>
          </Item>
        </Item>
      </Item>
    </Item>
  </Item>
  <Item class="Lighting" referent="RBX_LIGHTING">
    <Properties>
      <string name="Name">Lighting</string>
      <float name="ClockTime">16.8</float>
      <float name="Brightness">2.3</float>
      <bool name="GlobalShadows">true</bool>
    </Properties>
  </Item>
  <Item class="ReplicatedStorage" referent="RBX_REPSTORAGE">
    <Properties>
      <string name="Name">ReplicatedStorage</string>
    </Properties>
    <Item class="Folder" referent="RBX_SHARED">
      <Properties>
        <string name="Name">DarkLeafShared</string>
      </Properties>
{script_item("ModuleScript", "DarkLeafConfig", config_src, "RBX_CFG")}
    </Item>
  </Item>
  <Item class="ServerScriptService" referent="RBX_SSS">
    <Properties>
      <string name="Name">ServerScriptService</string>
    </Properties>
    <Item class="Folder" referent="RBX_SERVER_FOLDER">
      <Properties>
        <string name="Name">DarkLeafServer</string>
      </Properties>
{script_item("ModuleScript", "WorldBuilder", world_src, "RBX_WORLD")}
{script_item("ModuleScript", "PlayerManager", player_src, "RBX_PLAYER")}
{script_item("ModuleScript", "EnemyAI", enemy_src, "RBX_ENEMY")}
{script_item("ModuleScript", "SpellSystem", spell_src, "RBX_SPELLS")}
{script_item("Script", "DarkLeafServer", server_src, "RBX_SERVERMAIN")}
    </Item>
  </Item>
  <Item class="StarterPlayer" referent="RBX_STARTERPLAYER">
    <Properties>
      <string name="Name">StarterPlayer</string>
    </Properties>
    <Item class="StarterPlayerScripts" referent="RBX_SPS">
      <Properties>
        <string name="Name">StarterPlayerScripts</string>
      </Properties>
      <Item class="Folder" referent="RBX_CLIENT_FOLDER">
        <Properties>
          <string name="Name">DarkLeafClient</string>
        </Properties>
{script_item("LocalScript", "DarkLeafClient", client_src, "RBX_CLIENTMAIN", 10)}
      </Item>
    </Item>
  </Item>
</roblox>
"""
    ET.fromstring(xml_content)
    return xml_content


def build(output_path: Path | None = None, check_only: bool = False) -> Path | None:
    xml_content = generate_xml()
    if check_only:
        print(f"XML .rbxlx validado em memoria com sucesso ({len(xml_content)} chars).")
        return None
    out_path = output_path or (ROOT / "DarkLeaf.rbxlx")
    out_path.write_text(xml_content, encoding="utf-8")
    print(f"Arquivo .rbxlx gerado com sucesso: {out_path} ({out_path.stat().st_size} bytes)")
    return out_path


def main() -> None:
    parser = argparse.ArgumentParser(description="Empacotador XML standalone do Dark Leaf RPG.")
    parser.add_argument(
        "--output",
        "-o",
        type=Path,
        default=None,
        help="Caminho de saida opcional para o .rbxlx (padrao: DarkLeaf.rbxlx).",
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="Apenas valida a montagem XML em memoria sem gravar em disco.",
    )
    args = parser.parse_args()
    build(output_path=args.output, check_only=args.check)


if __name__ == "__main__":
    main()
