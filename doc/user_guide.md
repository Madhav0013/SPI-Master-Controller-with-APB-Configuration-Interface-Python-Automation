# SPI Master with APB Configuration: User Guide

## 1. Overview
This IP block provides an SPI master interface with an APB slave configuration port.
A host MCU can write configuration registers via APB to set the SPI mode, clock divider, and transaction data, and then trigger the SPI transfer.

## 2. Configuration Registers

### CTRL (0x00)
- [15:8] LEN: Transaction length in bits (e.g., 8, 16, 32).
- [4] LSB_FIRST: 1 = LSB sent first, 0 = MSB sent first.
- [3] CPHA: Clock phase.
- [2] CPOL: Clock polarity.
- [1] START: Write 1 to start a transaction. Auto-clears.
- [0] ENABLE: Must be 1 for the block to operate.

### CLK_DIV (0x04)
- [15:0]: Divisor. `SCLK = PCLK / (2 * CLK_DIV)`. Min value is 2.

### TX_DATA (0x08)
- Data to be transmitted via MOSI.

### RX_DATA (0x0C)
- Data received via MISO (Read Only). Valid after STATUS.done is set.

### STATUS (0x10)
- [1] DONE: 1 when an SPI transaction completes.
- [0] BUSY: 1 while SPI transaction is in progress.

## 3. Usage Example (Sequence)

1. Write `CLK_DIV` (e.g., 0x0004).
2. Write `TX_DATA` (e.g., 0xDEADBEEF).
3. Write `CTRL` (e.g., `enable=1, cpol=0, cpha=0, len=32`).
4. Write `CTRL` again with `start=1`.
5. Poll `STATUS.done` until it is 1.
6. Read `RX_DATA`.
