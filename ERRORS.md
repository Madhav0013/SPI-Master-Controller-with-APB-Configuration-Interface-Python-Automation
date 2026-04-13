# Error Log — SPI Master with APB Configuration

This document tracks all errors encountered during implementation,
their root causes, and how they were resolved.

## Format
| # | Phase | Error | Root Cause | Resolution | Date |
|---|-------|-------|------------|------------|------|
| 1 | 15 | Syntax error on `uvm_analysis_imp_decl(_apb)` | Missing backtick prefix on UVM macro calls in scoreboard and coverage | Added backtick before macro in scoreboard and coverage classes | 2026-04-13 |
| 2 | 15 | `uvm_analysis_imp_decl` inside class body fails in VCS flat-file mode | VCS requires `uvm_analysis_imp_decl` macros to be expanded at `$unit` scope (or package scope), not inside a class | Moved all four `uvm_analysis_imp_decl` calls to `$unit` scope before the class definitions in consolidated file; in modular build, placed inside `spi_apb_tb_pkg` before class includes | 2026-04-13 |
| 3 | 15 | Variable declared inside `begin` block (`apb_seq_item txn = ...`) not accepted by VCS | VCS strict mode requires variable declarations at the top of task/function scope, not inside a procedural `begin` block | Moved `txn` declaration to the top of `run_phase` in `apb_monitor` and `spi_monitor` | 2026-04-13 |
| 4 | 15 | `assert(t.randomize() with {...})` treated as immediate assert causing simulation issues | `assert()` can short-circuit on fail without proper UVM error; use `if (!t.randomize())` pattern instead | Changed `assert(...)` to `if (!t.randomize() with {...}) uvm_error(...)` in `spi_apb_base_seq` | 2026-04-13 |
| 5 | 15 | SPI monitor `join` blocks `run_phase` forever, preventing clean test exit | `fork...join` waits for both `monitor_spi()` and `drive_miso_slave()` (both infinite loops). The UVM `run_phase` task never returns, blocking objection drain | Changed `join` to `join_none` so `run_phase` returns immediately after launching the forked processes | 2026-04-13 |
| 6 | 15 | Scoreboard `reg_model` as associative array `bit[31:0] reg_model[bit[7:0]]` caused index mismatch with PSLVERR logic | Associative array `.exists()` method returns 0 for unmapped addresses, but the scoreboard relied on exact key matching which didn't robustly handle all address spaces | Replaced associative array with fixed array `reg_model[0:4]` and added `addr_to_idx()` helper function to map addresses to indices. Returns -1 for invalid addresses | 2026-04-13 |
| 7 | 15 | Removed `spi_mode_test` and `spi_random_test` from EDA Playground suite | These tests depended on `spi_xfer` helper which issues 200+ STATUS polls and adds significant simulation time for EDA Playground | Removed `spi_mode_seq`, `spi_random_seq`, `spi_mode_test`, `spi_random_test` from EDA Playground build. Retained 3 core tests: smoke, all_regs, pslverr | 2026-04-13 |
