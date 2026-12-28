#!/usr/bin/env python3
"""Generate shared 4K PBR detail tiles for Dhaka Velocity Blender materials.

Run inside Blender's Python. These are high-resolution procedural detail maps,
not hand-painted bespoke hero textures. They are intended to layer over each
asset's authored base colour and must be UV-reviewed before production approval.
"""
import os, math, zlib
import bpy
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "Assets", "PBR4K")
os.makedirs(OUT, exist_ok=True)
SIZE = int(os.environ.get("DHV_PBR_SIZE", "4096"))
SEED = 281226
rng = np.random.default_rng(SEED)
y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
u = x * (2.0 * math.pi / SIZE)
v = y * (2.0 * math.pi / SIZE)
broad = np.sin(3*u + .71) * np.sin(4*v + 1.13)
medium = np.sin(17*u + 2*v) * np.sin(13*v - u)
fine = rng.normal(0.0, 1.0, (SIZE, SIZE)).astype(np.float32)
grain = np.clip(.985 + .006*broad + .004*medium + .003*fine, 0.0, 1.0)
rough = np.clip(.58 + .12*broad + .055*medium + .035*fine, .04, .98)
nx = -.035*np.cos(11*u)*np.sin(9*v) - .012*np.cos(31*u)*np.sin(27*v)
ny = .035*np.sin(11*u)*np.cos(9*v) + .012*np.sin(31*u)*np.cos(27*v)
length = np.sqrt(nx*nx + ny*ny + 1.0)
normal = np.stack((.5 + nx/length*.5, .5 + ny/length*.5,
                   .5 + 1.0/length*.5), axis=-1).astype(np.float32)

def write_map(name, rgba, non_color=False):
    image = bpy.data.images.new(name, width=SIZE, height=SIZE, alpha=False, float_buffer=False)
    image.pixels.foreach_set(np.asarray(rgba, dtype=np.float32).reshape(-1))
    if non_color:
        image.colorspace_settings.name = "Non-Color"
    image.filepath_raw = os.path.join(OUT, name + ".png")
    image.file_format = "PNG"
    image.save()
    image.pack()
    print("DHV_4K_MAP_READY", name, SIZE, "x", SIZE, image.filepath_raw)

write_map("DHV_4K_AlbedoDetail", np.dstack((grain, grain, grain, np.ones_like(grain))))
write_map("DHV_4K_Roughness", np.dstack((rough, rough, rough, np.ones_like(rough))), True)
write_map("DHV_4K_Normal", np.dstack((normal, np.ones((SIZE, SIZE), dtype=np.float32))), True)
print("DHV_4K_PBR_LIBRARY_COMPLETE", SIZE, "maps=3")
