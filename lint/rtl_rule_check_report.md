# RTL rule check

Files: m_vlsit_axi2tlul_arb.sv, m_vlsit_axi2tlul_evt.sv, m_vlsit_axi2tlul_param_chk.sv, m_vlsit_axi2tlul_rd_req.sv, m_vlsit_axi2tlul_rd_rob.sv, m_vlsit_axi2tlul_rsp_dec.sv, m_vlsit_axi2tlul_skid.sv, m_vlsit_axi2tlul_store.sv, m_vlsit_axi2tlul_store_array.sv, m_vlsit_axi2tlul_top.sv, m_vlsit_axi2tlul_wr_req.sv, m_vlsit_axi2tlul_wr_rob.sv

| Level | Rule | File:line | Finding |
|---|---|---|---|
| WARN | R-100 | m_vlsit_axi2tlul_rsp_dec.sv:112 | 'reg_ready' is set to 1 outside reset but never cleared: a set-only register. A pulse needs a per-clock default of 0 before the conditional set; a sticky flag needs the clear condition of the specification; only a flag that the specification clears by reset alone may stay, with that clause named in the report (R-100, R-013) |

Rules failed: none
Rules warned: R-100
Rules clean: ARI-04, ARI-05, CMT-01, CMT-05, COM-02, COM-03, COM-04, COM-06, COM-07, COM-09, COM-10, COM-11, COM-12, COM-13, ENM-01, ENM-03, ENM-04, ENM-05, ENM-06, FIL-01, FIL-02, FIL-03, FIL-04, FIL-05, FIL-06, HIE-01, HIE-02, HIE-03, HIE-05, NAM-07, NAM-08, NAM-09, NAM-TBL, P1, P11, P12, P13, P14, P17, P18, P19, P2, P20, P21, P22, P24, P25, P26, P27, P29, P3, P30, P31, P32, P33, P34, P35, P36, P37, P38, P4, P6, P7, PAR-01, PAR-02, PAR-03, R-019, R-027, R-032, R-035, R-036, R-038, R-071, R-072, SCP-01, SEC-8.1, SEQ-01, TYP-02, TYP-06, TYP-07

## Reason for the R-100 warning

`reg_ready` in `m_vlsit_axi2tlul_rsp_dec.sv` is the register behind `o_tl_d_ready`. It is set to 1 in the first cycle after reset and only the reset clears it. This is what the specification asks for: REQ-IF-006 and ASM-002 say that `o_tl_d_ready` is 1 at all times after reset, because every request already owns a slot for its response. A clear condition would let the bridge stall channel D, which the specification does not allow. R-100 accepts such a flag when the clause is named here. It is not a waiver of a defect, and the RTL stays as it is.
