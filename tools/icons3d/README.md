# The 3D icons

The pastel 3D pictures on NeOS's tiles are rendered in Blender (Cycles) by these scripts.

    pip install bpy
    python3 tools/icons3d/render.py all 512 128 build/icons3d      # every icon, 512 px, 128 samples
    python3 tools/icons3d/render.py apps/files,system/lock 512 128 build/icons3d

`lib.py` holds the lights, the camera and the shape helpers, `icons.py` and `icons2.py` the icons themselves.
A picture NeOS draws is kept at 128 px in `assets/src/icons3d/NN-name.png`, where NN is its glyph number in `shell/icons.p`;
`tools/mkassets.py` scales it to the tile sizes and puts it into the asset pack.
