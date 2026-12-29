# Verification of m_vlsit_axi2tlul_top

Simulation with iverilog (`-g2012 -DVLSIT_SYNTHESIS`). Other evidence has its own report:

| Evidence | Report | How to run |
|---|---|---|
| Formal proofs (tags, slot count, order per ID, progress) | `axi2tlul_formal_report.md` | `../tests/vlsit_run_formal.py` |
| Code and functional coverage | `../../coverage/coverage_report.md` | `../tests/vlsit_run_cov.py` |
| Synthesis and static timing estimate at 800 MHz with a generated library, not sign-off | `../../synth/timing_report.md` | `../../synth/vlsit_run_synth.py` |

There is no CDC check, because the IP has one clock.

The layout follows the IP rules of `VLSIT_OPEN_IP_CORE/README.md`: sources in `env/` and `tests/`, runs in `sim/`, documents flat in this folder.

## Files

| File | Purpose |
|---|---|
| `../env/tb_axi2tlul.sv` | Self-checking testbench: AXI4 manager model, TL-UL device model with random delay and reordering, scoreboard, directed phases (latency, burst continuity, arbitration order, wrong opcode, orphan response, reset in traffic), random batches, and a scenario mode that drives the inputs of a specification figure |
| `../tests/axi2tlul_checks.sv` | Protocol and requirement assertions (clocked check tasks with hit and fail counters); every assertion must fire at least once (rule R-025) |
| `../tests/vlsit_run_sim.py` | Runner: `regress` (11 configurations x seeds, after a check of `lint/filelist_lint.f`), `params` (29 illegal parameter sets that have to stop the build, 3 legal edge sets that have to build), `scenarios` (19 figures of the specification compared cycle by cycle), `mutants` (33 RTL mutants) |
| `../sim/axi2tlul_logs/` | Logs and diffs of the last runner run; `mutation_result.md` lists the mutants. Created by the runner, not stored in the repository |
| `../sim/axi2tlul_waveforms/` | Simulated waveforms of the scenarios (VCD, WaveJSON, SVG), written by `scenarios` |
| `waveform_compare.md` | Comparison of the simulated waveforms with the specification figures (written by `scenarios`) |
| `../sim/make_verify/` | Output of `make verify` (compiled model and log). Created by `make`, not stored in the repository |

## Run

Put `C:\Tools\oss-cad-suite\bin` and `lib` on `PATH`, then, from the IP folder:

```bash
make verify                                   # base configuration, one seed
python verification/tests/vlsit_run_sim.py regress --seeds 1,2,3
python verification/tests/vlsit_run_sim.py params
python verification/tests/vlsit_run_sim.py scenarios
python verification/tests/vlsit_run_sim.py mutants
```

A run passes when `assertion failures: 0, assertions never exercised: 0` and the line `PASS tb_axi2tlul` are printed.

## Configurations

`base` (default), `wide` (DW 256, AW 40, NRD 32), `macro` (storage macro option, DW 64, NRD 64), `min` (2 slots, 1 ID, `a_source` 2 bits), `id2` (4 slots, 2 ID contexts), `rdprio`, `wrprio` (arbitration modes), `rdlim`, `wrlim` (priority modes with `PARA_ARB_LIMIT` 3 and 2), `dw1024` (NRD 4), `slots128` (128 slots per direction).

## Testbench notes

- Burst continuity (REL-12) depends on the slot count: a burst needs one free read slot per beat, so the burst length is 8 beats for NRD >= 8, 4 beats for NRD >= 4, and 2 beats below that; two bursts back to back are checked for NRD >= 16.
- Event counting is per output: `o_evt_axi_err_rd` for illegal AR, `o_evt_axi_err_wr` for illegal AW and WLAST mismatch (DEC-021).
- The tags (`a_source`) seen in the figures are the ones of the lowest-free-slot allocation (DEC-020).
- Directed test of phase 1 (assertions TL-28 and REL-13, BUG-001): `instr_access` sends a full and a partial write with AWPROT[2] = 1 and a read with ARPROT[2] = 1. The device model has the rule of OpenTitan `tlul_err`: a Put with `instr_type` True gets `d_error` and does not change the memory. The writes have to get OKAY and change the memory; the Get has to carry `instr_type` True. The injected bug `put_instr_true` checks that the test finds the error.
- Directed test of phase 3b (assertion REL-22, BUG-002): `bridge_only_reset` resets the bridge while the device still owes two read responses. With the drain of DEC-026 both old responses give one orphan pulse each and the next read gets its own data. The run `+TEST=stale_alias` of the compiled testbench skips the drain and shows the documented limit: the new read is answered by the old response. It is not part of the regression.
- Directed test of phase 3b (assertion REL-23, BUG-003): `wlast_events` sends seven write bursts of four beats with correct and wrong WLAST patterns, legal and illegal, and counts the cycles of `o_evt_axi_err_wr`: exactly one per faulty burst, none for a correct one. The random batches use three wrong WLAST patterns and expect the same number. The injected bug `wlast_event_repeated` checks the test.
- Directed test of phase 3 (assertion REL-29, COL-011): `err_and_opcode` gives the first beat of a two-beat read and of a two-beat write `d_error` and a wrong opcode together. Expected: one SLVERR, one `o_evt_bad_resp` pulse in the next cycle, no orphan pulse, and a correct second read beat. The injected bugs `bad_event_masked_by_error`, `read_error_causes_xor` and `write_error_causes_xor` check the test.
- Directed test of phase 3 (assertion REL-30, COL-014): `stray_at_alloc` presents a response with the tag of slot 0 in the cycle in which the idle bridge allocates this slot, one cycle after the AR (AW) handshake. Expected: one orphan pulse in the next cycle, and the slot completes with its own later response. The injected bugs `read_stray_taken_at_alloc` and `write_stray_taken_at_alloc` check the test. The later case of COL-014 (a stray response after the allocation) is the limit of DEC-026 and is shown by `+TEST=stale_alias`.
- Ignored inputs (REQ-FUNC-011, REQ-FUNC-012, REQ-IF-007, BUG-008): AxLOCK, AxCACHE, AxQOS, AxREGION, `d_param`, `d_size`, `d_sink` and `d_user` are random in every transfer and stable while it is stalled. The scoreboard shows that they have no effect. The scenario mode keeps them at 0.
- Addresses use all bits of `PARA_ADDR_W`. The memory of the device model has 1 MB and uses address bits 19 to 0; the bits above are compared on every request (REL-01, REL-02).
- Phase 4b sends bursts of 256 beats that end exactly at a 4 KB boundary; the first write burst ends at the top of the address space.
- Reset in traffic (REL-14, REL-24, REL-25) runs twice, with a paused and with an answering device: every output is 0 in reset, the ready outputs are 0 in cycle 1 and 1 from cycle 2 after the release, and each response that the device still owes gives exactly one orphan pulse.
- REL-26 fails when the planned stimulus was not reached: both values of every ignored input bit and of every address bit above 19, all AxPROT values, and legal 256-beat bursts in both directions.
- Directed tests of phase 3b (assertions REL-16 to REL-19): `id_overtake` (two IDs, the device answers the newest request first: the second ID overtakes with two contexts, the order is kept with one), `ctx_exhaust` (NIDR + 1 IDs while the device is paused: only NIDR requests leave, then every burst completes), `cycle1_beat` (a channel-D beat in the first cycle after reset gives one orphan pulse). The device model has two knobs for them, `dev_pause` and `dev_rev`; they are 0 in the random batches, so the random sequences did not change.
- Request latency is 3 cycles (REQ-PERF-001, DEC-028). `slot_rate` (REL-27, REQ-PERF-003, 004) sends one 32-beat burst per direction with 0 and 3 extra device cycles and compares the rate with min(1, slots / (4 + k)). The device model answers one cycle later than the ideal device of the specification, so the check uses k + 1. The injected bugs `rd_request_slot_not_kept`, `wr_request_data_not_kept`, `slice_second_beat_lost` and `slice_bubble` test the register slices.
- `burst_rate` (REL-28, REQ-PERF-003, 005, REQ-FUNC-020, BUG-012) sends four consecutive read bursts of 8, 12 and 16 beats with 1, 4 and 8 extra device cycles, and of 13 beats with 1. It compares the cycle of every request with the times that follow from the slot rules of section 13 of the specification and prints the measured burst period.
- Arbitration (REQ-FUNC-013, 014, 021, DEC-023) is checked by `arb_order` (REL-15): 8 read and 8 write requests in a tie, the expected order is computed in the testbench from the specification (mode 0 alternates; mode 1 or 2 grants the preferred direction, except every (N+1)th tie when `PARA_ARB_LIMIT` = N above 0).
- A read beat that completes with SLVERR carries RDATA 0 (DEC-022, REL-20); the device model returns all ones on a read error, so a forwarded value is detected.
- A channel-D beat counts only when `i_tl_d_valid` and `o_tl_d_ready` are both 1 (REQ-RESET-003, REQ-ERR-005).
