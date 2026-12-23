#!/usr/bin/env python3
"""check_replays.py [--record name...]: replays every script named in scripts/expected.txt with no window and compares
frames, hash and changed tiles. With --record, writes a new expected line for the named scripts only.
A run that prints an ERROR, falls out of step or gives no result fails. Each run is stopped after LIMIT seconds (an
environment variable; 300 if not given). Deletes nothing. Exit status 1 if anything failed."""
import os, re, subprocess, sys
from pathlib import Path
PACK = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(PACK.parent.parent / 'kit/tools'))
import machine
EXPECTED = PACK / 'scripts/expected.txt'; LIMIT = float(os.environ.get('LIMIT', 300))

def run(name, options):
    """(frames, hash, changed tiles), or None with the reason printed."""
    fail = lambda why: print(f'  FAILED {name}: {why}')
    p = subprocess.Popen([machine.need('godot'), '--headless', '--path', str(PACK), '--', '--rom', machine.read_path(PACK / 'rom-path.local'),
        '--script', str(PACK / f'scripts/{name}.txt'), *options.split()], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding='utf-8', errors='replace')
    try: out = p.communicate(timeout=LIMIT)[0]
    except subprocess.TimeoutExpired:
        if machine.WINDOWS: subprocess.run(['taskkill', '/T', '/F', '/PID', str(p.pid)], capture_output=True)  # Godot is a child of its console program
        p.kill(); p.communicate(); return fail(f'stopped after {LIMIT:g} s')
    errors = [l for l in out.splitlines() if 'ERROR' in l]
    if errors: return fail('\n    '.join(errors))
    if 'effects in step true' not in out: return fail("no 'effects in step true'")
    got = re.findall(r'^frames (\d+) hash ([0-9a-f]+) changed tiles (\d+)', out, re.M)
    return got[-1] if got else fail('no result line')

def rows():
    for line in EXPECTED.read_text(encoding='utf-8').splitlines():
        if line.strip() and not line.startswith('#'):
            yield [c.strip() for c in line.split('|')]

def main(args):
    if args[:1] == ['--record']:
        if not args[1:]: sys.exit('name the scripts to record')
        for name in args[1:]:
            options = next((r[1] for r in rows() if r[0] == name), ''); got = run(name, options)
            if not got: sys.exit(1)
            keep = [l for l in EXPECTED.read_text(encoding='utf-8').splitlines() if l.split('|')[0].strip() != name]
            machine.write(EXPECTED, '\n'.join([*keep, ' | '.join([name, options, *got])]) + '\n')
            print(f'recorded {name}:', *got)
        return 0
    bad = 0
    for name, options, *want in rows():
        got = run(name, options)
        if got and list(got) == want: print(f'ok        {name}', *got, flush=True)
        else: bad = 1; print(f'DIFFERENT {name} found', *(got or ['nothing']), 'expected', *want, flush=True)
    return bad
if __name__ == '__main__': sys.exit(main(sys.argv[1:]))
