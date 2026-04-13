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
