"""LIMI — publie une nouvelle RÉVISION de l'asset des mains (pas de nouvel asset), l'insère,
le range dans ServerStorage/LIMIAssets et relance tools/setup_photo_assets.lua.
    python tools/upload_hands.py
"""
import json
import pathlib
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from studio_mcp import Studio  # noqa: E402

ASSET = "108871185817889"
GLB = str(pathlib.Path(__file__).resolve().parent.parent / "art" / "meshes" / "LIMI_HandsV5.glb")
st = Studio()
body = {"request": json.dumps({"assetId": ASSET, "assetType": "Model", "displayName": "LIMI_HandsV5"})}
r = st._text("open_cloud_invoke", {"endpoint": f"/assets/v1/assets/{ASSET}", "method": "PATCH", "scopes": ["asset:read", "asset:write"],
                                   "body": json.dumps(body), "files": [{"name": "fileContent", "path": GLB, "contentType": "model/gltf-binary"}]})
op = json.loads(r.split("\n", 2)[-1])["operationId"]
for _ in range(60):
    j = json.loads(st._text("open_cloud_invoke", {"endpoint": f"/assets/v1/operations/{op}", "method": "GET", "scopes": ["asset:read"]}).split("\n", 2)[-1])
    if j.get("done"):
        break
    time.sleep(5)
resp = j["response"]
print("révision", resp["revisionId"], resp["moderationResult"]["moderationState"], "op", op)
st.luau('local f = game.ServerStorage.LIMIAssets local o = f:FindFirstChild("LIMI_HandsV5") if o then o:Destroy() end '
        'local w = workspace:FindFirstChild("LIMI_HandsV5") if w then w:Destroy() end return 1')
print(st._text("insert_asset", {"assetId": ASSET, "assetType": "Model", "assetName": "LIMI_HandsV5", "parentPath": "game.Workspace"})[:120])
print(st.luau('local w = workspace:WaitForChild("LIMI_HandsV5", 10) w.Parent = game.ServerStorage.LIMIAssets return "rangé"'))
print(st.luau((pathlib.Path(__file__).resolve().parent / "setup_photo_assets.lua").read_text(encoding="utf-8")))
reg = pathlib.Path(__file__).resolve().parent.parent / "art" / "roblox_assets.json"
d = json.loads(reg.read_text(encoding="utf-8"))
d["meshes/LIMI_HandsV5.glb"].update({"revision": int(resp["revisionId"]), "operationId": op, "moderation": resp["moderationResult"]["moderationState"]})
reg.write_text(json.dumps(d, indent=1, ensure_ascii=False), encoding="utf-8")
