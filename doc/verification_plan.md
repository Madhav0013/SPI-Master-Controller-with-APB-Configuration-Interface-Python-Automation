# Verification Plan: SPI Master with APB Configuration

## 1. DUT Description

Dual-protocol IP block containing:
- APB slave interface for configuration register access
- SPI master interface for serial data transmission/reception

Configuration is written via APB. Once CTRL.enable=1 and CTRL.start=1,
the SPI master reads TX_DATA from the register file and performs a
full SPI transaction (8/16/32 bit) on the external SPI pins.
Received data is captured into RX_DATA and can be read back via APB.

## 2. Features to Verify

| ID | Feature | Priority | Description |
|----|---------|----------|-------------|
| F1 | APB write to all config registers | High | Write CTRL, CLK_DIV, TX_DATA; read back |
| F2 | APB read of status registers | High | Read STATUS, RX_DATA |
| F3 | APB PSLVERR on invalid address | High | Access unmapped address |
| F4 | SPI Mode 0 transaction | High | CPOL=0, CPHA=0, verify SCLK and MOSI timing |
| F5 | SPI Mode 1 transaction | High | CPOL=0, CPHA=1 |
| F6 | SPI Mode 2 transaction | High | CPOL=1, CPHA=0 |
| F7 | SPI Mode 3 transaction | High | CPOL=1, CPHA=1 |
| F8 | Variable clock divider | Medium | Try CLK_DIV values 2, 4, 8, 16, 32 |
| F9 | MSB-first vs LSB-first | Medium | Verify bit ordering |
| F10 | RX_DATA capture | High | Slave drives MISO; verify RX_DATA matches |
| F11 | STATUS.busy during transaction | Medium | busy=1 while transmitting |
| F12 | STATUS.done after completion | High | done=1 when transaction finishes |
| F13 | Back-to-back transactions | Medium | Multiple transactions without config change |
| F14 | Reset during transaction | Low | Assert reset mid-transaction |

## 3. Testbench Architecture

```
┌────────────────────────────────────────────────────────────┐
│                     spi_apb_base_test                       │
│  ┌──────────────────────────────────────────────────────┐  │
│  │                  spi_apb_env                          │  │
│  │  ┌──────────────┐              ┌──────────────┐      │  │
│  │  │  apb_agent   │              │  spi_agent   │      │  │
│  │  │  (active)    │              │  (passive +  │      │  │
│  │  │  drv+mon+sqr │              │   responder) │      │  │
│  │  └──────┬───────┘              └──────┬───────┘      │  │
│  │         │                             │              │  │
│  │         └──────┬──────────────────────┘              │  │
│  │                │                                     │  │
│  │         ┌──────┴─────────┐                           │  │
│  │         │  scoreboard    │                           │  │
│  │         │  (ref model)   │                           │  │
│  │         └────────────────┘                           │  │
│  │         ┌────────────────┐                           │  │
│  │         │  coverage      │                           │  │
│  │         └────────────────┘                           │  │
│  └──────────────────────────────────────────────────────┘  │
└─────────────┬──────────────────────────┬───────────────────┘
              │ apb_vif                  │ spi_vif
┌─────────────┴──────────────────────────┴───────────────────┐
│                       tb_top (module)                       │
│                                                              │
│   ┌─────────┐                                                │
│   │ apb_if  │──────┐                                         │
│   └─────────┘      │                                         │
│                    ▼                                         │
│            ┌──────────────┐      ┌─────────┐                 │
│            │   DUT:       │──────│ spi_if  │                 │
│            │ spi_master_  │      └─────────┘                 │
│            │  apb_slave   │                                  │
│            └──────────────┘                                  │
│                                                              │
│   Clock gen + reset gen + SVA assertions                     │
└──────────────────────────────────────────────────────────────┘
```

Note: `spi_agent` is passive (monitor-only on SPI bus) with a
responder task that drives MISO based on a programmable shift register.
This simulates an SPI slave device without needing a full UVM slave agent.

## 4. Functional Coverage Plan

### 4.1 Covergroups

| Covergroup | Coverpoints | Target |
|------------|-------------|--------|
| apb_reg_cg | Addr bin per register, rw, resp | 100% |
| spi_mode_cg | CPOL × CPHA (4 modes) | 100% |
| spi_clk_div_cg | Divider values {2, 4, 8, 16, 32, other} | 100% |
| spi_data_cg | Data patterns (all 0, all 1, alternating, random) | 90% |
| cross_protocol_cg | APB reg write × SPI transaction × mode | 80% |

### 4.2 Code Coverage Targets
- Statement coverage: >95%
- Branch coverage: >90%
- FSM state coverage: 100%

## 5. SVA Assertion Plan

### APB assertions
| ID | Property |
|----|----------|
| A1 | PSEL stable until PREADY |
| A2 | PENABLE follows PSEL by one cycle |
| A3 | PADDR stable during access phase |
| A4 | PWDATA stable during write access phase |
| A5 | No X/Z on control signals when PSEL asserted |

### SPI assertions
| ID | Property |
|----|----------|
| A6 | SS_N deasserted when idle |
| A7 | SCLK frequency matches CLK_DIV configuration |
| A8 | MOSI transitions align with CPHA setting |
| A9 | Exactly N SCLK edges per N-bit transaction |
| A10 | SS_N asserts before first SCLK edge |
| A11 | SS_N deasserts after last SCLK edge |

## 6. Test Plan

| Test | Type | Description |
|------|------|-------------|
| spi_apb_smoke_test | Directed | Write/read one APB reg |
| spi_apb_all_regs_test | Directed | Exercise all APB registers |
| spi_apb_pslverr_test | Directed | PSLVERR on invalid APB addr |
| spi_mode0_test | Directed | Full transaction in Mode 0 |
| spi_mode1_test | Directed | Full transaction in Mode 1 |
| spi_mode2_test | Directed | Full transaction in Mode 2 |
| spi_mode3_test | Directed | Full transaction in Mode 3 |
| spi_clkdiv_test | Directed | Varying clock dividers |
| spi_b2b_test | Directed | Back-to-back transactions |
| spi_random_test | Random | 200+ random transactions covering all modes |
