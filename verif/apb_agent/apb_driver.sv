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
