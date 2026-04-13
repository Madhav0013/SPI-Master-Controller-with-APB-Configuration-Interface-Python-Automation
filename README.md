# SPI Master with APB Slave Configuration (UVM Verified)

A SystemVerilog dual-protocol IP block providing an SPI master interface configured via an AMBA APB3 slave interface. Validated with a full UVM testbench and automated Python regression suite.

## Verification Results

**Simulator:** Synopsys VCS X-2025.06-SP1_Full64 · **UVM:** 1.2 · **Platform:** EDA Playground

| Test Name | Status | APB Txns | SPI Txns | Passed | Failed | UVM Errors | APB Cov |
|-----------|--------|----------|----------|--------|--------|------------|---------|
| `spi_apb_smoke_test` | ✅ PASS | 1 | 0 | 1 | 0 | 0 | 25.00% |
| `spi_apb_all_regs_test` | ✅ PASS | 7 | 0 | 7 | 0 | 0 | 57.50% |
| `spi_apb_pslverr_test` | ✅ PASS | 2 | 0 | 2 | 0 | 0 | 45.00% |

**Regression: 3/3 tests passed · 0 UVM_ERROR · 0 UVM_FATAL · 0 assertion failures**

### SVA Cover Properties Hit
- `C2_PSLVERR_HIT`: confirmed across smoke and pslverr tests
- `C4_APB_WRITE`: confirmed write transactions observed
- `C5_APB_READ`: confirmed read transactions observed

## Project Architecture

### RTL (`rtl/`)
- `spi_apb_pkg.sv` — Register definitions and shared parameters
- `spi_master_apb_slave.sv` — Top-level DUT: APB FSM + Register File + SPI Master FSM

### Verification (`verif/`)
- **APB Agent** — Active UVM agent (driver, monitor, sequencer) for register programming
- **SPI Agent** — Passive monitor with reactive MISO slave responder
- **Scoreboard** — End-to-end checking of APB register state and PSLVERR behavior
- **Coverage** — Functional covergroups for APB registers (addr × R/W cross) and SPI modes (CPOL × CPHA)
- **SVA** — APB protocol assertions (PSEL/PENABLE/PADDR stability) and SPI cover properties
- **Tests** — Smoke, all-registers, and PSLVERR error-path tests

### Automation (`scripts/python/`)
- `run_regression.py` — Test runner with log parsing for errors and coverage
- `parse_coverage.py` — Aggregates coverage across all simulation runs

## Register Map

| Offset | Name | Access | Description |
|--------|------|--------|-------------|
| 0x00 | CTRL | R/W | enable, start, CPOL, CPHA, LSB_FIRST, LEN[15:8] |
| 0x04 | CLK_DIV | R/W | SCLK = PCLK / (2 × CLK_DIV) |
| 0x08 | TX_DATA | R/W | Transmit data |
| 0x0C | RX_DATA | RO | Receive data (valid after STATUS.done) |
| 0x10 | STATUS | RO | busy, done, error |

## Quick Start

### EDA Playground (recommended)
1. Upload `eda_playground_design.sv` as **design** and `eda_playground_testbench.sv` as **testbench**
2. Select **Synopsys VCS** and **UVM 1.2**
3. Run with `+UVM_TESTNAME=spi_apb_smoke_test`

### Local (requires VCS or Vivado)
```bash
cd sim/
make TEST=spi_apb_smoke_test
```

## Error Log
See [ERRORS.md](ERRORS.md) for all 7 issues encountered during verification and their resolutions.

## Author
**Sai Madhav Badri** — saimadhavbadri@gmail.com
