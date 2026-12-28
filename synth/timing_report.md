# Synthesis and timing estimate: AXI2TLUL bridge

| Field | Value |
|---|---|
| Date | 2026-12-28 |
| Design | `m_vlsit_axi2tlul_top`, RTL of commit c24a09e (unchanged since) |
| Clock target | 800 MHz, `T_MAIN` = 1.25 ns |
| Tools | Yosys 0.72+51 with yosys-slang, OpenSTA |
| Constraints | [axi2tlul_bridge.sdc](../sdc/axi2tlul_bridge.sdc): inputs get 45 % of the period, outputs 60 % |
| Result | **800 MHz is not met in this estimate** in any of the four configurations. The cause is BUG-004 |

## What this is, and what it is not

No standard-cell library is available (TBD-001). The script generates a technology-neutral library from the method of logical effort. It is an estimate, not sign-off:

- FO4 is the delay of an inverter that drives four copies of itself. The library assumes FO4 = 10 ps. For another process, multiply the path length in FO4 by its FO4 delay.
- There are no wires, no slew effect, no corners and no clock uncertainty. A real chip is slower.
- Area is in gate equivalents (GE, 1 = the smallest NAND2). Power was not estimated.
- The mapper alone can move a path by about 10 FO4.

## Results

Path length in FO4, setup time included. Slack in ns at FO4 = 10 ps.

| Configuration | Input to register, FO4 | Slack | Register to register, FO4 | Slack | Area (GE) | Flip-flops |
|---|---:|---:|---:|---:|---:|---:|
| `min` | 58.8 | -0.0258 | 66.2 | 0.5883 | 9,706 | 657 |
| `base` | 58.8 | -0.0255 | 64.7 | 0.6028 | 23,176 | 1,687 |
| `wide` | 66.9 | -0.1064 | 73.3 | 0.5171 | 124,505 | 10,898 |
| `slots128` | 76.9 | -0.2068 | 154.2 | -0.2920 | 147,240 | 9,372 |

- Outputs: at most 3.4 FO4 from the flip-flop. No path from an input to an output (REQ-IF-002).
- Structure: Yosys reports no combinational loop, and the netlists contain only cells of the library, so no latch.
- Not run: `macro` (needs the memory view), `id2`, `dw1024`, and the arbitration variants.

## Worst paths

| Configuration | Input to register | Register to register |
|---|---|---|
| `min` | `i_axi_awlen` to the next write address | AW slice counter to the next write address |
| `base` | `i_axi_awlen` to the next read address | AW slice counter to the next read address |
| `wide` | `i_axi_arlen` to the next read address | AR slice counter to the next read address |
| `slots128` | `i_axi_awlen` to the next read address | Inside the read slot table, to the oldest-slot pointer of a context |

With 128 slots the slot table itself is the longest path. It misses the target even without the input delay.

## How to repeat

```powershell
python synth/vlsit_run_synth.py --work C:/work/synth --config min,base,wide,slots128 --wsl Ubuntu-24.04
```

Without `--wsl` the script takes OpenSTA from `PATH`.
