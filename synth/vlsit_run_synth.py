"""Synthesis and static timing estimate of the AXI2TLUL bridge with a technology-neutral library.

  python vlsit_run_synth.py --work DIR [--config base,min] [--period 1.25] [--wsl Ubuntu-24.04]

Yosys (yosys-slang) maps the design; OpenSTA times the netlist with sdc/axi2tlul_bridge.sdc. OpenSTA is taken from PATH, or from
a WSL distribution with --wsl. Results in DIR/<config>: netlist, logs, sta.rpt; DIR/summary.csv.

This is NOT sign-off timing. The library is generated here from the method of logical effort:
  delay = tau * (p + load / drive), tau = 2 ps, so an inverter with a fanout of 4 (FO4) takes 5 tau = 10 ps.
  Area is in gate equivalents (GE, 1 = NAND2 X1). No wires, no slew effect, no corners, no clock uncertainty.
Delays are therefore reported in FO4. A real process with FO4 = F ps is estimated by delay_FO4 * F.
"""
import argparse, csv, os, pathlib, re, subprocess, sys
IP = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(IP / 'verification' / 'tests'))
import vlsit_run_sim as sim

TAU, FO4 = 0.002, 0.010                                   # ns
LOADS = [0.0, 2.0, 8.0, 32.0, 128.0, 512.0]
SLEWS = [0.001, 0.05, 1.0]
# name: function, inputs, logical effort g, parasitic p, area of X1 in GE, timing sense
CELLS = {
    'INV':   ('!A', 'A', 1.0, 1.0, 0.67, 'negative_unate'),
    'BUF':   ('A', 'A', 1.0, 3.0, 1.0, 'positive_unate'),
    'NAND2': ('!(A&B)', 'AB', 4 / 3, 2.0, 1.0, 'negative_unate'),
    'NOR2':  ('!(A|B)', 'AB', 5 / 3, 2.0, 1.0, 'negative_unate'),
    'NAND3': ('!(A&B&C)', 'ABC', 5 / 3, 3.0, 1.33, 'negative_unate'),
    'NOR3':  ('!(A|B|C)', 'ABC', 7 / 3, 3.0, 1.33, 'negative_unate'),
    'AOI21': ('!((A&B)|C)', 'ABC', 2.0, 7 / 3, 1.33, 'negative_unate'),
    'OAI21': ('!((A|B)&C)', 'ABC', 2.0, 7 / 3, 1.33, 'negative_unate'),
    'AOI22': ('!((A&B)|(C&D))', 'ABCD', 2.0, 4.0, 1.67, 'negative_unate'),
    'OAI22': ('!((A|B)&(C|D))', 'ABCD', 2.0, 4.0, 1.67, 'negative_unate'),
    'XOR2':  ('(A^B)', 'AB', 4.0, 4.0, 2.33, 'non_unate'),
    'XNOR2': ('!(A^B)', 'AB', 4.0, 4.0, 2.33, 'non_unate'),
    'MUX2':  ('((A&!S)|(B&S))', 'ABS', 2.0, 5.0, 2.33, 'non_unate'),
}
DRIVES = [1, 2, 4, 8, 16]
CLK_TO_Q, SETUP, DFF_AREA = 2 * 5 * TAU, 5 * TAU, 6.0     # 2 FO4 plus load, 1 FO4


def table(kind, fn):
    rows = ', \\\n          '.join('"' + ', '.join('%.6f' % fn(l) for l in LOADS) + '"' for _ in SLEWS)
    return '        %s (dly) { values (%s); }\n' % (kind, rows)


def arc(related, extra, p, drive):
    d = lambda l: TAU * (p + l / drive)
    return ('      timing () { related_pin : "%s"; %s\n' % (related, extra) + table('cell_rise', d) + table('cell_fall', d) +
            table('rise_transition', lambda l: 2 * d(l)) + table('fall_transition', lambda l: 2 * d(l)) + '      }\n')


def make_lib(path):
    o = ['library (vlsit_generic_fo4) {\n  delay_model : table_lookup;\n  time_unit : "1ns"; voltage_unit : "1V"; current_unit : "1mA"; pulling_resistance_unit : "1kohm";\n'
         '  leakage_power_unit : "1nW"; capacitive_load_unit (1, ff);\n  nom_process : 1; nom_voltage : 1; nom_temperature : 25;\n'
         '  input_threshold_pct_rise : 50; input_threshold_pct_fall : 50; output_threshold_pct_rise : 50; output_threshold_pct_fall : 50;\n'
         '  slew_lower_threshold_pct_rise : 20; slew_lower_threshold_pct_fall : 20; slew_upper_threshold_pct_rise : 80; slew_upper_threshold_pct_fall : 80;\n'
         '  default_max_transition : 100;\n'
         '  lu_table_template (dly) { variable_1 : input_net_transition; variable_2 : total_output_net_capacitance; index_1 ("%s"); index_2 ("%s"); }\n'
         '  lu_table_template (cst) { variable_1 : constrained_pin_transition; variable_2 : related_pin_transition; index_1 ("0.001, 1.0"); index_2 ("0.001, 1.0"); }\n'
         % (', '.join(map(str, SLEWS)), ', '.join(map(str, LOADS)))]
    for n, (fn, pins, g, p, area, sense) in CELLS.items():
        for x in DRIVES:
            o.append('  cell (%s_X%d) {\n    area : %.3f;\n' % (n, x, area * (1 + 0.6 * (x - 1))))
            for a in pins:
                o.append('    pin (%s) { direction : input; capacitance : %.4f; }\n' % (a, g * x))
            o.append('    pin (Y) { direction : output; function : "%s"; max_capacitance : %d;\n' % (fn, 32 * x))
            o += [arc(a, 'timing_sense : %s;' % sense, p, x) for a in pins]
            o.append('    }\n  }\n')
    for n, ctl in (('DFF', ''), ('DFFR', 'clear : "!RN"; '), ('DFFS', 'preset : "!SN"; ')):
        o.append('  cell (%s_X1) {\n    area : %.3f;\n    ff (IQ, IQN) { clocked_on : "CK"; next_state : "D"; %s}\n' % (n, DFF_AREA + bool(ctl), ctl))
        o.append('    pin (CK) { direction : input; capacitance : 1; clock : true; }\n    pin (D) { direction : input; capacitance : 1;\n')
        for t, v in (('setup_rising', SETUP), ('hold_rising', 0.0)):
            o.append('      timing () { related_pin : "CK"; timing_type : %s;\n' % t + ''.join('        %s (cst) { values ("%f, %f", "%f, %f"); }\n' % (k, v, v, v, v) for k in ('rise_constraint', 'fall_constraint')) + '      }\n')
        o.append('    }\n')
        if ctl:
            o.append('    pin (%s) { direction : input; capacitance : 1; }\n' % ('RN' if n == 'DFFR' else 'SN'))
        o.append('    pin (Q) { direction : output; function : "IQ"; max_capacitance : 64;\n' + arc('CK', 'timing_type : rising_edge;', CLK_TO_Q / TAU, 2) + '    }\n  }\n')
    o.append('}\n')
    path.write_text(''.join(o))


NAME = {'DW': 'PARA_DATA_W', 'AW': 'PARA_ADDR_W', 'IDW': 'PARA_AXI_ID_W', 'SRCW': 'PARA_TL_SRC_W', 'NRD': 'PARA_NUM_RD', 'NWR': 'PARA_NUM_WR', 'NIDR': 'PARA_NUM_ID_RD',
        'NIDW': 'PARA_NUM_ID_WR', 'ARB': 'PARA_ARB_MODE', 'ARBLIM': 'PARA_ARB_LIMIT', 'MACRO': 'PARA_STORE_MACRO'}
BASE = {'DW': 32, 'AW': 32, 'IDW': 4, 'NRD': 16, 'NWR': 16, 'NIDR': 4, 'NIDW': 4, 'SRCW': 8}     # CFG-BASE of the testbench


def synth(cfg, params, work, lib, target):
    d = work / cfg
    d.mkdir(exist_ok=True)
    g = ' '.join('-G %s=%d' % (NAME[k], v) for k, v in {**BASE, **params}.items() if k in NAME)
    files = ' '.join(f.replace('\\', '/') for f in sim.rtl_files())
    (d / 'abc.script').write_text('strash; ifraig; scorr; dc2; dch -f; map -B 0.9 -D %d; topo; strash; dch -f; map -B 0.9 -D %d; topo; buffer -c; upsize -D %d; dnsize -D %d; stime -p\n' % ((round(target * 1000),) * 4))
    lp = lib.as_posix()
    ys = ('read_slang -D VLSIT_SYNTHESIS --top m_vlsit_axi2tlul_top %s %s\nsynth -flatten -noabc -top m_vlsit_axi2tlul_top\ncheck -assert\ndfflegalize -cell $_DFF_P_ x -cell $_DFF_PN0_ x -cell $_DFF_PN1_ x\n'
          'dfflibmap -liberty %s\nabc -liberty %s -script %s\nopt_clean -purge\nstat -liberty %s\nwrite_verilog -noattr -noexpr -nohex %s\n'
          % (g, files, lp, lp, (d / 'abc.script').as_posix(), lp, (d / 'netlist.v').as_posix()))
    (d / 'synth.ys').write_text(ys)
    exe = sim.exe('yosys')
    r = subprocess.run([exe, '-m', 'slang', '-l', str(d / 'yosys.log'), '-q', str(d / 'synth.ys')], capture_output=True, text=True, env=sim.env())
    if r.returncode:
        r = r.stdout + r.stderr
        sys.exit('%s: yosys failed\n%s' % (cfg, r[-2000:]))


STA = '''read_liberty {lib}
read_verilog {net}
link_design m_vlsit_axi2tlul_top
set T_MAIN {period}
source {sdc}
set clk [get_ports i_clk_main]
set regs_ck [all_registers -clock_pins]
set regs_d [all_registers -data_pins]
set ins [get_ports {{i_axi_* i_tl_*}}]
set outs [get_ports {{o_axi_* o_tl_* o_evt_*}}]
puts "GROUP reg2reg"
report_checks -path_delay max -from $regs_ck -to $regs_d -format full_clock -digits 4
puts "GROUP in2reg"
report_checks -path_delay max -from [get_ports {{i_axi_ar* i_axi_aw* i_axi_w* i_tl_d_*}}] -to $regs_d -format full_clock -digits 4
puts "GROUP ready2reg"
report_checks -path_delay max -from [get_ports {{i_axi_rready i_axi_bready i_tl_a_ready}}] -to $regs_d -format full_clock -digits 4
puts "GROUP unconstrained"
check_setup -no_input_delay -no_output_delay
puts "GROUP reg2out"
report_checks -path_delay max -from $regs_ck -to $outs -format full_clock -digits 4
puts "GROUP in2out"
report_checks -path_delay max -from $ins -to $outs -format full_clock -digits 4
puts "GROUP total"
report_worst_slack -max
report_tns
puts "GROUP ports"
foreach p {{i_axi_ar* i_axi_aw* i_axi_w* i_axi_rready i_axi_bready i_tl_a_ready i_tl_d_*}} {{
  puts "PORT $p"
  report_checks -path_delay max -from [get_ports $p] -to $regs_d -format end -digits 4
}}
exit
'''


def sta(cfg, work, lib, period, wsl):
    d = work / cfg
    conv = (lambda p: '/mnt/' + p.as_posix()[0].lower() + p.as_posix()[2:]) if wsl else (lambda p: p.as_posix())
    (d / 'sta.tcl').write_text(STA.format(lib=conv(lib), net=conv(d / 'netlist.v'), sdc=conv(IP / 'sdc' / 'axi2tlul_bridge.sdc'), period=period), newline='\n')
    cmd = (['wsl.exe', '-d', wsl, '--'] if wsl else []) + ['sta', '-no_splash', '-exit', conv(d / 'sta.tcl')]
    r = subprocess.run(cmd, capture_output=True, text=True, stdin=subprocess.DEVNULL)
    (d / 'sta.rpt').write_text(r.stdout + r.stderr)
    if r.returncode or 'GROUP ports' not in r.stdout:
        sys.exit('%s: sta failed\n%s' % (cfg, (r.stdout + r.stderr)[-2000:]))
    rows = []
    for m in re.finditer(r'GROUP (reg2reg|in2reg|ready2reg|reg2out|in2out)\n(.*?)(?=GROUP )', r.stdout, re.S):
        t = m.group(2)
        slack = re.search(r'(-?[\d.]+)\s+slack', t)
        if not slack:
            rows.append([cfg, m.group(1), 'no path', '', '', ''])
            continue
        slack, s, e = float(slack.group(1)), re.search(r'Startpoint: (\S+)', t).group(1), re.search(r'Endpoint: (\S+)', t).group(1)
        rows.append([cfg, m.group(1), '%.4f' % slack, s, e, ''])
        avail = {'reg2reg': period, 'in2reg': 0.45 * period, 'ready2reg': 0.35 * period, 'reg2out': 0.60 * period}.get(m.group(1), 0.05 * period)
        rows[-1][5] = '%.1f' % ((avail - slack) / FO4)
    return rows


if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--work', required=True)
    ap.add_argument('--config', default='base,min')
    ap.add_argument('--period', type=float, default=1.25, help='clock period in ns (1.25 = 800 MHz)')
    ap.add_argument('--target', type=float, default=0.3, help='delay target of the mapper in ns; tighter than the period, because the mapper does not know\n'
                    'the external delays and stops to speed a path up when it meets its target')
    ap.add_argument('--wsl', help='WSL distribution that has OpenSTA')
    ap.add_argument('--no-synth', action='store_true')
    a = ap.parse_args()
    work = pathlib.Path(a.work).resolve()
    work.mkdir(parents=True, exist_ok=True)
    lib = work / 'vlsit_generic_fo4.lib'
    make_lib(lib)
    out = []
    for c in a.config.split(','):
        if not a.no_synth:
            synth(c, dict(sim.CONFIGS)[c], work, lib, a.target)
        area = re.findall(r'Chip area for .*?: ([\d.]+)', (work / c / 'yosys.log').read_text(errors='replace'))
        for row in sta(c, work, lib, a.period, a.wsl):
            out.append(row + [area[-1] if area else ''])
            print(' | '.join(out[-1]), flush=True)
    with (work / 'summary.csv').open('w', newline='') as f:
        w = csv.writer(f, lineterminator='\n')
        w.writerow(['config', 'path_group', 'slack_ns_at_FO4_10ps', 'start', 'end', 'path_FO4', 'area_GE'])
        w.writerows(out)
