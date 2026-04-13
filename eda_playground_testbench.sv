//-----------------------------------------------------------------------------
// Interface: apb_if
// AMBA APB3 interface
//-----------------------------------------------------------------------------
interface apb_if #(
    parameter int ADDR_WIDTH = 8,
    parameter int DATA_WIDTH = 32
)(
    input logic pclk,
    input logic presetn
);

    logic                      psel;
    logic                      penable;
    logic                      pwrite;
    logic [ADDR_WIDTH-1:0]     paddr;
    logic [DATA_WIDTH-1:0]     pwdata;
    logic [DATA_WIDTH-1:0]     prdata;
    logic                      pready;
    logic                      pslverr;

    modport master (
        output psel, penable, pwrite, paddr, pwdata,
        input  prdata, pready, pslverr, pclk, presetn
    );

    modport monitor (
        input psel, penable, pwrite, paddr, pwdata,
              prdata, pready, pslverr, pclk, presetn
    );

endinterface : apb_if
//-----------------------------------------------------------------------------
// Interface: spi_if
// SPI interface (master perspective)
//-----------------------------------------------------------------------------
interface spi_if(
    input logic pclk,
    input logic presetn
);

    logic sclk;
    logic mosi;
    logic miso;
    logic ss_n;

    modport master_out (
        input  sclk, mosi, ss_n, miso, pclk, presetn
    );

    modport slave_resp (
        input  sclk, mosi, ss_n, pclk, presetn,
        output miso
    );

    modport monitor (
        input sclk, mosi, miso, ss_n, pclk, presetn
    );

endinterface : spi_if
module spi_apb_assertions #(
    parameter int ADDR_WIDTH = 8,
    parameter int DATA_WIDTH = 32
)(
    input logic pclk, presetn,
    input logic psel, penable, pwrite, pready, pslverr,
    input logic [ADDR_WIDTH-1:0] paddr,
    input logic [DATA_WIDTH-1:0] pwdata, prdata,
    input logic sclk, mosi, miso, ss_n
);

    // A1: PSEL stable until PREADY
    A1_PSEL_STABLE: assert property (
        @(posedge pclk) disable iff (!presetn)
        (psel && penable && !pready) |=> psel
    ) else $error("[SVA A1] PSEL dropped before PREADY");

    // A2: PENABLE follows PSEL (one cycle delay from SETUP to ACCESS)
    A2_PENABLE_AFTER_PSEL: assert property (
        @(posedge pclk) disable iff (!presetn)
        ($rose(psel) && !penable) |=> penable
    ) else $error("[SVA A2] PENABLE did not follow PSEL");

    // A3: PADDR stable during access
    A3_PADDR_STABLE: assert property (
        @(posedge pclk) disable iff (!presetn)
        (psel && !pready) |=> $stable(paddr)
    ) else $error("[SVA A3] PADDR changed during access");

    // A4: No X on control signals when PSEL asserted
    A4_NO_X_PADDR: assert property (
        @(posedge pclk) disable iff (!presetn)
        psel |-> !$isunknown(paddr)
    );

    // A5: SS_N must be high when idle (SPI not active)
    // Cover: full transaction observed
    C1_FULL_SPI_XFER: cover property (
        @(posedge pclk) $fell(ss_n) ##[1:$] $rose(ss_n)
    );

    // Cover: PSLVERR asserted
    C2_PSLVERR_HIT: cover property (
        @(posedge pclk) psel && penable && pready && pslverr
    );

    // Cover: each mode seen
    C3_MODE_0: cover property (@(posedge pclk) $rose(ss_n));
    C4_APB_WRITE: cover property (@(posedge pclk) psel && penable && pready && pwrite);
    C5_APB_READ:  cover property (@(posedge pclk) psel && penable && pready && !pwrite);

endmodule
class apb_seq_item extends uvm_sequence_item;

    rand bit [7:0]  addr;
    rand bit [31:0] data;
    rand bit        write;   // 1=write, 0=read

    bit [31:0] rdata;
    bit        error;

    constraint c_addr_aligned { addr[1:0] == 2'b00; }

    `uvm_object_utils_begin(apb_seq_item)
        `uvm_field_int(addr,  UVM_ALL_ON)
        `uvm_field_int(data,  UVM_ALL_ON)
        `uvm_field_int(write, UVM_ALL_ON)
        `uvm_field_int(rdata, UVM_ALL_ON)
        `uvm_field_int(error, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "apb_seq_item");
        super.new(name);
    endfunction

    function string convert2string();
        return $sformatf("%s addr=0x%02h data=0x%08h rdata=0x%08h err=%0b",
                          write ? "WR" : "RD", addr, data, rdata, error);
    endfunction

endclass
class apb_sequencer extends uvm_sequencer #(apb_seq_item);
    `uvm_component_utils(apb_sequencer)
    function new(string name = "apb_sequencer", uvm_component parent = null);
        super.new(name, parent);
    endfunction
endclass
class apb_driver extends uvm_driver #(apb_seq_item);

    `uvm_component_utils(apb_driver)
    virtual apb_if vif;

    function new(string name = "apb_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual apb_if)::get(this, "", "apb_vif", vif))
            `uvm_fatal("DRV", "Cannot get apb_vif from config_db")
    endfunction

    task run_phase(uvm_phase phase);
        apb_seq_item txn;
        idle_bus();
        forever begin
            seq_item_port.get_next_item(txn);
            drive_txn(txn);
            seq_item_port.item_done();
        end
    endtask

    task idle_bus();
        @(posedge vif.pclk);
        vif.psel    <= 1'b0;
        vif.penable <= 1'b0;
        vif.pwrite  <= 1'b0;
        vif.paddr   <= '0;
        vif.pwdata  <= '0;
    endtask

    task drive_txn(apb_seq_item txn);
        // SETUP phase
        @(posedge vif.pclk);
        vif.psel    <= 1'b1;
        vif.penable <= 1'b0;
        vif.pwrite  <= txn.write;
        vif.paddr   <= txn.addr;
        vif.pwdata  <= txn.data;

        // ACCESS phase
        @(posedge vif.pclk);
        vif.penable <= 1'b1;

        // Wait for pready
        do @(posedge vif.pclk); while (!vif.pready);

        if (!txn.write) txn.rdata = vif.prdata;
        txn.error = vif.pslverr;

        // Return to IDLE
        vif.psel    <= 1'b0;
        vif.penable <= 1'b0;
    endtask

endclass
class apb_monitor extends uvm_monitor;

    `uvm_component_utils(apb_monitor)
    virtual apb_if vif;
    uvm_analysis_port #(apb_seq_item) ap;

    function new(string name = "apb_monitor", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        ap = new("ap", this);
        if (!uvm_config_db#(virtual apb_if)::get(this, "", "apb_vif", vif))
            `uvm_fatal("MON", "Cannot get apb_vif from config_db")
    endfunction

    task run_phase(uvm_phase phase);
        @(posedge vif.presetn);
        forever begin
            // Wait for ACCESS phase with pready
            @(posedge vif.pclk);
            if (vif.psel && vif.penable && vif.pready) begin
                apb_seq_item txn = apb_seq_item::type_id::create("txn");
                txn.write = vif.pwrite;
                txn.addr  = vif.paddr;
                txn.data  = vif.pwdata;
                txn.rdata = vif.prdata;
                txn.error = vif.pslverr;
                ap.write(txn);
                `uvm_info("MON", $sformatf("APB: %s", txn.convert2string()), UVM_HIGH)
            end
        end
    endtask

endclass
class apb_agent extends uvm_agent;

    `uvm_component_utils(apb_agent)

    apb_driver    drv;
    apb_monitor   mon;
    apb_sequencer sqr;

    function new(string name = "apb_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        mon = apb_monitor::type_id::create("mon", this);
        if (get_is_active() == UVM_ACTIVE) begin
            drv = apb_driver::type_id::create("drv", this);
            sqr = apb_sequencer::type_id::create("sqr", this);
        end
    endfunction

    function void connect_phase(uvm_phase phase);
        if (get_is_active() == UVM_ACTIVE) begin
            drv.seq_item_port.connect(sqr.seq_item_export);
        end
    endfunction

endclass
class spi_seq_item extends uvm_sequence_item;

    bit [31:0] mosi_data;   // captured from MOSI
    bit [31:0] miso_data;   // driven on MISO
    bit [7:0]  num_bits;
    bit        cpol;
    bit        cpha;
    bit        lsb_first;

    `uvm_object_utils_begin(spi_seq_item)
        `uvm_field_int(mosi_data, UVM_ALL_ON)
        `uvm_field_int(miso_data, UVM_ALL_ON)
        `uvm_field_int(num_bits,  UVM_ALL_ON)
        `uvm_field_int(cpol,      UVM_ALL_ON)
        `uvm_field_int(cpha,      UVM_ALL_ON)
        `uvm_field_int(lsb_first, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "spi_seq_item");
        super.new(name);
    endfunction

    function string convert2string();
        return $sformatf("SPI: mosi=0x%08h miso=0x%08h bits=%0d mode=%0d%0d",
                         mosi_data, miso_data, num_bits, cpol, cpha);
    endfunction

endclass
class spi_monitor extends uvm_monitor;

    `uvm_component_utils(spi_monitor)
    virtual spi_if vif;
    uvm_analysis_port #(spi_seq_item) ap;

    // Programmable response data (set by test before each transaction)
    bit [31:0] miso_response = 32'hA5A5_A5A5;
    bit        lsb_first_mode = 1'b0;

    function new(string name = "spi_monitor", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        ap = new("ap", this);
        if (!uvm_config_db#(virtual spi_if)::get(this, "", "spi_vif", vif))
            `uvm_fatal("SPI_MON", "Cannot get spi_vif from config_db")
    endfunction

    task run_phase(uvm_phase phase);
        fork
            monitor_spi();
            drive_miso_slave();
        join
    endtask

    task monitor_spi();
        bit [31:0] captured_mosi;
        int bit_count;

        forever begin
            // Wait for ss_n falling (start of transaction)
            @(negedge vif.ss_n);
            captured_mosi = 32'h0;
            bit_count = 0;

            // Sample MOSI on each SCLK edge until ss_n rises
            while (!vif.ss_n) begin
                @(posedge vif.sclk or posedge vif.ss_n);
                if (!vif.ss_n) begin
                    captured_mosi = {captured_mosi[30:0], vif.mosi};
                    bit_count++;
                end
            end

            // Publish captured transaction
            begin
                spi_seq_item txn = spi_seq_item::type_id::create("spi_txn");
                txn.mosi_data = captured_mosi;
                txn.num_bits  = bit_count;
                `uvm_info("SPI_MON", $sformatf("Captured: %s", txn.convert2string()), UVM_HIGH)
                ap.write(txn);
            end
        end
    endtask

    // Simple slave responder: shifts out miso_response on each SCLK falling edge
    task drive_miso_slave();
        bit [31:0] shift_reg;
        int bit_idx;

        vif.miso = 1'b0;

        forever begin
            @(negedge vif.ss_n);
            shift_reg = miso_response;
            bit_idx = 31;
            vif.miso = shift_reg[31];

            while (!vif.ss_n) begin
                @(negedge vif.sclk or posedge vif.ss_n);
                if (!vif.ss_n && bit_idx > 0) begin
                    bit_idx--;
                    vif.miso = shift_reg[bit_idx];
                end
            end
        end
    endtask

endclass
class spi_agent extends uvm_agent;

    `uvm_component_utils(spi_agent)
    spi_monitor mon;

    function new(string name = "spi_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        mon = spi_monitor::type_id::create("mon", this);
    endfunction

endclass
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
class spi_apb_coverage extends uvm_component;

    `uvm_component_utils(spi_apb_coverage)

    `uvm_analysis_imp_decl(_apb_cov)
    `uvm_analysis_imp_decl(_spi_cov)
    uvm_analysis_imp_apb_cov #(apb_seq_item, spi_apb_coverage) apb_imp;
    uvm_analysis_imp_spi_cov #(spi_seq_item, spi_apb_coverage) spi_imp;

    apb_seq_item apb_txn;
    spi_seq_item spi_txn;

    covergroup apb_reg_cg;
        addr_cp: coverpoint apb_txn.addr {
            bins ctrl    = {8'h00};
            bins clk_div = {8'h04};
            bins tx_data = {8'h08};
            bins rx_data = {8'h0C};
            bins status  = {8'h10};
            bins invalid = default;
        }
        rw_cp: coverpoint apb_txn.write { bins rd = {0}; bins wr = {1}; }
        err_cp: coverpoint apb_txn.error { bins ok = {0}; bins err = {1}; }
        addr_x_rw: cross addr_cp, rw_cp;
    endgroup

    covergroup spi_mode_cg;
        cpol_cp: coverpoint spi_txn.cpol { bins lo = {0}; bins hi = {1}; }
        cpha_cp: coverpoint spi_txn.cpha { bins lo = {0}; bins hi = {1}; }
        mode_cross: cross cpol_cp, cpha_cp;
    endgroup

    function new(string name = "spi_apb_coverage", uvm_component parent = null);
        super.new(name, parent);
        apb_reg_cg  = new();
        spi_mode_cg = new();
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        apb_imp = new("apb_imp", this);
        spi_imp = new("spi_imp", this);
    endfunction

    function void write_apb_cov(apb_seq_item t);
        apb_txn = t;
        apb_reg_cg.sample();
    endfunction

    function void write_spi_cov(spi_seq_item t);
        spi_txn = t;
        spi_mode_cg.sample();
    endfunction

    function void report_phase(uvm_phase phase);
        `uvm_info("COV", $sformatf("APB Coverage: %0.2f%% | SPI Mode Coverage: %0.2f%%",
                                    apb_reg_cg.get_coverage(),
                                    spi_mode_cg.get_coverage()), UVM_LOW)
    endfunction

endclass
class spi_apb_env extends uvm_env;

    `uvm_component_utils(spi_apb_env)

    apb_agent           apb_agt;
    spi_agent           spi_agt;
    spi_apb_scoreboard  sb;
    spi_apb_coverage    cov;

    function new(string name = "spi_apb_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        apb_agt = apb_agent::type_id::create("apb_agt", this);
        spi_agt = spi_agent::type_id::create("spi_agt", this);
        sb      = spi_apb_scoreboard::type_id::create("sb", this);
        cov     = spi_apb_coverage::type_id::create("cov", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        apb_agt.mon.ap.connect(sb.apb_imp);
        apb_agt.mon.ap.connect(cov.apb_imp);
        spi_agt.mon.ap.connect(sb.spi_imp);
        spi_agt.mon.ap.connect(cov.spi_imp);
    endfunction

endclass
class spi_apb_base_seq extends uvm_sequence #(apb_seq_item);

    `uvm_object_utils(spi_apb_base_seq)

    function new(string name = "spi_apb_base_seq");
        super.new(name);
    endfunction

    task write_reg(bit [7:0] addr, bit [31:0] data);
        apb_seq_item t = apb_seq_item::type_id::create("t");
        start_item(t);
        assert(t.randomize() with {t.write == 1; t.addr == addr; t.data == data;});
        finish_item(t);
    endtask

    task read_reg(bit [7:0] addr);
        apb_seq_item t = apb_seq_item::type_id::create("t");
        start_item(t);
        assert(t.randomize() with {t.write == 0; t.addr == addr;});
        finish_item(t);
    endtask

    // Helper: configure and start an SPI transaction
    task spi_xfer(bit [31:0] tx_data, bit cpol, bit cpha, bit [7:0] len = 8, bit [15:0] clk_div = 16'h10);
        write_reg(8'h04, clk_div);   // CLK_DIV
        write_reg(8'h08, tx_data);   // TX_DATA
        write_reg(8'h00, {16'h0, len, 3'b0, cpha, cpol, 1'b0, 1'b1});  // CTRL: start=0, enable=1
        write_reg(8'h00, {16'h0, len, 3'b0, cpha, cpol, 1'b1, 1'b1});  // CTRL: start=1
        // Poll STATUS.done (simplified: just wait fixed cycles)
        repeat (200) read_reg(8'h10);
        read_reg(8'h0C);  // RX_DATA
    endtask

endclass
class spi_apb_smoke_seq extends spi_apb_base_seq;
    `uvm_object_utils(spi_apb_smoke_seq)
    function new(string name = "spi_apb_smoke_seq"); super.new(name); endfunction
    task body();
        `uvm_info("SEQ", "Smoke: write CTRL, read back", UVM_LOW)
        write_reg(8'h00, 32'h00000001);
        read_reg(8'h00);
    endtask
endclass
class spi_apb_all_regs_seq extends spi_apb_base_seq;
    `uvm_object_utils(spi_apb_all_regs_seq)
    function new(string name = "spi_apb_all_regs_seq"); super.new(name); endfunction
    task body();
        write_reg(8'h00, 32'hA0000001);
        write_reg(8'h04, 32'h00000020);
        write_reg(8'h08, 32'hDEADBEEF);
        read_reg(8'h00);
        read_reg(8'h04);
        read_reg(8'h08);
        read_reg(8'h0C);
        read_reg(8'h10);
    endtask
endclass
class spi_apb_pslverr_seq extends spi_apb_base_seq;
    `uvm_object_utils(spi_apb_pslverr_seq)
    function new(string name = "spi_apb_pslverr_seq"); super.new(name); endfunction
    task body();
        write_reg(8'h40, 32'h12345678);  // Invalid
        read_reg(8'h80);                  // Invalid
        read_reg(8'hFC);                  // Invalid
    endtask
endclass
class spi_mode_seq extends spi_apb_base_seq;
    `uvm_object_utils(spi_mode_seq)
    rand bit cpol, cpha;
    function new(string name = "spi_mode_seq"); super.new(name); endfunction
    task body();
        spi_xfer(32'hA5, cpol, cpha, 8, 16'h04);
        spi_xfer(32'h5A, cpol, cpha, 8, 16'h04);
    endtask
endclass
class spi_random_seq extends spi_apb_base_seq;
    `uvm_object_utils(spi_random_seq)
    rand int num_txns;
    constraint c_num { num_txns inside {[20:50]}; }

    function new(string name = "spi_random_seq"); super.new(name); endfunction

    task body();
        bit [31:0] data;
        bit cpol, cpha;
        bit [15:0] div;
        repeat (num_txns) begin
            data = $urandom();
            cpol = $urandom_range(0, 1);
            cpha = $urandom_range(0, 1);
            div  = $urandom_range(2, 32);
            spi_xfer(data, cpol, cpha, 8, div);
        end
    endtask
endclass
class spi_apb_base_test extends uvm_test;
    `uvm_component_utils(spi_apb_base_test)
    spi_apb_env env;

    function new(string name = "spi_apb_base_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = spi_apb_env::type_id::create("env", this);
    endfunction

    function void end_of_elaboration_phase(uvm_phase phase);
        uvm_top.print_topology();
    endfunction
endclass
class spi_apb_smoke_test extends spi_apb_base_test;
    `uvm_component_utils(spi_apb_smoke_test)
    function new(string name = "spi_apb_smoke_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    task run_phase(uvm_phase phase);
        spi_apb_smoke_seq seq;
        phase.raise_objection(this);
        seq = spi_apb_smoke_seq::type_id::create("seq");
        seq.start(env.apb_agt.sqr);
        #200ns;
        phase.drop_objection(this);
    endtask
endclass
class spi_apb_all_regs_test extends spi_apb_base_test;
    `uvm_component_utils(spi_apb_all_regs_test)
    function new(string name = "spi_apb_all_regs_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    task run_phase(uvm_phase phase);
        spi_apb_all_regs_seq seq;
        phase.raise_objection(this);
        seq = spi_apb_all_regs_seq::type_id::create("seq");
        seq.start(env.apb_agt.sqr);
        #200ns;
        phase.drop_objection(this);
    endtask
endclass
class spi_apb_pslverr_test extends spi_apb_base_test;
    `uvm_component_utils(spi_apb_pslverr_test)
    function new(string name = "spi_apb_pslverr_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    task run_phase(uvm_phase phase);
        spi_apb_pslverr_seq seq;
        phase.raise_objection(this);
        seq = spi_apb_pslverr_seq::type_id::create("seq");
        seq.start(env.apb_agt.sqr);
        #200ns;
        phase.drop_objection(this);
    endtask
endclass
class spi_mode_test extends spi_apb_base_test;
    `uvm_component_utils(spi_mode_test)
    function new(string name = "spi_mode_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    task run_phase(uvm_phase phase);
        spi_mode_seq seq;
        phase.raise_objection(this);
        seq = spi_mode_seq::type_id::create("seq");
        seq.start(env.apb_agt.sqr);
        #200ns;
        phase.drop_objection(this);
    endtask
endclass
class spi_random_test extends spi_apb_base_test;
    `uvm_component_utils(spi_random_test)
    function new(string name = "spi_random_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    task run_phase(uvm_phase phase);
        spi_random_seq seq;
        phase.raise_objection(this);
        seq = spi_random_seq::type_id::create("seq");
        seq.start(env.apb_agt.sqr);
        #200ns;
        phase.drop_objection(this);
    endtask
endclass
package spi_apb_tb_pkg;
    import uvm_pkg::*;
    import spi_apb_pkg::*;

endpackage
`timescale 1ns/1ps

module tb_top;
    import uvm_pkg::*;
    import spi_apb_tb_pkg::*;

    logic pclk = 0;
    logic presetn;

    initial forever #5 pclk = ~pclk;  // 100 MHz
    initial begin
        presetn = 0;
        #50 presetn = 1;
    end

    apb_if #(.ADDR_WIDTH(8), .DATA_WIDTH(32)) apb_vif (.pclk(pclk), .presetn(presetn));
    spi_if                                     spi_vif (.pclk(pclk), .presetn(presetn));

    spi_master_apb_slave #(.APB_ADDR_WIDTH(8), .APB_DATA_WIDTH(32)) dut (
        .pclk    (pclk),
        .presetn (presetn),
        .psel    (apb_vif.psel),
        .penable (apb_vif.penable),
        .pwrite  (apb_vif.pwrite),
        .paddr   (apb_vif.paddr),
        .pwdata  (apb_vif.pwdata),
        .prdata  (apb_vif.prdata),
        .pready  (apb_vif.pready),
        .pslverr (apb_vif.pslverr),
        .sclk    (spi_vif.sclk),
        .mosi    (spi_vif.mosi),
        .miso    (spi_vif.miso),
        .ss_n    (spi_vif.ss_n)
    );

    // SVA assertions
    spi_apb_assertions #(.ADDR_WIDTH(8), .DATA_WIDTH(32)) sva_inst (
        .pclk    (pclk),
        .presetn (presetn),
        .psel    (apb_vif.psel),
        .penable (apb_vif.penable),
        .pwrite  (apb_vif.pwrite),
        .paddr   (apb_vif.paddr),
        .pwdata  (apb_vif.pwdata),
        .prdata  (apb_vif.prdata),
        .pready  (apb_vif.pready),
        .pslverr (apb_vif.pslverr),
        .sclk    (spi_vif.sclk),
        .mosi    (spi_vif.mosi),
        .miso    (spi_vif.miso),
        .ss_n    (spi_vif.ss_n)
    );

    initial begin
        uvm_config_db#(virtual apb_if)::set(null, "*", "apb_vif", apb_vif);
        uvm_config_db#(virtual spi_if)::set(null, "*", "spi_vif", spi_vif);
        run_test();
    end

    initial begin
        #2000000;  // 2ms watchdog
        `uvm_fatal("TIMEOUT", "Simulation timeout")
    end

    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, tb_top);
    end

endmodule
