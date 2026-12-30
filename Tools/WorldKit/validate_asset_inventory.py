#!/usr/bin/env python3
"""Audit exported GLBs; structural validity is not an artistic quality certification."""
import glob, json, os, struct, sys
patterns = ("Assets/WorldKit/*.glb", "Assets/Characters/*_Original.glb")
paths = sorted({p for pattern in patterns for p in glob.glob(pattern)})
if not paths:
    raise SystemExit("ASSET_AUDIT_FAILED: no GLB files found")
rows, errors = [], []
for path in paths:
    try:
        data = open(path, "rb").read()
        if len(data) < 20: raise ValueError("short GLB")
        magic, version, declared = struct.unpack_from("<4sII", data, 0)
        if magic != b"glTF" or version != 2 or declared != len(data):
            raise ValueError("invalid GLB v2 header/length")
        json_len, json_type = struct.unpack_from("<II", data, 12)
        if json_type != 0x4E4F534A or 20 + json_len > len(data):
            raise ValueError("invalid JSON chunk")
        doc = json.loads(data[20:20+json_len].decode("utf-8").rstrip(" \\t\\r\\n"))
        meshes, materials = doc.get("meshes", []), doc.get("materials", [])
        if not meshes: raise ValueError("no meshes")
        triangles = 0
        for mesh in meshes:
            for primitive in mesh.get("primitives", []):
                if primitive.get("mode", 4) == 4 and "indices" in primitive:
                    triangles += doc["accessors"][primitive["indices"]].get("count", 0) // 3
        rows.append({"file":path,"bytes":len(data),"meshes":len(meshes),
          "nodes":len(doc.get("nodes",[])),"materials":len(materials),
          "images":len(doc.get("images",[])),"textures":len(doc.get("textures",[])),
          "indexed_triangles":triangles,"classification":"procedural_or_unverified_blockout",
          "handcrafted":False})
    except Exception as exc: errors.append(f"{path}: {exc}")
os.makedirs("build-reports", exist_ok=True)
report={"schema_version":1,"audit":"GLB structure only; not artistic certification",
 "asset_count":len(rows),"handcrafted_verified_count":0,
 "unverified_or_procedural_count":len(rows),"assets":rows,"errors":errors}
with open("build-reports/asset-audit.json","w",encoding="utf-8") as f:
    json.dump(report,f,indent=2)
print(f"ASSET_AUDIT assets={len(rows)} handcrafted_verified=0 errors={len(errors)}")
for r in rows: print("ASSET",r["file"],"triangles=",r["indexed_triangles"])
if errors:
    print("\\n".join(errors),file=sys.stderr)
    raise SystemExit(1)
