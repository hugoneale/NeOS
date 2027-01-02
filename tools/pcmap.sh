#!/bin/sh
# Compile a P-Type source and take down where each part of the program comes from:  pcmap.sh PC in.p out.bin out.map
# The line goes last, so the lines of the source keep their numbers. An older P-Type that has no `lines`, or no `map`, gives the same
# program with less in the map, or none at all (then this ends with 1, and so it does when the source has an error).
for how in "map 3 lines" "map 3" ""; do
  if { cat "$2"; echo; echo "$how"; } | "$1" 3> "$4" > "$3" 2> "$3.err"; then
    rm -f "$3.err"
    [ -n "$how" ] || { rm -f "$4"; exit 1; }
    exit 0
  fi
done
cat "$3.err" >&2; head -c 600 "$3" >&2; rm -f "$3.err" "$3" "$4"
exit 2
