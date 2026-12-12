#!/usr/bin/env python3
"""Build the public GitHub Pages site from docs/demo/index.html (TASK 014-D).

Only the showcase page and the files it actually references are copied (allow-list),
never the whole repository. Links to Markdown documents become links to the files on
GitHub. After building, the output is checked: allowed file types only, no hidden files,
no private or development material, no personal data or key patterns.

Usage: python3 -I scripts/build-pages.py --out _site
Exit code 0 = built and checked; 1 = a referenced file is missing or a check failed.
"""
import argparse
import os
import re
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PAGE = os.path.join(ROOT, 'docs', 'demo', 'index.html')
REPO_URL = 'https://github.com/JesuisJ/metro-pocket/blob/main/'
ALLOWED_EXT = {'.html', '.png', '.ttf', '.txt'}
EXTRA_FILES = [  # licence texts that must travel with the bundled fonts
    'design/assets/fonts/OFL-PixelifySans.txt',
    'design/assets/fonts/OFL-PressStart2P.txt',
]
FORBIDDEN_NAME = re.compile(r'(CAREER|\.env|\.git|secret|credential|token|\.log$|\.md$)', re.I)
FORBIDDEN_TEXT = [
    (re.compile(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'), 'e-mail address'),
    (re.compile(r'/Users/|/home/[a-z]|[A-Z]:\\\\Users'), 'local system path'),
    (re.compile(r'PRIM_API_KEY\s*=\s*\S|apikey\s*[:=]|Bearer\s+[A-Za-z0-9]', re.I), 'API key pattern'),
    (re.compile(r'CAREER_KIT', re.I), 'private career document'),
    (re.compile(r'file://'), 'file URL'),
]


def rewrite(html):
    """Make every reference relative to the site root, which mirrors repository paths."""
    # Markdown documents are not served by the site: point them to GitHub.
    def md(m):
        rel = os.path.normpath(os.path.join('docs/demo', m.group(2))).replace(os.sep, '/')
        return m.group(1) + REPO_URL + rel + '"'
    html = re.sub(r'(href=")((?:\.\./)+[^"#]+\.md)"', md, html)
    html = re.sub(r'(["\'(])\.\./\.\./', r'\1', html)     # ../../X -> X
    html = re.sub(r'(["\'(])\.\./', r'\1docs/', html)     # ../X    -> docs/X
    return html


def referenced_files(html):
    files = set(re.findall(r'["\'(]((?:apps|docs|design)/[A-Za-z0-9_./-]+\.(?:png|ttf))', html))
    states = re.findall(r'data-state="([A-Z_]+)"', html)
    for prefix, suffix in re.findall(r"'((?:apps|docs|design)/[A-Za-z0-9_./-]*)' \+ s \+ '([A-Za-z0-9_./-]*)'", html):
        for st in states:
            files.add(prefix + st + suffix)
    return sorted(files | set(EXTRA_FILES)), states


STRIP_CHUNKS = {b'tEXt', b'iTXt', b'zTXt', b'eXIf', b'tIME'}


def copy_png_without_metadata(src, dst):
    """Copy a PNG, dropping text/EXIF/time chunks. Image chunks are copied byte for byte."""
    data = open(src, 'rb').read()
    if data[:8] != b'\x89PNG\r\n\x1a\n':
        raise ValueError('not a PNG: ' + src)
    out, i = [data[:8]], 8
    while i < len(data):
        n = int.from_bytes(data[i:i + 4], 'big')
        kind = data[i + 4:i + 8]
        if kind not in STRIP_CHUNKS:
            out.append(data[i:i + 12 + n])
        i += 12 + n
    with open(dst, 'wb') as fh:
        fh.write(b''.join(out))


def check(out):
    problems = []
    for base, dirs, names in os.walk(out):
        for n in dirs + names:
            rel = os.path.relpath(os.path.join(base, n), out)
            if n.startswith('.'):
                problems.append('hidden file: ' + rel)
            if FORBIDDEN_NAME.search(n):
                problems.append('forbidden name: ' + rel)
        for n in names:
            rel = os.path.relpath(os.path.join(base, n), out)
            if os.path.splitext(n)[1].lower() not in ALLOWED_EXT:
                problems.append('file type not allowed: ' + rel)
            if n.endswith(('.html', '.txt')):
                text = open(os.path.join(base, n), encoding='utf-8').read()
                for rx, what in FORBIDDEN_TEXT:
                    # The OFL licence texts name the font authors' public contact; they must ship unchanged.
                    if what == 'e-mail address' and rel.replace(os.sep, '/') in EXTRA_FILES:
                        continue
                    if rx.search(text):
                        problems.append('%s in %s' % (what, rel))
            if n.endswith('.png'):
                data = open(os.path.join(base, n), 'rb').read()
                if data[:8] != b'\x89PNG\r\n\x1a\n':
                    problems.append('not a PNG file: ' + rel)
                for chunk in (b'tEXt', b'iTXt', b'zTXt', b'eXIf'):
                    if chunk in data:
                        problems.append('PNG metadata chunk %s in %s' % (chunk.decode(), rel))
                if re.search(rb'/Users/|/home/[a-z]|CAREER', data):
                    problems.append('local path or private name inside image: ' + rel)
    return problems


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', required=True)
    out = os.path.abspath(ap.parse_args().out)
    if os.path.commonpath([out, ROOT]) == ROOT and os.path.relpath(out, ROOT) in ('.', 'docs', 'apps', 'design'):
        sys.exit('refusing to write into a source folder')
    if os.path.exists(out):
        shutil.rmtree(out)
    os.makedirs(out)

    html = rewrite(open(PAGE, encoding='utf-8').read())
    files, states = referenced_files(html)
    if len(states) != 6:
        sys.exit('expected 6 Mochi states, found %d' % len(states))
    missing = [f for f in files if not os.path.isfile(os.path.join(ROOT, f))]
    if missing:
        print('MISSING referenced files:\n  ' + '\n  '.join(missing))
        return 1
    with open(os.path.join(out, 'index.html'), 'w', encoding='utf-8') as fh:
        fh.write(html)
    total = len(html.encode('utf-8'))
    for f in files:
        dst = os.path.join(out, f)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        if f.endswith('.png'):
            copy_png_without_metadata(os.path.join(ROOT, f), dst)
        else:
            shutil.copyfile(os.path.join(ROOT, f), dst)  # contents only, no file metadata
        total += os.path.getsize(dst)

    problems = check(out)
    for p in problems:
        print('FAIL ' + p)
    print('site: %s — %d files (index.html + %d assets), %.1f MB' % (os.path.relpath(out, ROOT) if out.startswith(ROOT) else out, len(files) + 1, len(files), total / 1e6))
    if problems:
        return 1
    print('PAGES BUILD: OK')
    return 0


if __name__ == '__main__':
    sys.exit(main())
