# Synthesis and timing estimate: AXI2TLUL bridge

| Field | Value |
|---|---|
| Date | 2026-12-29 |
| Design | `m_vlsit_axi2tlul_top`, with the register slices of BUG-004 (DEC-028), the write-context choice of BUG-005 and the parameter checks of BUG-007 |
| Clock target | 800 MHz, `T_MAIN` = 1.25 ns |
| Tools | Yosys 0.72+51 with yosys-slang, OpenSTA |
| Constraints | [axi2tlul_bridge.sdc](../sdc/axi2tlul_bridge.sdc): request and response inputs get 45 % of the period, the three ready inputs 35 %, outputs 60 % (BUG-015) |
| Result | **800 MHz is met in this estimate for `min`, `base` and `wide`, and not for `slots128`** |

## What this is, and what it is not

No standard-cell library is given. The requester accepted the generated library as evidence on 2026-12-29 (TBD-001, BUG-009, BUG-013). The script generates a technology-neutral library from the method of logical effort. It is an estimate, not sign-off:

- FO4 is the delay of an inverter that drives four copies of itself. The library assumes FO4 = 10 ps. For another process, multiply the path length in FO4 by its FO4 delay.
- There are no wires, no slew effect, no corners and no clock uncertainty. A real chip is slower.
- Area is in gate equivalents (GE, 1 = the smallest NAND2). Power was not estimated.
- The mapper alone can move a path by about 10 FO4.

## Results

Path length in FO4, setup time included. Slack in ns at FO4 = 10 ps. The budgets are 56.25 FO4 for request and response inputs, 43.75 FO4 for the ready inputs (`i_axi_rready`, `i_axi_bready`, `i_tl_a_ready`) and 125 FO4 between registers.

| Configuration | Request and response inputs, FO4 | Slack | Ready inputs, FO4 | Slack | Register to register, FO4 | Slack | Area, GE | 800 MHz |
|---|---:|---:|---:|---:|---:|---:|---:|---|
| `min`, 2+2 slots | 22.4 | 0.3385 | 21.9 | 0.2182 | 41.2 | 0.8380 | 12,086 | Met |
| `base`, 16+16 slots | 34.7 | 0.2152 | 35.5 | 0.0827 | 44.7 | 0.8030 | 25,827 | Met |
| `wide`, 32+16 slots, 256-bit data | 40.8 | 0.1550 | 40.9 | 0.0282 | 56.8 | 0.6822 | 132,577 | Met, 2.8 FO4 of margin |
| `slots128`, 128+128 slots | 62.3 | -0.0608 | 69.8 | -0.2605 | 153.1 | -0.2810 | 149,607 | **Not met** |

- **The ready inputs set the limit.** Before BUG-015 the SDC gave them 45 % of the period, although the specification promised 35 %. With 35 % the target is still met, but `wide` has only 0.028 ns left. That is less than the effect of the mapper (about 10 FO4), so treat `wide` as close to the limit.
- `base` meets the target up to an FO4 of 12.3 ps and `wide` up to 10.7 ps, both without any margin.
- The RTL changes of BUG-005 and BUG-007 do not change the logic. The differences to the earlier run (`base` 26,290 GE, `wide` 132,312 GE, both before this change) are mapper variation.
- Before BUG-004 (commit c24a09e) the longest input path had 58.8 to 76.9 FO4 and the target was not met.
- Outputs: at most 3.6 FO4 from the flip-flop. No path from an input to an output (REQ-IF-002).
- Not run: `macro` (needs the memory view), `id2`, `dw1024`, and the arbitration variants. Table sizes between `wide` and `slots128` were not measured.

## Worst paths

| Configuration | Request and response inputs | Ready inputs |
|---|---|---|
| `min` | `i_tl_d_src` | `i_axi_rready` |
| `base` | `i_tl_d_src` | `i_axi_bready` |
| `wide` | `i_tl_d_src` | `i_axi_bready` |
| `slots128` | `i_tl_d_src` | `i_axi_bready` |

The end points are registers without a name in the netlist. In the run before BUG-015 the path from `i_axi_bready` ended at the slot links of the write slot table.

With 128 slots the slot table itself is the longest path. The specification therefore limits the 800 MHz goal to 32 read and 16 write slots (DEC-028).

## How to repeat

```powershell
python synth/vlsit_run_synth.py --work C:/work/synth --config min,base,wide,slots128 --wsl Ubuntu-24.04
```

Without `--wsl` the script takes OpenSTA from `PATH`.
