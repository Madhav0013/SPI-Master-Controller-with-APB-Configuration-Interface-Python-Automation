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
