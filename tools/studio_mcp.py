"""LIMI — pilotage de Roblox Studio via le serveur MCP officiel (StudioMCP.exe).

Utilisé pendant Gate 01 pour synchroniser src/LIMIBuild dans Studio, lancer la
génération et produire les captures de référence. Ne dépend pas de Rojo.

    python tools/studio_mcp.py sync            # pousse src/LIMIBuild -> ServerStorage.LIMIBuild
    python tools/studio_mcp.py build           # sync + require(Build).Run()
    python tools/studio_mcp.py luau file.lua   # exécute un fichier Luau (mode Edit)
    python tools/studio_mcp.py capture out_dir [Cam_REF01 ...]
                                               # captures depuis Room01/Markers

Prérequis : Roblox Studio ouvert sur la place, serveur MCP activé dans les
réglages de l'Assistant. Le lanceur %LOCALAPPDATA%/Roblox/mcp.bat est utilisé.
"""
import base64
import json
import os
import pathlib
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "src" / "LIMIBuild"
LAUNCHER = pathlib.Path(os.environ.get("LOCALAPPDATA", "")) / "Roblox" / "mcp.bat"


class Studio:
    def __init__(self):
        self.p = subprocess.Popen(
            ["cmd.exe", "/c", str(LAUNCHER)],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
            cwd=str(LAUNCHER.parent),
        )
        self.i = 0
        self._req("initialize", {"protocolVersion": "2024-11-05", "capabilities": {},
                                 "clientInfo": {"name": "limi-tools", "version": "1"}})
        self._send({"jsonrpc": "2.0", "method": "notifications/initialized"})
        self.sid = None
        for _ in range(20):
            studios = json.loads(self._text("list_roblox_studios", {}) or "{}").get("studios", [])
            if studios:
                self.sid = studios[0]["id"]
                break
            time.sleep(1)
        if not self.sid:
            raise SystemExit("Aucun Studio connecté au MCP.")

    def _send(self, m):
        self.p.stdin.write((json.dumps(m) + "\n").encode())
        self.p.stdin.flush()

    def _req(self, method, params):
        self.i += 1
        self._send({"jsonrpc": "2.0", "id": self.i, "method": method, "params": params})
        while True:
            line = self.p.stdout.readline()
            if not line:
                raise SystemExit("MCP fermé.")
            r = json.loads(line)
            if r.get("id") == self.i:
                return r

    def call(self, name, args):
        if self.sid:
            args = {"studio_id": self.sid, **args}
        return self._req("tools/call", {"name": name, "arguments": args}).get("result", {})

    def _text(self, name, args):
        return "\n".join(c.get("text", "") for c in self.call(name, args).get("content", []))

    def luau(self, code):
        return self._text("execute_luau", {"datamodel_type": "Edit", "code": code})

    def capture(self, out, cam, look):
        res = self.call("screen_capture", {"capture_id": "limi", "camera_position": cam,
                                           "look_at_position": look})
        for c in res.get("content", []):
            if c.get("type") == "image":
                pathlib.Path(out).write_bytes(base64.b64decode(c["data"]))
                return True
        return False


def lua_str(s):
    # chaîne longue Luau avec un niveau d'= absent du source
    eq = "="
    while f"]{eq}]" in s:
        eq += "="
    return f"[{eq}[{s}]{eq}]"


def sync(st):
    lines = ['local SS = game:GetService("ServerStorage")',
             'local f = SS:FindFirstChild("LIMIBuild") or Instance.new("Folder")',
             'f.Name = "LIMIBuild"; f.Parent = SS']
    for path in sorted(SRC.glob("*.lua")):
        name = path.stem
        lines.append(f'do local m = f:FindFirstChild("{name}") if m then m:Destroy() end '
                     f'm = Instance.new("ModuleScript"); m.Name = "{name}"; '
                     f'm.Source = {lua_str(path.read_text(encoding="utf-8"))}; m.Parent = f end')
    lines.append('return "sync ok: " .. #f:GetChildren() .. " modules"')
    return st.luau("\n".join(lines))


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "build"
    st = Studio()
    if cmd in ("sync", "build"):
        print(sync(st))
    if cmd == "build":
        print(st.luau('return require(game.ServerStorage.LIMIBuild.Build).Run()'))
    elif cmd == "luau":
        print(st.luau(pathlib.Path(sys.argv[2]).read_text(encoding="utf-8")))
    elif cmd == "capture":
        out = pathlib.Path(sys.argv[2])
        out.mkdir(parents=True, exist_ok=True)
        names = sys.argv[3:]
        data = json.loads(st.luau(
            'local r = {} for _, m in workspace.Environment.Room01.Markers:GetChildren() do '
            'local p, l = m.Position, m:GetAttribute("LookAt") '
            'r[m.Name] = {p.X, p.Y, p.Z, l.X, l.Y, l.Z} end '
            'return game:GetService("HttpService"):JSONEncode(r)'))
        for name, v in sorted(data.items()):
            if names and name not in names:
                continue
            ok = st.capture(str(out / f"{name}.png"), v[:3], v[3:])
            print(name, "ok" if ok else "ÉCHEC")


if __name__ == "__main__":
    main()
