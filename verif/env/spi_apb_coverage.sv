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
