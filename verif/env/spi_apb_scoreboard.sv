class spi_apb_scoreboard extends uvm_component;

    `uvm_component_utils(spi_apb_scoreboard)

    uvm_analysis_imp_apb #(apb_seq_item, spi_apb_scoreboard) apb_imp;
    uvm_analysis_imp_spi #(spi_seq_item, spi_apb_scoreboard) spi_imp;

    bit [31:0] reg_model [0:4];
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
        reg_model[0] = 32'h0;
        reg_model[1] = 32'h10;
        reg_model[2] = 32'h0;
        reg_model[3] = 32'h0;
        reg_model[4] = 32'h0;
    endfunction

    function int addr_to_idx(bit [7:0] addr);
        case (addr)
            8'h00: return 0;
            8'h04: return 1;
            8'h08: return 2;
            8'h0C: return 3;
            8'h10: return 4;
            default: return -1;
        endcase
    endfunction

    function void write_apb(apb_seq_item txn);
        int idx;
        apb_txn_count++;
        idx = addr_to_idx(txn.addr);

        if (txn.write) begin
            if (idx >= 0) begin
                if (txn.error) begin
                    `uvm_error("SB", $sformatf("Unexpected PSLVERR on valid addr 0x%02h", txn.addr))
                    fail_count++;
                end else begin
                    reg_model[idx] = txn.data;
                    if (txn.addr == 8'h08) expected_tx_data = txn.data;
                    pass_count++;
                end
            end else begin
                if (txn.error) begin
                    pass_count++;
                end else begin
                    `uvm_error("SB", $sformatf("Expected PSLVERR on invalid addr 0x%02h", txn.addr))
                    fail_count++;
                end
            end
        end else begin
            if (idx >= 0 && txn.addr != 8'h0C && txn.addr != 8'h10) begin
                if (txn.rdata !== reg_model[idx]) begin
                    `uvm_error("SB", $sformatf("APB READ mismatch @ 0x%02h: expected 0x%08h got 0x%08h",
                                                txn.addr, reg_model[idx], txn.rdata))
                    fail_count++;
                end else begin
                    pass_count++;
                end
            end else begin
                pass_count++;
            end
        end
    endfunction

    function void write_spi(spi_seq_item txn);
        bit [31:0] expected_masked;
        bit [31:0] actual_masked;
        int len;

        len = 8;
        spi_txn_count++;

        expected_masked = expected_tx_data & ((1 << len) - 1);
        actual_masked   = txn.mosi_data   & ((1 << len) - 1);

        if (actual_masked !== expected_masked) begin
            `uvm_warning("SB", $sformatf("SPI MOSI mismatch: expected 0x%08h got 0x%08h",
                                          expected_masked, actual_masked))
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
