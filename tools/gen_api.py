"""Writes docs/API.md: every public function with the comment above it in the source. Run after changing a comment or a function."""
import re
from pathlib import Path
R = Path(__file__).resolve().parent.parent
S = R / 'source/GMPasskeys_gml/scripts'
src = '\n'.join((S / n / (n + '.gml')).read_text(encoding='utf-8') for n in ('GMPasskeys_use',))
out = ['# Every function', '', 'Written from the comments in the source by `tools/gen_api.py`. `name = value` is what you get when you leave that argument out.',
       'The [guide](GUIDE.md) shows how they work together.', '',
       'A wrong call never stops the game. The callback gets `error` and `message`; the guide has the list of errors.', '']
note, count, title = [], 0, ''
names = {'what this device can do': 'What this device can do', 'passkeys': 'Passkeys', 'the pretend device': 'The pretend device'}
for line in src.split('\n'):
    m = re.match(r'// -{20,} (.*)', line)
    if m:
        if m[1] in names: out += ['## ' + names[m[1]], '']
        continue
    if line.startswith('///'):
        note.append(line[3:].strip()); continue
    m = re.match(r'function (passkeys_\w+)\((.*?)\)( constructor)? \{', line)
    if m:
        desc, rows, ret = [], [], ''
        for n in note:
            p = re.match(r'@param \{(.*?)\} (\[?)(\w+)\]?\s*(.*)', n)
            if n.startswith('@desc'): desc.append(n[6:])
            elif p:
                if p[4]: rows.append('- `%s`: %s' % (p[3], p[4]))
            elif n.startswith('@returns'):
                q = re.match(r'@returns \{(.*?)\}\s*(.*)', n); ret = 'Returns `%s`%s' % (q[1].replace('Struct.', ''), ': ' + q[2] if q[2] else '')
            elif not n.startswith('@'): desc.append(n)
        if not desc: raise SystemExit('no comment: ' + m[1])
        args = re.sub(r'\b_(\w)', r'\1', m[2])
        out += ['### `%s(%s)`' % (m[1], args), '', ' '.join(desc), ''] + (rows + [''] if rows else []) + ([ret, ''] if ret else [])
        count += 1
    if line.strip(): note = []
(R / 'docs/API.md').write_text('\n'.join(out), encoding='utf-8', newline='\n')
print(count, 'functions')
