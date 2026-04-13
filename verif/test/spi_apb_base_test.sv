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
