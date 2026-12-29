# Fix plan - BUG-004

Status: **APPROVED, option C, 2026-12-29** (Nguyen Quan, in chat: "Implement option C"). Implemented on the working tree; results are in section 8.

Goal: `i_clk_main` at 800 MHz (`T_MAIN` = 1.25 ns, given by the requester on 2026-12-28).

## 1. Recommendation

**Option C: register the inputs, and add a request register between each request engine and the arbiter.** The first request then appears 3 cycles after the AR (or AW and W) handshake instead of 1. Throughput inside a burst and response latency stay the same. The estimated area grows by 11 %.

**Limit of this plan: C does not help the 128-slot configuration.** Its slot tables are too slow by themselves (section 3.1).

For `base`, C gives the shortest paths of the four options that were tried, both from the inputs and between registers. It does not guarantee 800 MHz: that depends on the cell library, which is still open (TBD-001).

## 2. Root cause

One clock cycle holds all of this logic (default configuration):

1. An empty input slice passes the AXI inputs straight on (`rtl/m_vlsit_axi2tlul_skid.sv:56-57`).
2. The burst check and the free-slot check run on that value (`rtl/m_vlsit_axi2tlul_rd_req.sv:211-228`, `rtl/m_vlsit_axi2tlul_wr_req.sv:224-241`).
3. The arbiter combines the read and the write request, so the read check also delays the write side (`rtl/m_vlsit_axi2tlul_arb.sv:183-184`).
4. The grant returns to the engine. It enables the next beat address (`f_next`) and the update of the slot table (`rtl/m_vlsit_axi2tlul_rd_rob.sv:315-395`).

## 3. Options and measurements

Each option was built on a copy outside the repository.

| Option | Change | Request latency |
|---|---|---|
| Today | - | 1 cycle |
| A | Input slices always register | 2 cycles |
| B | A, plus the burst check and the slot need in a register stage | 3 cycles |
| **C** | A, plus a two-entry request register per direction before the arbiter | 3 cycles |
| D | B and C together | 4 cycles |

Path length is given in FO4: the delay of an inverter that drives four copies of itself. The setup time is included.

| Option | Input to register | Register to register | Area (GE) | Flip-flops | Slowest usable FO4, no margin | Slowest usable FO4, 35 % margin |
|---|---|---|---|---|---|---|
| Today | 58.8 | 64.7 | 23 176 | 1 687 | 9.6 ps | 6.2 ps |
| A | 46.7 | 63.8 | 22 805 (-2 %) | 1 687 | 12.0 ps | 7.8 ps |
| B | 43.5 | 56.5 | 25 237 (+9 %) | 1 905 | 12.9 ps | 8.4 ps |
| **C** | **36.4** | **47.7** | 25 730 (+11 %) | 1 929 | **15.5 ps** | **10.0 ps** |
| D | 44.1 | 58.2 | 27 400 (+18 %) | 2 147 | 12.8 ps | 8.3 ps |

- The last two columns are the slowest process that still reaches 800 MHz. The inputs set the limit in every option, because the SDC leaves them only 45 % of the period (0.5625 ns).
- The 35 % margin is an assumption of this plan for wires, clock uncertainty and corners. It is not a project number.
- Method: `synth/vlsit_run_synth.py`, configuration `base`, Yosys and OpenSTA, the SDC of the repository, a generated library without wires, slew effect or corners. This is an estimate, not sign-off.
- **Scatter:** D contains every register of C and still measures about 10 FO4 longer. The mapper alone therefore moves a result by about that much. Differences below 10 FO4 prove nothing; the gain of C over today (22 FO4 at the inputs, 17 between registers) is larger than that.
- Options A, B and D were timed on `base` only. 1024-bit data was not timed.

Simulation of the copies: A, B, C and D pass the existing testbench in `id2`, `base` and `rdlim` with seed 1 (12 of 12 runs). The only testbench edit was the expected request latency. These runs include the checks of response latency and of continuous bursts.

### 3.1 Larger configurations

| Configuration | RTL | Input to register, FO4 | Register to register, FO4 | Area (GE) | Slowest usable FO4, no margin | 35 % margin |
|---|---|---:|---:|---:|---:|---:|
| `wide`, 256-bit data | Today | 66.9 | 73.3 | 124 505 | 8.4 ps | 5.5 ps |
| `wide`, 256-bit data | C | 41.5 | 54.2 | 132 338 (+6 %) | 13.6 ps | 8.8 ps |
| `slots128` | Today | 76.9 | 154.2 | 147 240 | 7.3 ps | 4.8 ps |
| `slots128` | C | 77.7 | 150.9 | 148 696 (+1 %) | 7.2 ps | 4.7 ps |

With 128 slots the longest path stays inside a slot table: it ends at the oldest-slot pointer of an ID context. C does not touch that logic. A second change is needed for large tables: a pipeline stage in the slot tables, which was neither designed nor measured. Sizes between 32 and 128 slots were not timed, so the largest table that C supports is not known.

What limits option C in `base` afterwards: the next-address calculation between registers, and the channel-D inputs into the read slot table.

## 4. Change

| File | Change |
|---|---|
| `rtl/m_vlsit_axi2tlul_skid.sv` | `o_valid` and `o_data` come from the stored entry only; the cut-through is removed |
| `rtl/m_vlsit_axi2tlul_top.sv` | One more `m_vlsit_axi2tlul_skid` per direction between engine and arbiter, holding the request fields and the slot index |
| Engines, arbiter, slot tables | No change of logic; header text that describes the cut-through |

The request register accepts on a registered ready, so the engine no longer depends on the arbiter or on `i_tl_a_ready` in the same cycle. The path from the read check to the write engine disappears.

## 5. Side effects

| Effect | Risk | Handling |
|---|---|---|
| Two more cycles before the first request of an idle bridge | Slower single accesses | Decision 1 below |
| A slot is reserved earlier, before the arbiter grants the request | Full rate needs one more slot: 4 plus the extra device delay instead of 3. Small tables lose rate: with 2 slots and an ideal device, by analysis 2/4 instead of 2/3 beat per cycle | State it in PERF-004 and section 13; measure it in TEST-015 |
| Up to two requests per direction wait before the arbiter | The arbitration rule is the same, but a request competes one cycle later | `rdlim` passed; run all arbitration modes |
| Error pulses of illegal bursts come one cycle later | Software sees no difference | Update the waveforms |
| 242 more flip-flops in `base`; wide data costs more, because the write request register holds the data twice | Area | Measure `wide` and `dw1024` |

## 6. Documents and verification

- **Specification:** REQ-PERF-001, PERF-001, PERF-004, section 13, section 17.1.2 (cut-through text), the block and latency descriptions, the affected waveforms (WF-002, WF-007 and any other that shows the request cycle), and a new decision record. `T_MAIN` = 1.25 ns replaces the frequency part of TBD-001.
- **Testbench:** the expected request latency, the scenario waveforms, and a throughput check of the slot formula above.
- **Formal:** the approved proofs do not carry over. The request register holds requests that own a slot but are not on channel A yet, so the helper properties need new terms. The progress bounds grow. The new plan needs a new approval.
- **Timing:** `base`, `min`, `wide`, and the largest table size of decision 2, before and after the change.

Testcases (at most five):

1. Timing run at 1.25 ns, `base` - today's RTL first, then the fixed RTL (fail before, pass after, at the FO4 agreed in decision 3)
2. TEST-015, latency and throughput - `base`, `min`, `id2`
3. TEST-007, random stalls and full tables - `base`, `wide`, `min`
4. TEST-008, reordered responses - `base`, `macro`
5. Arbitration order - `rdprio`, `wrprio`, `rdlim`, `wrlim`

The full regression (11 configurations, 3 seeds) follows before the bug can close.

## 7. Decisions for the engineer

1. **Latency.** Accept 3 cycles instead of 1 for the first request (REQ-PERF-001 is a hard requirement today)? If only 2 cycles are acceptable, option A is the choice; it shortens the input paths but not the paths between registers.
2. **Table size.** Must 128 slots also run at 800 MHz? If yes, this plan needs a second part for the slot tables, probably with more response latency. If no, the specification has to limit 800 MHz to a maximum table size, which must first be measured.
3. **Library.** Which process and library is the target? Without it nobody can state that 800 MHz is met. If its FO4 is slower than about 10 ps at the sign-off corner, C is probably not enough. The next step would then be a register on the channel-D inputs (one more cycle of response latency, REQ-PERF-002) and a registered next-address calculation.
4. **Input budget.** BUG-015 is open: the specification and the SDC disagree on the budget of the ready inputs (35 % or 45 %). This plan uses the 45 % of the SDC.

## 8. Results, 2026-12-29

| Check | Result |
|---|---|
| Fail before, pass after | `base` seed 1: request latency check fails on the old RTL, passes on the new RTL (`runs.json`) |
| Regression, 11 configurations, seeds 1 to 3 | 33/33 PASS |
| Waveforms of the specification | 19/19 MATCH |
| Injected bugs | 33/33 caught |
| Lint | No new warning in `base`, `min`, `wide`, `macro` |
| Timing estimate at 800 MHz | Met for `min`, `base`, `wide`; not met for `slots128`, which is outside the target (`synth/timing_report.md`) |
| Coverage | `coverage/coverage_report.md` |
| Formal | No property failed. Unique tags and slot count are proven on CFG-MIN. Everything else is bounded only: order per ID 12 to 18 cycles, progress 34 to 38 cycles. The old order proofs need updated helpers (`verification/docs/axi2tlul_formal_report.md`, section 1) |
