"""Measure code and functional coverage of the AXI2TLUL bridge with Verilator (works on Windows and Linux).

  python vlsit_run_cov.py --work DIR [--config base,min] [--seeds 1,2,3] [--jobs 4]   build and run, one .dat per run
  python vlsit_run_cov.py --work DIR --report-only                                    merge the .dat files found in DIR

Same testbench, checks and configurations as vlsit_run_sim.py. Needs verilator (or OSS_CAD_SUITE) and g++ on PATH (or CXX).
A run counts only when the testbench prints PASS. Results in DIR: <config>_s<seed>.dat and .log, points.csv (every point with its
hits), summary.csv. Only the design files and axi2tlul_cov.sv are measured, not the testbench.
Merging: a point is file, line, column, type and name. Line, branch and expression points are merged over all
configurations; toggle and functional points are kept per configuration, because their number depends on the parameters.
"""
import argparse, collections, concurrent.futures as cf, csv, os, pathlib, re, shutil, subprocess, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import vlsit_run_sim as sim

TOP = 'tb_axi2tlul'


def verilator_root(env):
    exe = shutil.which('verilator_bin', path=env['PATH']) or shutil.which('verilator', path=env['PATH'])
    if not exe:
        sys.exit('verilator not found')
    root = env.get('VERILATOR_ROOT') or str(pathlib.Path(exe).parent.parent / 'share' / 'verilator')
    return exe, root


def build(name, params, work, pool):
    env = sim.env()
    exe, root = verilator_root(env)
    env['VERILATOR_ROOT'] = root
    obj = work / ('obj_' + name)
    shutil.rmtree(obj, ignore_errors=True)
    vlt = work / 'cov.vlt'
    cmd = [exe, '--cc', '--main', '--timing', '--coverage', '--coverage-max-width', '1024', '--output-split', '0', '-Wno-fatal', '-Wno-lint', '-Wno-style',
           '-DVLSIT_SYNTHESIS', '--top-module', TOP, '--Mdir', str(obj)] + ['-G%s=%s' % kv for kv in params.items()]
    cmd += [str(vlt), os.path.join(sim.ENV, 'tb_axi2tlul.sv'), os.path.join(sim.HERE, 'axi2tlul_checks.sv'), os.path.join(sim.ENV, 'axi2tlul_cov.sv')]
    cmd += sim.rtl_files()
    r = subprocess.run(cmd, capture_output=True, text=True, env=env)
    (work / (name + '_build.log')).write_text(r.stdout + r.stderr)
    if r.returncode:
        return name, 'verilator failed'
    cxx = env.get('CXX') or shutil.which('g++', path=env['PATH'])
    if not cxx:
        sys.exit('g++ not found')
    inc = pathlib.Path(root) / 'include'
    flags = ['-std=c++20', '-fcoroutines', '-O1', '-w', '-I' + str(obj), '-I' + str(inc), '-I' + str(inc / 'vltstd'), '-DVERILATOR=1', '-DVM_COVERAGE=1',
             '-DVM_SC=0', '-DVM_TIMING=1', '-DVM_DPI=0', '-DVM_TRACE=0', '-DVM_TRACE_FST=0', '-DVM_TRACE_VCD=0', '-DVM_TRACE_SAIF=0', '-DVM_VPI=0',
             '-DVL_TIME_CONTEXT', '-DVM_PREFIX=V' + TOP, '-DVM_PREFIX_INCLUDE=<V%s.h>' % TOP]
    # the runtime of Verilator does not depend on the configuration: it is compiled once per work folder
    rt = work / 'runtime'
    rt.mkdir(exist_ok=True)
    src = [inc / f for f in ('verilated.cpp', 'verilated_cov.cpp', 'verilated_timing.cpp', 'verilated_threads.cpp', 'verilated_random.cpp')]
    src += sorted(obj.glob('*.cpp'))
    def one(s):
        o = (rt if s.parent == inc else obj) / (s.stem + '.o')
        if s.parent == inc and o.exists():
            return o, 0, ''
        r = subprocess.run([cxx, *flags, '-c', str(s), '-o', str(o)], capture_output=True, text=True, env=env)
        return o, r.returncode, r.stderr
    res = list(pool.map(one, src))
    bad = [r for r in res if r[1]]
    if bad:
        for o, _, _ in bad:
            o.unlink(missing_ok=True)
        (work / (name + '_build.log')).write_text('%s: exit %d\n%s' % bad[0])
        return name, 'compile failed'
    out = obj / 'sim.exe'
    r = subprocess.run([cxx, '-o', str(out)] + [str(o) for o, _, _ in res] + ['-pthread'] + (['-lpsapi', '-lbcrypt'] if os.name == 'nt' else []), capture_output=True, text=True, env=env)
    if r.returncode:
        (work / (name + '_build.log')).write_text(r.stderr)
        return name, 'link failed'
    return name, 'built'


def run(name, seed, work, timeout):
    env = sim.env()
    env['PATH'] = os.pathsep.join([os.path.dirname(env.get('CXX') or shutil.which('g++', path=env['PATH']) or ''), env['PATH']])
    dat = work / ('%s_s%d.dat' % (name, seed))
    dat.unlink(missing_ok=True)
    try:
        r = subprocess.run([str(work / ('obj_' + name) / 'sim.exe'), '+SEED=%d' % seed, '+verilator+coverage+file+' + str(dat), '+verilator+seed+%d' % seed],
                           capture_output=True, text=True, env=env, timeout=timeout)
        out, ok = r.stdout + r.stderr, r.returncode == 0 and 'PASS tb_axi2tlul' in r.stdout
    except subprocess.TimeoutExpired as e:
        out, ok = str(e), False
    (work / ('%s_s%d.log' % (name, seed))).write_text(out)
    if not ok and dat.exists():
        dat.rename(dat.with_suffix('.failed'))
    return name, seed, ok


def report(work):
    pts = collections.defaultdict(int)
    cfgs = set()
    for f in sorted(work.glob('*_s*.dat')):
        cfg = re.sub(r'_s\d+$', '', f.stem)
        cfgs.add(cfg)
        for line in f.open(encoding='utf-8', errors='replace'):
            m = re.match(r"C '(.*)' (\d+)$", line.rstrip('\n'))
            if not m:
                continue
            k = dict(x.split('\x02', 1) for x in m.group(1).split('\x01') if '\x02' in x)
            name = os.path.basename(k.get('f', '').replace('\\', '/'))
            page = k.get('page', '')
            kind = page.split('/')[0].replace('v_', '')
            if name.startswith(('tb_', 'axi2tlul_checks', 'VLSIT_CELL')):
                continue
            is_cov = name == 'axi2tlul_cov.sv'
            if is_cov != (kind == 'user'):
                continue
            scope = cfg if kind in ('toggle', 'user') else 'all'
            hier = k.get('h', '') if kind == 'user' else ''
            pts[(scope, kind, name, int(k.get('l', 0)), int(k.get('n', 0)), k.get('o', ''), re.sub(r'^.*?u_cov\.?', '', hier))] += int(m.group(2))
    with (work / 'points.csv').open('w', newline='') as fh:
        w = csv.writer(fh, lineterminator='\n')
        w.writerow(['scope', 'type', 'file', 'line', 'column', 'name', 'instance', 'hits'])
        for k, v in sorted(pts.items()):
            w.writerow([*k, v])
    tot = collections.defaultdict(lambda: [0, 0])
    for (scope, kind, name, *_), v in pts.items():
        for key in ((scope, kind, 'TOTAL'), (scope, kind, name)):
            tot[key][1] += 1
            tot[key][0] += v > 0
    with (work / 'summary.csv').open('w', newline='') as fh:
        w = csv.writer(fh, lineterminator='\n')
        w.writerow(['scope', 'type', 'file', 'hit', 'total', 'percent'])
        for k, (h, n) in sorted(tot.items()):
            w.writerow([*k, h, n, '%.1f' % (100.0 * h / n)])
            if k[2] == 'TOTAL':
                print('%-9s %-8s %6d/%-6d %5.1f %%' % (k[0], k[1], h, n, 100.0 * h / n))
    print('configurations: ' + ', '.join(sorted(cfgs)))


if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--work', required=True)
    ap.add_argument('--config', default=','.join(n for n, _ in sim.CONFIGS))
    ap.add_argument('--seeds', default='1,2,3')
    ap.add_argument('--jobs', type=int, default=4)
    ap.add_argument('--timeout', type=int, default=1800)
    ap.add_argument('--report-only', action='store_true')
    a = ap.parse_args()
    work = pathlib.Path(a.work).resolve()
    work.mkdir(parents=True, exist_ok=True)
    ok = True
    if not a.report_only:
        (work / 'cov.vlt').write_text('`verilator_config\ncoverage_off -file "*tb_axi2tlul.sv"\ncoverage_off -file "*axi2tlul_checks.sv"\n')
        known = dict(sim.CONFIGS)
        with cf.ThreadPoolExecutor(a.jobs) as pool:
            good = []
            for c in a.config.split(','):
                n, state = build(c, known[c], work, pool)
                print('%-9s %s' % (n, state), flush=True)
                good += [c] if state == 'built' else []
                ok &= state == 'built'
            for n, s, p in pool.map(lambda j: run(*j, work, a.timeout), [(c, int(s)) for c in good for s in a.seeds.split(',')]):
                print('%-9s seed %-3d %s' % (n, s, 'PASS' if p else 'FAIL'), flush=True)
                ok &= p
    report(work)
    sys.exit(0 if ok else 1)
