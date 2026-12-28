# Coverage report: AXI2TLUL bridge

| Field | Value |
|---|---|
| Design and revision | `m_vlsit_axi2tlul_top`, RTL and specification of commit c24a09e |
| Formal scope | SymbiYosys, yosys 0.72+51, `smtbmc bitwuzla`; bound 40 cycles; start state: reset in the first cycle; the 11 assumptions of the formal plan; 11 cover goals |
| Simulation scope | Verilator 5.055, testbench `tb_axi2tlul`, 11 configurations, seeds 1 to 3, 33 of 33 runs pass; the RTL is that of commit c24a09e, the testbench and the cover file are not committed yet |
| Exclusion decision | No exclusion requested or approved |

Simulation code and functional coverage were measured on 2026-12-28. The project has no coverage target, so this report gives the figures and the gaps, not a pass or a fail.

## Calculation method

- Point: one cover goal in one configuration. `c_r_overtake` exists only in CFG-ID2, because CFG-MIN has one ID context per direction.
- Hit: the solver found a trace from the start state that reaches the goal, under the assumptions of its group.
- Before exclusions: `hit / total × 100%`. After exclusions: `(hit − excluded_hit) / (total − excluded_total) × 100%`. No point is excluded, so both are equal.
- Simulation: a point is a file, line, column, type and name. Line, branch, expression and state-machine points are merged over all configurations. Toggle and functional points are counted per configuration, because their number depends on the parameters. Only the design files and the cover file are measured, not the testbench. A failed run does not count.
- A reached goal shows that a scenario is possible. It does not show that the design is correct; the assertion verdicts are in the formal report.

## Coverage before and after exclusions

| Metric | Scope | Raw hit / raw total | Raw % | Approved excluded hit / total | Adjusted hit / adjusted total | Adjusted % | Target and status | Evidence |
|---|---|---:|---:|---:|---:|---:|---|---|
| Formal cover goals | CFG-MIN | 10/10 | 100% | 0/0 | 10/10 | 100% | All reached: met | [results](../verification/docs/axi2tlul_formal_results.csv), run `min_cover` |
| Formal cover goals | CFG-ID2 | 11/11 | 100% | 0/0 | 11/11 | 100% | All reached: met | [results](../verification/docs/axi2tlul_formal_results.csv), run `id2_cover` |
| Line | Simulation, all configurations | 288/298 | 96.6% | 0/0 | 288/298 | 96.6% | No target set | [summary](simulation_coverage.csv) |
| Branch | Simulation, all configurations | 238/248 | 96.0% | 0/0 | 238/248 | 96.0% | No target set | [summary](simulation_coverage.csv) |
| Expression | Simulation, all configurations | 756/820 | 92.2% | 0/0 | 756/820 | 92.2% | No target set | [summary](simulation_coverage.csv) |
| State machine, states | Simulation, all configurations | 6/6 | 100% | 0/0 | 6/6 | 100% | No target set | [summary](simulation_coverage.csv) |
| State machine, transitions | Simulation, all configurations | 8/8 | 100% | 0/0 | 8/8 | 100% | No target set | [summary](simulation_coverage.csv) |
| Functional, section 15.3 | Simulation, hit in at least one configuration | 40/40 | 100% | 0/0 | 40/40 | 100% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, base | 8750/9206 | 95.0% | 0/0 | 8750/9206 | 95.0% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, dw1024 | 57469/57924 | 99.2% | 0/0 | 57469/57924 | 99.2% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, id2 | 6445/6654 | 96.9% | 0/0 | 6445/6654 | 96.9% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, macro | 11795/12464 | 94.6% | 0/0 | 11795/12464 | 94.6% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, min | 5861/6088 | 96.3% | 0/0 | 5861/6088 | 96.3% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, rdlim | 8773/9210 | 95.3% | 0/0 | 8773/9210 | 95.3% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, rdprio | 8766/9206 | 95.2% | 0/0 | 8766/9206 | 95.2% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, slots128 | 11948/19448 | 61.4% | 0/0 | 11948/19448 | 61.4% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, wide | 24301/24818 | 97.9% | 0/0 | 24301/24818 | 97.9% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, wrlim | 8758/9210 | 95.1% | 0/0 | 8758/9210 | 95.1% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, wrprio | 8773/9206 | 95.3% | 0/0 | 8773/9206 | 95.3% | No target set | [summary](simulation_coverage.csv) |

## Cover goals

| Goal | Scenario | Step, CFG-MIN | Step, CFG-ID2 |
|---|---|---:|---:|
| `c_tag` | A read request while requests of both directions wait | 6 | 6 |
| `c_cnt` | Both slot tables full | 8 | 12 |
| `c_r_order` | Last beat, third or later, of a read burst returned | 7 | 7 |
| `c_r_err` | Read beat with a device error | 5 | 5 |
| `c_r_ill` | Illegal read burst | 8 | 8 |
| `c_r_overtake` | A later burst of another ID returns first | not applicable | 6 |
| `c_b_order` | Good write burst | 5 | 5 |
| `c_b_err` | Write burst with a device error | 5 | 5 |
| `c_b_ill` | Illegal write burst | 6 | 6 |
| `c_rd_prog` | A read completes after a wait, with more beats pending than slots | 7 | 7 |
| `c_wr_prog` | A write completes after a wait, with more than one burst pending | 7 | 7 |

## Uncovered goals and exclusion decisions

No formal goal is uncovered. The simulation gaps are listed below; every uncovered line, branch, expression and functional point is in [simulation_uncovered.csv](simulation_uncovered.csv). No exclusion is requested: the reasons marked INFERENCE come from reading the RTL and are not proven.

| Point ID(s) and scope | Metric | Requirement or clause | Disposition and reason | Evidence and proof limits | Planned test or alternative coverage | Owner | Expiry | Approver, date and decision |
|---|---|---|---|---|---|---|---|---|
| 8 `default` branches: `arb.sv:181`, `rd_req.sv:284, 333, 378`, `wr_req.sv:307, 358, 400`, `skid.sv:82` | Line, branch | Recovery from unused encodings | INFERENCE: not reachable with a legal parameter and without a fault in a state register | RTL inspection only | None | Not assigned | None | Not applicable, no exclusion |
| `rd_rob.sv:389`, `wr_rob.sv:306` | Line, branch, expression | ID context release | INFERENCE: not reachable. A context is empty and valid only while its burst is pinned, and the last beat that ends the pin fills it again | RTL inspection only | A formal reachability check could prove it | Not assigned | None | Not applicable, no exclusion |
| 64 expression points, most in the slot tables and the arbiter | Expression | Slot tables, arbitration | Open: not analysed one by one | None | Heavier traffic with 128 slots and 8 ID contexts | Not assigned | None | Not applicable, no exclusion |
| COV-004, full read or write table | Functional | REQ-PERF-004 | Open: reached with 2 and 4 slots only (`min`, `id2`, `dw1024`), never with 16 or more. The formal goal `c_cnt` reaches it on 2 and 4 slots | None | Device that holds its responses until both tables are full | Not assigned | None | Not applicable, no exclusion |
| COV-013 write part in `slots128`; COV-008 depth 2 and more in `min` | Functional | REQ-FUNC-018, reordering | `slots128`: open. `min`: cannot occur, a table with 2 slots has at most one older request | None | As above | Not assigned | None | Not applicable, no exclusion |
| Toggle in `slots128`, 61.4% | Toggle | Slot tables with 128 entries | Open: the traffic does not fill the tables | None | As above | Not assigned | None | Not applicable, no exclusion |
| COV-005, 007, 011, 012 | Functional | Section 15.3 | No cover point: section 15.3 names no scenario for them | None | None | Not assigned | None | Not applicable, no exclusion |

## Related files

| File or path | Purpose |
|---|---|
| [axi2tlul_formal_report.md](../verification/docs/axi2tlul_formal_report.md) | Property and requirement verdicts, limits, fault injection |
| [axi2tlul_formal_test_plan.md](../verification/docs/axi2tlul_formal_test_plan.md) | Cover plan and specification traceability |
| [axi2tlul_formal_inventory.csv](../verification/docs/axi2tlul_formal_inventory.csv) | Property and cover inventory |
| [axi2tlul_formal_results.csv](../verification/docs/axi2tlul_formal_results.csv) | One row per result, with the digest of its log |
| [axi2tlul_formal_approval.json](../verification/docs/axi2tlul_formal_approval.json) | Approved plan and file digests |
| [simulation_coverage.csv](simulation_coverage.csv) | Simulation coverage per configuration, type and file |
| [simulation_uncovered.csv](simulation_uncovered.csv) | Uncovered line, branch, expression and functional points |
| [vlsit_run_cov.py](../verification/tests/vlsit_run_cov.py) | Coverage runner |
| [axi2tlul_cov.sv](../verification/env/axi2tlul_cov.sv) | Functional cover points |
