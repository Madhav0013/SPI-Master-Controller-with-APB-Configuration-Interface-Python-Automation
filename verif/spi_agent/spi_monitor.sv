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
