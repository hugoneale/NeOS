; apps/bridgestore.p: what the bridge to an online AI service keeps on the sealed drive (ai/bridge.p; roadmap 5.7), in
; /home/neo/Agents/bridge.bin: which service the user chose, their keys and the model names they typed. Read once when the
; desktop is up, written when Settings changed something. The copy made here on the way is wiped again.
static BRSB 1088
static BRSS 8

fn brst_wipe
  b = static BRSB
  for i 0 1088
    b[i] = 0
  end
endfn

fn brst_tick
  if gget(G_STAGE) != 2
    ret
  end
  if agx_have() == 0
    ret
  end
  g = static BRSS
  b = static BRSB
  s = slice b 0 1088
  if g.u64[0] == 0
    g.u64[0] = 1
    f = agst_file(AT_BRS_FILE, 0)
    if f != 0
      if afs_size(f) == 1088
        afs_read(f, 0, b, 1088)
        bridge_unpack(s)
        bridge_dirty()
        brst_wipe()
      end
    end
    ret
  end
  if bridge_dirty() != 0
    f = agst_file(AT_BRS_FILE, 1)
    if f != 0
      bridge_pack(s)
      afs_put(f, b, 1088)
      brst_wipe()
    end
  end
endfn
