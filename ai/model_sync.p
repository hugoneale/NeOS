; ai/model_sync.p: the language model where there is no scheduler and no budget (the simulator, NeBoot alone, the agents' test
; program): a pass runs where it is asked for, as it always did. The full image has ai/model.p, which says what each call is for.
const MS_NONE 0
const MS_READY 1
const MS_REST 2
const MS_ASIDE 3
const MS_NOFIT 4
const MS_STOP 5
const MS_BAD 6
static MDLS 64

fn mdl_state -> i64
  d = static MDLS
  v = ld64 d 0
  ret v
endfn

fn mdl_usable -> i64
  v = call mdl_state
  ret v
endfn

fn mdl_init -> i64
  d = static MDLS
  ok = call lm_init
  st64 d 0 ok
  ret ok
endfn

fn mdl_reset
  call lm_reset
endfn

fn mdl_cancel
endfn

fn mdl_feed t:i64 want:i64 -> i64
  st = call mdl_state
  if eq st 0
    ret -2
  end
  r = call lm_feed t want
  ret r
endfn

fn mdl_was_cut -> i64
  ret 0
endfn

fn mdl_tick busy:i64
endfn

fn mdl_idle busy:i64
endfn

