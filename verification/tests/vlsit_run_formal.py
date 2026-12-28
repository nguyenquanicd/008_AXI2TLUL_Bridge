#!/usr/bin/env python3
"""Run the formal properties of the AXI2TLUL bridge with SymbiYosys (OSS CAD Suite in PATH).

  vlsit_run_formal.py --work DIR --stub                      try the tool flow on a stub (verdicts have no meaning)
  vlsit_run_formal.py --work DIR --approval approval.json    run on the RTL; refused without a matching approval
Options: --only NAME (repeatable), --config CFG-MIN|CFG-ID2, --engine pdr|ind|bmc|bmc3, --depth N, --timeout S, --jobs N, --rtl DIR,
--no-trace (no VCD: writing it can take longer than finding the violation)
--helpers (prove the property together with the helper properties of its direction; ind = k-induction, k = --depth)
One solver task per property. Results: DIR/results.csv, one line as soon as a task ends. A run that reports
a failed assertion counts as FAIL, also when the time limit ends it while it writes the trace. Exit 0 = every task passed, 1 = otherwise, 3 = no approval.
"""
import argparse, concurrent.futures, csv, hashlib, re, shutil, subprocess, sys, threading, time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SVA = ROOT / "verification/env/axi2tlul_formal.sv"
HLP = ROOT / "verification/env/axi2tlul_formal_helpers.sv"
PLAN = ROOT / "verification/docs/axi2tlul_formal_test_plan.md"
CONFIGS = {"CFG-MIN": {}, "CFG-ID2": dict(IDW=2, SRCW=3, NRD=4, NWR=4, NIDR=2, NIDW=2)}
LOCK = threading.Lock()
# property -> (group, parameters of the group)
PROPS = {}
for name in ("as_tag", "as_cnt", "c_tag", "c_cnt"):
    PROPS[name] = (1, dict(MAXLEN=255))
for name in ("as_r_order", "as_r_owed", "as_b_order", "as_b_owed", "c_r_order", "c_r_err", "c_r_ill", "c_b_order",
             "c_b_err", "c_b_ill", "c_r_overtake"):
    PROPS[name] = (2, dict(MAXLEN=3))
for name in ("as_rd_prog", "as_wr_prog", "c_rd_prog", "c_wr_prog"):
    PROPS[name] = (3, dict(MAXLEN=3, STALL=2, LIMIT=20))


def stub_text():
    text = (ROOT / "rtl/m_vlsit_axi2tlul_top.sv").read_text(encoding="utf-8")
    start = text.index("module m_vlsit_axi2tlul_top")
    return text[start:text.index("\n);", start) + 3] + "\nendmodule\n"


def sources(args, work):
    if args.stub:
        path = work / "stub.sv"
        path.write_text(stub_text(), encoding="utf-8")
        return [path]
    rtl = Path(args.rtl)
    names = [l.strip() for l in (rtl / "filelist.f").read_text(encoding="utf-8").splitlines()]
    files = [rtl / n for n in names if n and not n.startswith(("//", "#"))]
    common = Path(args.common)
    return files + [common / "rtl_lib/m_vlsit_sfifo_ram_macro.sv", common / "rtl_cells/VLSIT_CELL_SRAM_1W1R.sv"]


def stop_tree(proc):
    """Stop a task that this script started, with its solver. The limit is kept here because sby looks at its own
    limit only when the solver prints a line, and then drops a result that has just arrived."""
    if sys.platform == "win32":
        subprocess.run(["taskkill", "/F", "/T", "/PID", str(proc.pid)], capture_output=True)
    else:
        proc.terminate()
    proc.wait()


def run_one(name, config, files, args, work):
    group, params = PROPS[name]
    params = {**CONFIGS[config], **params, "GROUP": group}
    cover = name.startswith("c_")
    mode, engine = ("cover", "smtbmc bitwuzla") if cover else {"pdr": ("prove", "abc pdr"), "bmc": ("bmc", "smtbmc bitwuzla"), "bmc3": ("bmc", "abc bmc3"), "ind": ("prove", "smtbmc bitwuzla")}[args.engine]
    path = "g2.g_ovt.c_r_overtake" if name == "c_r_overtake" else "g%d.%s" % (group, name)
    top = "axi2tlul_formal"
    # helpers that stay in the task: the shared ones and those of the direction of the property
    sides = ("hc", "hr") if name.startswith("as_r") else (("hc", "hw") if name.startswith(("as_b", "as_w")) else ("hc", "hr", "hw"))
    keep = "".join(" %s/u_hlp.*%s_* %%d" % (top, s) for s in sides) if args.helpers else ""
    job = work / ("%s_%s_%s" % (config, name, "cover" if cover else args.engine))
    sby = Path(str(job) + ".sby")
    sby.write_text("""[options]
mode %s
depth %d
%s[engines]
%s
[script]
plugin -i slang
read_slang -D VLSIT_SYNTHESIS --top %s %s %s
prep -flatten -top %s
%sdelete t:$check %s/am_* %%d %s/g%d.am_* %%d %s/%s %%d%s
select -assert-count 1 %s/%s
""" % (mode, args.depth, "vcd off\n" if args.no_trace else "", engine, top, " ".join("-G %s=%d" % kv for kv in params.items()),
       " ".join(f.as_posix() for f in [SVA] + ([HLP] if args.helpers else []) + files), top, "setundef -undriven -anyseq\n" if args.stub else "",
       top, top, group, top, path, keep, top, path), encoding="utf-8", newline="\n")
    begin = time.time()
    out = Path(str(job) + ".out")
    late = False
    with open(out, "wb") as handle:
        proc = subprocess.Popen([shutil.which("sby") or "sby", "-f", "-d", str(job), str(sby)], stdout=handle, stderr=subprocess.STDOUT)
        try:
            proc.wait(args.timeout)
        except subprocess.TimeoutExpired:
            late = True
            stop_tree(proc)
    log = out.read_text(encoding="utf-8", errors="replace")
    found = re.findall(r"DONE \((\w+)", log)
    steps = re.findall(r"(?:Checking (?:assertions|cover reachability)|Reached cover statement).*?step (\d+)", log)
    if engine == "abc bmc3":
        steps = re.findall(r"engine_0: +(\d+) +[+-] :", log) or steps
    status = found[-1] if found else "ERROR"
    if late and status not in ("PASS", "FAIL"):
        status = "TIMEOUT"   # sby reports ERROR when its solver is stopped first
    if status == "TIMEOUT" and "Assert failed in" in log:
        status = "FAIL"
    row = [config, name, mode, engine, args.depth if mode != "prove" else "unbounded", status,
           steps[-1] if steps else "", "%.0f" % (time.time() - begin), job.name]
    with LOCK, open(work / "results.csv", "a", newline="", encoding="utf-8") as handle:
        csv.writer(handle).writerow(row)
    print("%-8s %-13s %-6s %-16s bound %-9s %-8s step %-4s %5s s" % tuple(row[:8]), flush=True)
    return row


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--work", required=True)
    ap.add_argument("--stub", action="store_true")
    ap.add_argument("--approval")
    ap.add_argument("--rtl", default=str(ROOT / "rtl"))
    ap.add_argument("--common", default=str(ROOT.parent / "000_Common"))
    ap.add_argument("--config", action="append", choices=sorted(CONFIGS))
    ap.add_argument("--only", action="append", choices=sorted(PROPS))
    ap.add_argument("--engine", choices=("pdr", "ind", "bmc", "bmc3"), default="pdr")
    ap.add_argument("--depth", type=int, default=40)
    ap.add_argument("--timeout", type=int, default=600)
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--helpers", action="store_true")
    ap.add_argument("--no-trace", action="store_true")
    args = ap.parse_args()
    if not args.stub:
        record = Path(args.approval).read_text(encoding="utf-8").lower() if args.approval else ""
        for path in (SVA, PLAN) + ((HLP,) if args.helpers else ()):
            if not path.exists() or hashlib.sha256(path.read_bytes()).hexdigest() not in record:
                print("REFUSED: no approval that matches %s" % path.name)
                return 3
    work = Path(args.work).resolve()
    work.mkdir(parents=True, exist_ok=True)
    files = sources(args, work)
    tasks = [(n, c) for c in (args.config or ["CFG-MIN"]) for n in (args.only or PROPS)
             if not (n == "c_r_overtake" and c == "CFG-MIN")]
    with open(work / "results.csv", "w", newline="", encoding="utf-8") as handle:
        csv.writer(handle).writerow("config property mode engine bound status last_step seconds folder".split())
    with concurrent.futures.ThreadPoolExecutor(args.jobs) as pool:
        rows = list(pool.map(lambda t: run_one(t[0], t[1], files, args, work), tasks))
    return 0 if all(r[5] == "PASS" for r in rows) else 1


if __name__ == "__main__":
    sys.exit(main())
