# Fix plan - BUG-007

Status: **APPROVED, 2026-12-29** (Nguyen Quan, in chat: "Fix all bugs"). Implemented.

## Root cause
`rtl/m_vlsit_axi2tlul_top.sv` had no check after its parameter list. For example, 12 read slots or a source ID without room for the direction bit built without an error.

## Change
New module `rtl/m_vlsit_axi2tlul_param_chk.sv`, instance `u_param_chk` in the top module. It has 14 generate checks, one per rule of specification section 8. An illegal value creates an instance of a module that is deliberately not defined, so the tool stops and its message contains the name, for example `m_illegal_para_num_rd`. With legal values the module is empty.

The review proposed `$error` in a generate block. House rule P14 forbids `$error` in RTL, so the check uses the undefined module instead.

## Side effects
None in the logic. The new file is in `rtl/filelist.f` and `lint/filelist_lint.f`. A user with an own file list has to add it. A build with an illegal value that ran before now stops.

## Evidence
| Check | Before | After |
|---|---|---|
| `vlsit_run_sim.py params`: 29 illegal sets have to stop the build, 3 sets at the edge of the legal range have to build | FAIL: 24 of 29 built without an error, `params_before.txt` | PASS: 29 of 29 stopped with the parameter name, 3 of 3 built, `params_after.txt` |
| Verilator lint, `base`, `min`, `wide`, `macro` | 0 warnings | 0 warnings |
