#!/usr/bin/env python3
"""Run tests and builds and say one line for each. The whole output goes to build/logs/<name>.log and is not shown.

  tools/quiet.py tests/test_vfs.py tests/test_pic.py      each test is run by itself, in the order given
  tools/quiet.py tools/build-os.sh                        a build script the same way
  tools/quiet.py "python3 tests/test_iso.py --uefi"       a whole command line, in quotes
  tools/quiet.py -k tests/test_*.py                       -k: keep going after one fails (the default stops there)
  tools/quiet.py -n 60 tests/test_os.py                   -n: how many lines of a failed log to show (default 15)

A line is `ok    test_vfs  4s` or `FAIL  test_vfs  4s  exit 1  build/logs/test_vfs.log`. After a FAIL come the lines of the
log that say FAIL, fail, error, Traceback or panic (at most ten), then its last lines, each cut at 200 characters. To see more,
search the log file: it is whole. The exit status is 0 when everything passed, 1 when anything failed.
"""
import os, re, shlex, subprocess, sys, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOGS = os.path.join(ROOT, 'build', 'logs')
WIDE = 200
MARK = re.compile(r'FAIL|\bfail(ed|ure)?\b|\berror\b|Traceback|panic|AssertionError', re.I)


def command(arg):
    """What to run for one argument, and the name of its log."""
    words = shlex.split(arg)
    first = words[0]
    if len(words) == 1 and first.endswith('.py'):
        words = [sys.executable, first]
    elif len(words) == 1 and first.endswith('.sh'):
        words = ['sh', first]
    name = None
    for w in shlex.split(arg):
        if w.endswith(('.py', '.sh')):
            name = os.path.splitext(os.path.basename(w))[0]
            break
    if name is None:
        name = re.sub(r'\W+', '_', os.path.basename(first)) or 'run'
    rest = [w for w in shlex.split(arg) if not w.endswith(('.py', '.sh')) and w not in ('python3', 'sh', 'bash')]
    if len(shlex.split(arg)) > 1 and rest:
        name += '_' + re.sub(r'\W+', '_', '_'.join(rest)).strip('_')[:40]
    return words, name


def cut(line):
    line = line.rstrip('\n')
    return line if len(line) <= WIDE else line[:WIDE] + ' ... (%d more)' % (len(line) - WIDE)


def tell(path, n):
    with open(path, errors='replace') as f:
        lines = f.read().splitlines()
    tail_from = max(0, len(lines) - n)
    marked = [(i, l) for i, l in enumerate(lines[:tail_from]) if MARK.search(l)][:10]
    for i, l in marked:
        print('  %5d: %s' % (i + 1, cut(l)))
    if marked:
        print('  ...')
    for i in range(tail_from, len(lines)):
        print('  %5d: %s' % (i + 1, cut(lines[i])))


def main(argv):
    keep, n, args = False, 15, []
    it = iter(argv)
    for a in it:
        if a == '-k':
            keep = True
        elif a == '-n':
            n = int(next(it))
        elif a in ('-h', '--help'):
            print(__doc__)
            return 0
        else:
            args.append(a)
    if not args:
        print(__doc__)
        return 2
    os.makedirs(LOGS, exist_ok=True)
    bad = 0
    for k, a in enumerate(args):
        words, name = command(a)
        path = os.path.join(LOGS, name + '.log')
        t = time.time()
        with open(path, 'wb') as log:
            try:
                code = subprocess.call(words, stdout=log, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL)
            except OSError as e:
                log.write(str(e).encode())
                code = 127
        secs = '%ds' % round(time.time() - t)
        rel = os.path.relpath(path)
        if code == 0:
            print('ok    %s  %s' % (name, secs), flush=True)
            continue
        bad += 1
        print('FAIL  %s  %s  exit %d  %s' % (name, secs, code, rel), flush=True)
        tell(path, n)
        if not keep:
            left = len(args) - k - 1
            if left:
                print('stopped: %d not run (-k runs them all)' % left)
            break
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
