# Design Specification: SPI Master with APB Configuration

## 1. APB Interface (AMBA APB3 subset)

| Signal | Direction | Width | Description |
|--------|-----------|-------|-------------|
| pclk | input | 1 | Bus clock |
| presetn | input | 1 | Active-low async reset |
| psel | input | 1 | Peripheral select |
| penable | input | 1 | Transfer enable |
| pwrite | input | 1 | 1=write, 0=read |
| paddr | input | APB_ADDR_WIDTH | Address |
| pwdata | input | APB_DATA_WIDTH | Write data |
| prdata | output | APB_DATA_WIDTH | Read data |
| pready | output | 1 | Transfer ready |
| pslverr | output | 1 | Slave error |

### APB Transfer Protocol
1. IDLE: psel=0, penable=0
2. SETUP: psel=1, penable=0 (one cycle)
3. ACCESS: psel=1, penable=1 (until pready=1)
4. Back to IDLE after transfer

## 2. SPI Master Interface

| Signal | Direction | Description |
|--------|-----------|-------------|
| sclk | output | SPI clock, derived from pclk / (2*CLK_DIV) |
| mosi | output | Master data out |
| miso | input | Master data in |
| ss_n | output | Slave select, active low |

## 3. Internal Architecture

```
   APB FSM          Register File       SPI FSM             SPI Shifter
   ────────         ─────────────       ────────            ──────────
   IDLE ─┐          CTRL (R/W)          IDLE ─┐             shift_reg[31:0]
   SETUP │          CLK_DIV (R/W)       START │ ← rising edge of
   ACCESS│          TX_DATA (R/W)       XFER  │   CTRL.start bit
         └──── r/w ─► RX_DATA (RO)      DONE ─┘
                     STATUS (RO)
                                        ──────┐
                                              ▼
                                        SPI pins (sclk, mosi, miso, ss_n)
```

## 4. Register Bit Definitions

### CTRL (offset 0x00)
| Bit | Name | Description |
|-----|------|-------------|
| 0 | ENABLE | 1=block enabled |
| 1 | START | Write 1 to start transaction; auto-clears |
| 2 | CPOL | SPI clock polarity |
| 3 | CPHA | SPI clock phase |
| 4 | LSB_FIRST | 1=LSB first, 0=MSB first |
| 5 | IE | Interrupt enable (optional) |
| 15:8 | LEN | Transaction length in bits (8, 16, or 32) |

### CLK_DIV (offset 0x04)
- Bits [15:0]: Clock divider. SCLK = PCLK / (2 * CLK_DIV)
- Min value: 2 (SCLK = PCLK/4)

### STATUS (offset 0x10)
| Bit | Name | Description |
|-----|------|-------------|
| 0 | BUSY | 1 during active transaction |
| 1 | DONE | 1 when transaction completes (W1C — write 1 to clear) |
| 2 | ERROR | 1 on protocol error |

## 5. SPI FSM States

- IDLE: ss_n=1, sclk=CPOL, waiting for CTRL.start
- ASSERT_SS: ss_n=0, prepare shift_reg=TX_DATA
- SHIFT: toggle sclk, shift MOSI out, sample MISO in
- DEASSERT_SS: ss_n=1, set STATUS.done
- Return to IDLE
