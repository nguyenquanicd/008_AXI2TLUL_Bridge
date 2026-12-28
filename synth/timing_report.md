# Synthesis and timing estimate: AXI2TLUL bridge

| Field | Value |
|---|---|
| Date | 2026-12-29 |
| Design | `m_vlsit_axi2tlul_top`, with the BUG-004 change (register slices, DEC-028) |
| Clock target | 800 MHz, `T_MAIN` = 1.25 ns |
| Tools | Yosys 0.72+51 with yosys-slang, OpenSTA |
| Constraints | [axi2tlul_bridge.sdc](../sdc/axi2tlul_bridge.sdc): inputs get 45 % of the period, outputs 60 % |
| Result | **800 MHz is met in this estimate for `min`, `base` and `wide`, and not for `slots128`** |

## What this is, and what it is not

No standard-cell library is given. The requester accepted the generated library as evidence on 2026-12-29 (TBD-001, BUG-009, BUG-013). The script generates a technology-neutral library from the method of logical effort. It is an estimate, not sign-off:

- FO4 is the delay of an inverter that drives four copies of itself. The library assumes FO4 = 10 ps. For another process, multiply the path length in FO4 by its FO4 delay.
- There are no wires, no slew effect, no corners and no clock uncertainty. A real chip is slower.
- Area is in gate equivalents (GE, 1 = the smallest NAND2). Power was not estimated.
- The mapper alone can move a path by about 10 FO4.

## Results

Path length in FO4, setup time included. Slack in ns at FO4 = 10 ps. "Before" is the RTL of commit c24a09e.

| Configuration | Input to register, FO4 (before) | Slack | Register to register, FO4 (before) | Slack | Area, GE (before) | Flip-flops (before) | 800 MHz |
|---|---:|---:|---:|---:|---:|---:|---|
| `min`, 2+2 slots | 21.7 (58.8) | 0.3452 | 40.2 (66.2) | 0.8475 | 12,054 (9,706) | 887 (657) | Met |
| `base`, 16+16 slots | 34.5 (58.8) | 0.2177 | 46.6 (64.7) | 0.7836 | 26,290 (23,176) | 1,929 (1,687) | Met |
| `wide`, 32+16 slots, 256-bit data | 42.5 (66.9) | 0.1372 | 53.1 (73.3) | 0.7187 | 132,312 (124,505) | 11,738 (10,898) | Met |
| `slots128`, 128+128 slots | 68.9 (76.9) | -0.1262 | 153.2 (154.2) | -0.2823 | 150,147 (147,240) | 9,626 (9,372) | **Not met** |

- The inputs set the limit, because the SDC leaves them 45 % of the period (0.5625 ns). `base` still meets the target up to an FO4 of 16.3 ps, `wide` up to 13.2 ps, both without any margin.
- Outputs: at most 2.5 FO4 from the flip-flop. No path from an input to an output (REQ-IF-002).
- Not run: `macro` (needs the memory view), `id2`, `dw1024`, and the arbitration variants. Table sizes between `wide` and `slots128` were not measured.

## Worst paths

| Configuration | Input to register | Register to register |
|---|---|---|
| `min` | `i_axi_rready` to an internal register without a name in the netlist | AW slice to the next write address |
| `base` | `i_tl_d_src` to the slot links of the read slot table | AR slice to the next read address |
| `wide` | `i_axi_bready` to the slot links of the write slot table | Write state machine to the write request slice |
| `slots128` | `i_axi_bready` to the slot links of the write slot table | Inside the read slot table, to the oldest-slot pointer of a context |

With 128 slots the slot table itself is the longest path. The specification therefore limits the 800 MHz goal to 32 read and 16 write slots (DEC-028).

## How to repeat

```powershell
python synth/vlsit_run_synth.py --work C:/work/synth --config min,base,wide,slots128 --wsl Ubuntu-24.04
```

Without `--wsl` the script takes OpenSTA from `PATH`.
