#!/bin/sh
# The PDF reader's file side as a Linux program (build/pdf-host), for tests/test_pdf.py: the same source as in the app.
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
mkdir -p build/pdf
# the little of apps/line.p that the engine uses, and the engine
{ sed -n "/^fn u8_in /,/^fn u8_on /p" apps/line.p | sed "\$d"; cat type/tt.p pkg/pdf/pdf1_file.p pkg/pdf/pdf2_page.p pkg/pdf/pdf3_draw.p pkg/pdf/pdf4_sign.p tests/pdf_host.p; } > build/pdf/all.p
python3 "$PL/bin/p" op build/pdf/all.p -o build/pdf/core.p
python3 tools/mark_os.py build/pdf/core.p build/pdf/os.p
"$PC" < build/pdf/os.p > build/pdf-host || { echo "build_pdfhost: pc failed:" >&2; head -c 300 build/pdf-host >&2; exit 1; }
chmod +x build/pdf-host
echo "built build/pdf-host ($(wc -c < build/pdf-host) bytes)"
