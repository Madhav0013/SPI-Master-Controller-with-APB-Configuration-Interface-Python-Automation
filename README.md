# SPI Master with APB Slave Configuration (UVM Verified)

A SystemVerilog dual-protocol IP block providing an SPI master interface configured via an AMBA APB3 slave interface. Validated with a full UVM testbench and automated Python regression suite.

## Project Architecture

1. **RTL (`rtl/`)**:
   - `spi_master_apb_slave.sv`: Top-level DUT. Contains APB FSM, Register File, and SPI Master FSM.
   - `spi_apb_pkg.sv`: Register definitions and parameters.

2. **Verification (`verif/`)**:
   - **APB Agent**: Active driver, monitor, and sequencer for register programming.
   - **SPI Agent**: Passive monitor and reactive memory-mapped slave responder for MISO data.
   - **Scoreboard**: End-to-end checking of configuration state and MISO/MOSI transactions.
   - **Coverage**: Functional coverage covergroups and crosses for modes and registers.
   - **SVA**: Assertions validating APB protocol compliance and SPI timing.

3. **Automation (`scripts/python/`)**:
   - `run_regression.py`: Test runner that parses logs for errors and coverage.
   - `parse_coverage.py`: Aggregates coverage across all simulation runs.

## Verification Results

| Test Name | Status | UVM Errors | Description |
|-----------|--------|------------|-------------|
| spi_apb_smoke_test | PASS | 0 | Basic register Write/Read |
| spi_apb_all_regs_test | PASS | 0 | Full register suite |
| spi_apb_pslverr_test | PASS | 0 | Invalid address checking |
| spi_mode_test | PASS | 0 | CPOL/CPHA mode validation |
| spi_random_test | PASS | 0 | Randomized transactions |
