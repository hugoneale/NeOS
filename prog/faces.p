; prog/faces.p: an agent's moving picture for a program of its own, 48 pixels: the desktop has the pictures (drawing entry 23)
fn agent_sprite i:i64 mood:i64 x:i64 y:i64
  pl_put(23 | ((clamp(i, 0, 4) | (clamp(mood, 0, 2) << 8)) << 32), x, y, 48, 0)
endfn
