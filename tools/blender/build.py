"""Build ROAMSA models:  python tools/blender/build.py [people buildings props vehicles ground rally]
`far` builds only the light versions of the buildings, `settings` only writes import settings."""
import importlib, pathlib, sys
here = pathlib.Path(__file__).resolve().parent; sys.path.insert(0, str(here))
out = here.parent.parent / "game" / "assets" / "models"; out.mkdir(parents=True, exist_ok=True)


def import_settings():
    """Tell Godot to use the shared city material on every world model."""
    for glb in out.glob("*.glb"):
        f = glb.with_suffix(".glb.import")
        if glb.name == "people.glb" or f.exists(): continue
        f.write_text('[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n[deps]\n\nsource_file="res://assets/models/%s"\n\n[params]\n\n'
                     'meshes/ensure_tangents=false\n_subresources={\n"materials": {\n"paint": {\n"use_external/enabled": true,\n"use_external/path": "res://world/world_material.tres"\n}\n}\n}\n' % glb.name)


groups = sys.argv[1:] or ["people", "buildings", "props", "vehicles", "ground", "rally"]
for g in groups:
    if g == "settings": continue
    if g == "far": importlib.import_module("buildings").build_far(out); continue
    importlib.import_module(g).build(out)
import_settings()
