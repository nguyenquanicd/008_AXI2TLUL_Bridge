# Coverage report: AXI2TLUL bridge

| Field | Value |
|---|---|
| Design and revision | `m_vlsit_axi2tlul_top`, RTL and specification of commit c24a09e |
| Formal scope | SymbiYosys, yosys 0.72+51, `smtbmc bitwuzla`; bound 40 cycles; start state: reset in the first cycle; the 11 assumptions of the formal plan; 11 cover goals |
| Exclusion decision | No exclusion requested or approved |

**Only formal cover goals are measured. Simulation code coverage and functional coverage do not exist yet**, so this report does not close the coverage part of BUG-009.

## Calculation method

- Point: one cover goal in one configuration. `c_r_overtake` exists only in CFG-ID2, because CFG-MIN has one ID context per direction.
- Hit: the solver found a trace from the start state that reaches the goal, under the assumptions of its group.
- Before exclusions: `hit / total × 100%`. After exclusions: `(hit − excluded_hit) / (total − excluded_total) × 100%`. No point is excluded, so both are equal.
- A reached goal shows that a scenario is possible. It does not show that the design is correct; the assertion verdicts are in the formal report.

## Coverage before and after exclusions

| Metric | Scope | Raw hit / raw total | Raw % | Approved excluded hit / total | Adjusted hit / adjusted total | Adjusted % | Target and status | Evidence |
|---|---|---:|---:|---:|---:|---:|---|---|
| Formal cover goals | CFG-MIN | 10/10 | 100% | 0/0 | 10/10 | 100% | All reached: met | [results](../verification/docs/axi2tlul_formal_results.csv), run `min_cover` |
| Formal cover goals | CFG-ID2 | 11/11 | 100% | 0/0 | 11/11 | 100% | All reached: met | [results](../verification/docs/axi2tlul_formal_results.csv), run `id2_cover` |
| Line, branch, toggle, state machine | Simulation | not measured | not measured | 0/0 | not measured | not measured | Open, BUG-009 | No coverage run exists |
| Functional coverage | Simulation | not measured | not measured | 0/0 | not measured | not measured | Open, BUG-009 | No coverage run exists |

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

No formal goal is uncovered. No exclusion is requested.

| Point ID(s) and scope | Metric | Requirement or clause | Disposition and reason | Evidence and proof limits | Planned test or alternative coverage | Owner | Expiry | Approver, date and decision |
|---|---|---|---|---|---|---|---|---|
| All simulation points | Code and functional coverage | All requirements with SIM evidence | Open: not measured | None | Coverage run of the simulation regression | Not assigned | None | Not applicable, no exclusion |

## Related files

| File or path | Purpose |
|---|---|
| [axi2tlul_formal_report.md](../verification/docs/axi2tlul_formal_report.md) | Property and requirement verdicts, limits, fault injection |
| [axi2tlul_formal_test_plan.md](../verification/docs/axi2tlul_formal_test_plan.md) | Cover plan and specification traceability |
| [axi2tlul_formal_inventory.csv](../verification/docs/axi2tlul_formal_inventory.csv) | Property and cover inventory |
| [axi2tlul_formal_results.csv](../verification/docs/axi2tlul_formal_results.csv) | One row per result, with the digest of its log |
| [axi2tlul_formal_approval.json](../verification/docs/axi2tlul_formal_approval.json) | Approved plan and file digests |
