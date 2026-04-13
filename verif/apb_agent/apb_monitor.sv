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
