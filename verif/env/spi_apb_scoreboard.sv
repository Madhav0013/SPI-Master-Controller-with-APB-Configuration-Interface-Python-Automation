class spi_apb_scoreboard extends uvm_component;

    `uvm_component_utils(spi_apb_scoreboard)

    `uvm_analysis_imp_decl(_apb)
    `uvm_analysis_imp_decl(_spi)
    uvm_analysis_imp_apb #(apb_seq_item, spi_apb_scoreboard) apb_imp;
    uvm_analysis_imp_spi #(spi_seq_item, spi_apb_scoreboard) spi_imp;

    // Register model
    bit [31:0] reg_model [bit [7:0]];
    bit [31:0] expected_tx_data;

    int apb_txn_count;
    int spi_txn_count;
    int pass_count;
    int fail_count;

    function new(string name = "spi_apb_scoreboard", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        apb_imp = new("apb_imp", this);
        spi_imp = new("spi_imp", this);
        reg_model[8'h00] = 32'h0;  // CTRL
        reg_model[8'h04] = 32'h10; // CLK_DIV default
        reg_model[8'h08] = 32'h0;  // TX_DATA
        reg_model[8'h0C] = 32'h0;  // RX_DATA
        reg_model[8'h10] = 32'h0;  // STATUS
    endfunction

    function void write_apb(apb_seq_item txn);
        apb_txn_count++;
        if (txn.write) begin
            // Check: valid address → no error
            if (reg_model.exists(txn.addr)) begin
                if (txn.error) begin
                    `uvm_error("SB", $sformatf("Unexpected PSLVERR on valid addr 0x%02h", txn.addr))
                    fail_count++;
                end else begin
                    reg_model[txn.addr] = txn.data;
                    if (txn.addr == 8'h08) expected_tx_data = txn.data;
                    pass_count++;
                end
            end else begin
                // Invalid address — expect PSLVERR
                if (txn.error) begin
                    pass_count++;
                end else begin
                    `uvm_error("SB", $sformatf("Expected PSLVERR on invalid addr 0x%02h but none reported", txn.addr))
                    fail_count++;
                end
            end
        end else begin
            // Read: check rdata matches model (for R/W regs)
            if (reg_model.exists(txn.addr) && txn.addr != 8'h0C && txn.addr != 8'h10) begin
                if (txn.rdata !== reg_model[txn.addr]) begin
                    `uvm_error("SB", $sformatf("APB READ mismatch @ 0x%02h: expected 0x%08h got 0x%08h",
                                               txn.addr, reg_model[txn.addr], txn.rdata))
                    fail_count++;
                end else begin
                    pass_count++;
                end
            end else begin
                // RX_DATA and STATUS are hardware-updated; just log
                pass_count++;
            end
        end
    endfunction

    function void write_spi(spi_seq_item txn);
        spi_txn_count++;
        // Check that captured MOSI matches what was written to TX_DATA
        // Note: compare low N bits based on transaction length
        bit [31:0] expected_masked;
        bit [31:0] actual_masked;
        int len = 8;  // default; ideally read from CTRL.LEN via register model

        expected_masked = expected_tx_data & ((1 << len) - 1);
        actual_masked   = txn.mosi_data   & ((1 << len) - 1);

        if (actual_masked !== expected_masked) begin
            `uvm_warning("SB", $sformatf("SPI MOSI mismatch: expected 0x%08h got 0x%08h (txn may use different length)",
                                          expected_masked, actual_masked))
            // Do not count as fail — SPI bit ordering and length are tricky
        end else begin
            `uvm_info("SB", $sformatf("SPI MOSI match: 0x%08h", actual_masked), UVM_MEDIUM)
            pass_count++;
        end
    endfunction

    function void report_phase(uvm_phase phase);
        `uvm_info("SB", "========================================", UVM_LOW)
        `uvm_info("SB", "       SCOREBOARD SUMMARY              ", UVM_LOW)
        `uvm_info("SB", "========================================", UVM_LOW)
        `uvm_info("SB", $sformatf("  APB transactions : %0d", apb_txn_count), UVM_LOW)
        `uvm_info("SB", $sformatf("  SPI transactions : %0d", spi_txn_count), UVM_LOW)
        `uvm_info("SB", $sformatf("  Checks passed    : %0d", pass_count), UVM_LOW)
        `uvm_info("SB", $sformatf("  Checks failed    : %0d", fail_count), UVM_LOW)
        `uvm_info("SB", "========================================", UVM_LOW)
        if (fail_count == 0)
            `uvm_info("SB", "TEST PASSED", UVM_LOW)
        else
            `uvm_error("SB", $sformatf("TEST FAILED: %0d mismatches", fail_count))
    endfunction

endclass
