# The 3D icons

The pastel 3D pictures on NeOS's tiles are rendered in Blender (Cycles) by these scripts.

    pip install bpy
    python3 tools/icons3d/render.py all 512 128 build/icons3d      # every icon, 512 px, 128 samples
    python3 tools/icons3d/render.py apps/files,system/lock 512 128 build/icons3d

`lib.py` holds the lights, the camera and the shape helpers, `icons.py`, `icons2.py` and `icons3.py` the icons themselves. `icons3.py` has the
apps in folders (`pkg/`) with their glyph numbers; render them as `more/NAME`.
A picture NeOS draws is kept at 128 px in `assets/src/icons3d/NN-name.png`, where NN is its glyph number in `shell/icons.p`;
`tools/mkassets.py` scales it to the tile sizes and puts it into the asset pack.

`animall.py` renders the moving frames (pointer over, then the active loop) and `agents.py` the agent characters:

    HF=4,7 AF=0,3,6,9 python3 tools/icons3d/animall.py build/anim 136 48 apps/files,apps/settings
    python3 tools/icons3d/agents.py build/agents 192 64

The frames NeOS draws are kept as strips in `assets/src/icons3d/anim/` (six frames at 68 px) and `assets/src/agents/` (four at 48 px).
