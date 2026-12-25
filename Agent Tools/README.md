# Agent Tools

Run with Python 3 from this directory. The scripts use the standard library. No installer is needed.

## Writer checks

`python odt_check.py report.odt` checks the ODT package, embedded image paths and manifest. To check pagination of English-labeled Use Case Description Form tables named UC-01, UC-02, etc., supply a fresh PDF exported from the same document. This requires `pdftotext`.

```sh
libreoffice -env:UserInstallation="file://$TMPDIR/writer-check" --headless --convert-to pdf --outdir "$TMPDIR" report.odt
python odt_check.py report.odt --pdf "$TMPDIR/report.pdf"
```

This checks that the title, ID and final field labels occur on the same page. Inspect page images for clipping or unreadable text separately.

## Editable Dia diagrams

`python dia_native_build.py diagram.json diagram.dia` creates one uncompressed native Dia document. The output must not already exist. Example input (coordinates in cm):

```json
{
  "code": "Example", "title": "Review", "width": 16, "height": 7,
  "shapes": [
    {"id":"a", "kind":"process", "x":1, "y":2, "w":5, "h":2, "text":"Read"},
    {"id":"b", "kind":"process", "x":10, "y":2, "w":5, "h":2, "text":"Review"}
  ],
  "lines": [{"id":"link", "xy":[6,3,10,3]}],
  "texts": [{"id":"label", "x":8, "y":2.6, "text":"Draft"}],
  "footer": "Optional footer"
}
```

Use unique IDs. `DiagramTitle` and `Footer` are reserved. Lines are positioned by endpoint, not glued to shapes. Check placement after moving objects. For a print export:

```sh
dia --nosplash --nonew --filter=cairo-svg --export="$TMPDIR/diagram.svg" diagram.dia &&
rsvg-convert -b white -w 3200 -o diagram.png "$TMPDIR/diagram.svg"
```
