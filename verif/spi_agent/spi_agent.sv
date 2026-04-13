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
