# Coverage report: AXI2TLUL bridge

| Field | Value |
|---|---|
| Design and revision | `m_vlsit_axi2tlul_top`, simulation: RTL of revision 2e53aba (all 17 bugs closed; unchanged since d1d5256) with the testbench that has the COL-011 and COL-014 tests; formal cover goals: RTL with the BUG-004 change (DEC-028) |
| Formal scope | SymbiYosys, yosys 0.72+51, `smtbmc bitwuzla`; bound 20 cycles; start state: reset in the first cycle; the 11 assumptions of the formal plan; 11 cover goals |
| Simulation scope | Verilator 5.055, testbench `tb_axi2tlul`, 11 configurations, seeds 1 to 3, 33 of 33 runs pass |
| Exclusion decision | No exclusion requested or approved |

Simulation code and functional coverage were measured again on 2026-12-30, after the directed tests for COL-011 and COL-014 were added. The RTL did not change. The project has no coverage target, so this report gives the figures and the gaps, not a pass or a fail.

**Change against the measurement of 2026-12-29 (d1d5256).** Eight more expression points are covered, four in `rd_rob.sv` and four in `wr_rob.sv`. Line, branch, state-machine and functional totals are the same. The new tests shift the random traffic, so toggle coverage moves in both directions: `macro` fell from 94.5% to 92.3% (read data bits in `rd_rob.sv`), `slots128` rose from 62.5% to 63.0%, the other configurations changed by at most 0.1 points.

## Calculation method

- Point: one cover goal in one configuration. `c_r_overtake` exists only in CFG-ID2, because CFG-MIN has one ID context per direction.
- Hit: the solver found a trace from the start state that reaches the goal, under the assumptions of its group.
- Before exclusions: `hit / total × 100%`. After exclusions: `(hit − excluded_hit) / (total − excluded_total) × 100%`. No point is excluded, so both are equal.
- Simulation: a point is a file, line, column, type and name. Line, branch, expression and state-machine points are merged over all configurations. Toggle and functional points are counted per configuration, because their number depends on the parameters. Only the design files and the cover file are measured, not the testbench. A failed run does not count.
- A reached goal shows that a scenario is possible. It does not show that the design is correct; the assertion verdicts are in the formal report.

## Coverage before and after exclusions

| Metric | Scope | Raw hit / raw total | Raw % | Approved excluded hit / total | Adjusted hit / adjusted total | Adjusted % | Target and status | Evidence |
|---|---|---:|---:|---:|---:|---:|---|---|
| Formal cover goals | CFG-MIN | 10/10 | 100% | 0/0 | 10/10 | 100% | All reached: met | [results](../verification/docs/axi2tlul_formal_results.csv), run `bug004/min_cover` |
| Formal cover goals | CFG-ID2 | 11/11 | 100% | 0/0 | 11/11 | 100% | All reached: met | [results](../verification/docs/axi2tlul_formal_results.csv), run `bug004/id2_cover` |
| Line | Simulation, all configurations | 284/294 | 96.6% | 0/0 | 284/294 | 96.6% | No target set | [summary](simulation_coverage.csv) |
| Branch | Simulation, all configurations | 234/244 | 95.9% | 0/0 | 234/244 | 95.9% | No target set | [summary](simulation_coverage.csv) |
| Expression | Simulation, all configurations | 759/820 | 92.6% | 0/0 | 759/820 | 92.6% | No target set | [summary](simulation_coverage.csv) |
| State machine, states | Simulation, all configurations | 6/6 | 100% | 0/0 | 6/6 | 100% | No target set | [summary](simulation_coverage.csv) |
| State machine, transitions | Simulation, all configurations | 8/8 | 100% | 0/0 | 8/8 | 100% | No target set | [summary](simulation_coverage.csv) |
| Functional, section 15.3 | Simulation, hit in at least one configuration | 40/40 | 100% | 0/0 | 40/40 | 100% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, base | 9543/10026 | 95.2% | 0/0 | 9543/10026 | 95.2% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, dw1024 | 61873/62380 | 99.2% | 0/0 | 61873/62380 | 99.2% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, id2 | 7203/7454 | 96.6% | 0/0 | 7203/7454 | 96.6% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, macro | 12554/13608 | 92.3% | 0/0 | 12554/13608 | 92.3% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, min | 6609/6878 | 96.1% | 0/0 | 6609/6878 | 96.1% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, rdlim | 9563/10030 | 95.3% | 0/0 | 9563/10030 | 95.3% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, rdprio | 9552/10026 | 95.3% | 0/0 | 9552/10026 | 95.3% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, slots128 | 12814/20336 | 63.0% | 0/0 | 12814/20336 | 63.0% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, wide | 26607/27098 | 98.2% | 0/0 | 26607/27098 | 98.2% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, wrlim | 9555/10030 | 95.3% | 0/0 | 9555/10030 | 95.3% | No target set | [summary](simulation_coverage.csv) |
| Toggle | Simulation, wrprio | 9555/10026 | 95.3% | 0/0 | 9555/10026 | 95.3% | No target set | [summary](simulation_coverage.csv) |

## Cover goals

| Goal | Scenario | Step, CFG-MIN | Step, CFG-ID2 |
|---|---|---:|---:|
| `c_tag` | A read request while requests of both directions wait | 8 | 8 |
| `c_cnt` | Both slot tables full | 10 | 14 |
| `c_r_order` | Last beat, third or later, of a read burst returned | 10 | 9 |
| `c_r_err` | Read beat with a device error | 7 | 7 |
| `c_r_ill` | Illegal read burst | 9 | 9 |
| `c_r_overtake` | A later burst of another ID returns first | not applicable | 8 |
| `c_b_order` | Good write burst | 7 | 7 |
| `c_b_err` | Write burst with a device error | 7 | 7 |
| `c_b_ill` | Illegal write burst | 7 | 7 |
| `c_rd_prog` | A read completes after a wait, with more beats pending than slots | 8 | 8 |
| `c_wr_prog` | A write completes after a wait, with more than one burst pending | 7 | 7 |

## Uncovered goals and exclusion decisions

No formal goal is uncovered. The simulation gaps are listed below; every uncovered line, branch, expression and functional point is in [simulation_uncovered.csv](simulation_uncovered.csv). No exclusion is requested: the reasons marked INFERENCE come from reading the RTL and are not proven.

| Point ID(s) and scope | Metric | Requirement or clause | Disposition and reason | Evidence and proof limits | Planned test or alternative coverage | Owner | Expiry | Approver, date and decision |
|---|---|---|---|---|---|---|---|---|
| 8 `default` branches: `arb.sv:181`, `rd_req.sv:284, 333, 378`, `wr_req.sv:308, 359, 401`, `skid.sv:84` | Line, branch | Recovery from unused encodings | INFERENCE: not reachable with a legal parameter and without a fault in a state register | RTL inspection only | None | Not assigned | None | Not applicable, no exclusion |
| `rd_rob.sv:389`, `wr_rob.sv:306` | Line, branch, expression | ID context release | INFERENCE: not reachable. A context is empty and valid only while its burst is pinned, and the last beat that ends the pin fills it again | RTL inspection only | A formal reachability check could prove it | Not assigned | None | Not applicable, no exclusion |
| 61 expression points, most in the slot tables and the arbiter | Expression | Slot tables, arbitration | Open: not analysed one by one | None | Heavier traffic with 128 slots and 8 ID contexts | Not assigned | None | Not applicable, no exclusion |
| COV-004, full read or write table | Functional | REQ-PERF-004 | Open: both tables are reached with 2 and 4 slots (`min`, `id2`, `dw1024`). With 16 slots only the write table is reached, in `rdprio`; never the read table. With 128 slots neither is reached. The formal goal `c_cnt` reaches it on 2 and 4 slots | None | Device that holds its responses until both tables are full | Not assigned | None | Not applicable, no exclusion |
| COV-013 write part in `slots128`; COV-008 depth 2 and more in `min` | Functional | REQ-FUNC-018, reordering | `slots128`: open. `min`: cannot occur, a table with 2 slots has at most one older request | None | As above | Not assigned | None | Not applicable, no exclusion |
| Toggle in `slots128`, 63.0% | Toggle | Slot tables with 128 entries | Open: the traffic does not fill the tables | None | As above | Not assigned | None | Not applicable, no exclusion |
| COV-005, 007, 011, 012 | Functional | Section 15.3 | No cover point: section 15.3 names no scenario for them | None | None | Not assigned | None | Not applicable, no exclusion |

## Collision cases of section 10.4 closed by directed tests

These cases have no cover point; the check counts below show that they were reached. Each check was exercised twice (read and write) in every one of the 33 runs, without a failure.

| Case | Test and check | Fault injection |
|---|---|---|
| COL-011: `d_error` and a wrong opcode in one channel-D beat | `err_and_opcode`, REL-29 | 3 of 3 injected faults caught |
| COL-014: stray response for a slot that is allocated at the same edge | `stray_at_alloc`, REL-30 | 2 of 2 injected faults caught |

The later case of COL-014, a stray response after the allocation, is accepted as the response of the slot. This is the documented limit of DEC-026.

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
