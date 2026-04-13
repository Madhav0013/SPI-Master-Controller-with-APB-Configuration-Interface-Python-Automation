.PHONY: all compile sim clean

SIM = xsim
TEST = spi_apb_smoke_test

# Source files
RTL_SRC = ../rtl/spi_apb_pkg.sv \
          ../rtl/spi_master_apb_slave.sv

VERIF_SRC = ../verif/apb_if.sv \
            ../verif/spi_if.sv \
            ../verif/sva/spi_apb_assertions.sv \
            ../verif/spi_apb_tb_pkg.sv \
            ../verif/tb_top.sv

all: compile sim

compile:
	xvlog --sv -L uvm $(RTL_SRC) $(VERIF_SRC)
	xelab tb_top -L uvm -s tb_sim

sim:
	xsim tb_sim -runall -testplusarg UVM_TESTNAME=$(TEST) -testplusarg UVM_VERBOSITY=UVM_LOW

clean:
	rm -rf xsim.dir *.log *.pb *.jou *.str *.wdb
