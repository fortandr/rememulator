# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
"""Builds one page of choices to pick from: pictures side by side, or sounds with a player each.

  approval_page.py stills <out.html> <label>=<png> [<label>=<png> ...]
  approval_page.py audio  <out.html> <label>=<wav> [<label>=<wav> ...]

The files are put inside the page, so it can be moved or sent as it is.
"""
import sys, base64, html, os
import machine  # letters of any language can be printed, on Windows too
KINDS = {'.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.gif': 'image/gif', '.wav': 'audio/wav', '.ogg': 'audio/ogg', '.mp3': 'audio/mpeg'}

def page(kind, items, title='Pick one'):
    cells = []
    for label, path in items:
        data = f'data:{KINDS.get(os.path.splitext(path)[1].lower(), "application/octet-stream")};base64,' + base64.b64encode(open(path, 'rb').read()).decode()
        show = f'<img src="{data}" alt="">' if kind == 'stills' else f'<audio controls src="{data}"></audio>'
        cells.append(f'<figure>{show}<figcaption>{html.escape(label)}</figcaption></figure>')
    return ('<!DOCTYPE html><html><head><meta charset="utf-8"><title>' + html.escape(title) + '</title><style>'
            'body{background:#16181c;color:#e8e8e8;font:16px system-ui,sans-serif;margin:24px}'
            'main{display:flex;flex-wrap:wrap;gap:24px;align-items:flex-start}figure{margin:0;flex:1 1 320px;max-width:100%}'
            'img{width:100%;image-rendering:pixelated;display:block}audio{width:100%}figcaption{margin-top:8px;font-weight:600}'
            '</style></head><body><h1>' + html.escape(title) + '</h1><main>' + ''.join(cells) + '</main></body></html>')

def main(a):
    if len(a) < 3 or a[0] not in ('stills', 'audio'): print(__doc__); return 1
    open(a[1], 'w', encoding='utf-8').write(page(a[0], [tuple(x.split('=', 1)) for x in a[2:]]))
    print('wrote', a[1]); return 0

if __name__ == '__main__': sys.exit(main(sys.argv[1:]))
