# Writer, Sheets, Slides, PDF Reader and Fonts

Five apps in folders of their own (`pkg/writer`, `pkg/sheets`, `pkg/slides`, `pkg/pdf`, `pkg/fontbook`, numbers 96 to 100). Each is a
program outside the kernel. They share the typeface engine and nothing else.

## Typefaces: `type/tt.p`

The desktop's own fonts are pictures of letters at fixed sizes. A document needs any size, so these apps read TrueType files and draw the
outlines themselves: header tables, `cmap`, `glyf` with parts made of other glyphs, and exact coverage for every pixel. No hinting and no
kerning; no `.otf` outlines. Text is Windows-1252, 256 letters, so Greek, Cyrillic, Arabic and Asian scripts are not shown yet.

- `assets/fonts/doc` holds 12 faces: NeOS Sans, NeOS Serif and NeOS Mono, each regular, bold, italic and both. They have the widths of
  Arial, Times New Roman and Courier New, so a document from another computer keeps its line breaks. `tools/mkfonts.py` makes them from
  freely licensed faces; the licence is beside them. They are files in `/system/fonts`; the user's own go to `/home/neo/Fonts`.
- `tt_pick(family, style)` gives a face, and makes bold or italic up when the family has none. `tt_text`, `tt_width` and `tt_cut` draw and
  measure. Letters are drawn once, kept in the window's sheet and painted from there ([PROGRAMS.md](PROGRAMS.md)).

## Files

| App | Saves | Reads | Not kept |
|---|---|---|---|
| Writer | Rich Text (`.rtf`) | Rich Text from other programs: faces by likeness, sizes, styles, colours, alignment, lists, pictures (PNG and JPEG) | tables, pictures of other kinds |
| Sheets | `.csv`, formulas written as formulas | any `.csv` | the number format of a cell with a formula, column widths, charts |
| Slides | Markdown (`.md`), slides parted by `---`, notes in `<!-- notes: -->` | the same and plain Markdown | pictures |
| PDF Reader | a signed copy, `name-signed.pdf` | PDF up to 4 MB | |

Files and the app drawer hand `.rtf`, `.csv`, `.pdf` and `.ttf` to these apps (`opens` in `app.txt`, [APPS.md](APPS.md)). `.md` stays with the
Editor. An app that is handed a file while it holds unsaved work asks first.

## Numbers in Sheets

A P-Type program has no fractions of its own. A cell holds whole millionths, so 0.1 + 0.2 is exactly 0.3, and a result that no longer
fits says `#NUM!`. A sign in front binds tighter than a power, as in Excel: `=-2^2` is 4.

## The PDF reader

`pdf1_file.p` unpacks and finds objects, `pdf2_page.p` pages and fonts, `pdf3_draw.p` turns a page's instructions into a list of things to
draw, `pdf4_sign.p` writes the signature, `pdf5_ui.p` is the window.

- **Reads** tables of objects as text or as streams, object streams, files whose table is lost (it looks for the objects), Flate, ASCII85 and
  hexadecimal packing with PNG rows, fonts with one or two bytes a letter, their own tables to Unicode, forms inside pages.
- **Draws** words where the file puts them, squeezed or stretched to the width the file gives, in the nearest NeOS face; boxes, lines and
  filled shapes in grey, RGB and CMYK. **It does not** draw pictures (a grey box stands there), the file's own embedded letters, shading,
  patterns, transparency, or turned text, and a page that asks to be turned is shown as it lies. Clipping is ignored.
- **Signs** by adding to the end of the file: the page again with one more drawing, which is the name as outlines. Every byte of the original
  stays. It is the look of a signature. It proves nothing about who signed: there is no certificate in it.
- **Damage.** Everything in a file is held against its size before it is used. The tests change and cut 240 files at random; none may crash
  the reader or keep it busy.

## Tests

`tests/test_type.py` compares the engine's letters with FreeType's. `tests/test_pdf.py` runs the PDF reader's file side on Linux against
files from reportlab and LibreOffice (`tests/pdf`), with what `pdftotext` finds in them. `tests/test_office.py` drives all five in the
simulator through keys and clicks; a word behind it runs only the scripts whose name holds it (`tests/test_office.py Sheets`).
