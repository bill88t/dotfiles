"""Check a Writer package and, optionally, a matching pdftotext-readable export."""

import argparse
import re
import subprocess
import xml.etree.ElementTree as ET
from pathlib import Path
from urllib.parse import unquote
from zipfile import ZipFile, ZIP_STORED


def check(ok, message):
    if not ok:
        raise SystemExit(message)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('odt', type=Path)
    parser.add_argument('--pdf', type=Path, help='Fresh PDF export for pagination checks')
    args = parser.parse_args()
    with ZipFile(args.odt) as package:
        check(package.testzip() is None, 'Invalid ZIP checksum')
        first = package.infolist()[0]
        check(first.filename == 'mimetype' and first.compress_type == ZIP_STORED, 'Bad mimetype entry')
        check(package.read('mimetype') == b'application/vnd.oasis.opendocument.text', 'Not an ODT')
        body = ET.fromstring(package.read('content.xml'))
        styles = ET.fromstring(package.read('styles.xml'))
        manifest = ET.fromstring(package.read('META-INF/manifest.xml'))
        paths = {v for node in manifest for k, v in node.items() if k.endswith('}full-path')}
        images = [unquote(v).removeprefix('./') for root in (body, styles)
                  for node in root.findall('.//{*}image') for k, v in node.items() if k.endswith('}href')]
        for path in images:
            check(path in paths and path in package.namelist(), f'Missing or linked image: {path}')
        tables = body.findall('.//{*}table')
        names = [v for node in tables for k, v in node.items() if k.endswith('}name')]
        forms = [n for n in names if re.fullmatch(r'UC-?\d+', n)]
        check(len(set(forms)) == len(forms), 'Duplicate form ID')
        print(f'{len(images)} image references, {len(tables)} tables, {len(forms)} UC forms')
    if not args.pdf:
        return
    check(args.pdf.stat().st_mtime >= args.odt.stat().st_mtime, 'PDF predates ODT; export again')
    text = subprocess.check_output(['pdftotext', '-layout', str(args.pdf.resolve()), '-']).decode()
    pages = text.removesuffix('\f').split('\f')
    for name in forms:
        matches = [i for i, page in enumerate(pages, 1) if re.search(r'\bID:\s*' + re.escape(name) + r'\b', page)]
        check(len(matches) == 1, f'{name}: missing or duplicate form in PDF')
        page = pages[matches[0] - 1]
        check(all(s in page for s in ('Use Case Description Form', 'Outputs:', 'Destination:')), f'{name}: split or incomplete form on page {matches[0]}')
    print(f'{len(pages)} pages; form pagination OK' if forms else f'{len(pages)} pages')


if __name__ == '__main__':
    main()
