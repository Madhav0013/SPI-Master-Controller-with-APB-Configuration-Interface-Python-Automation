#!/usr/bin/env python3
"""
run_regression.py

Regression runner for SPI-APB UVM testbench.
Runs each test in sequence, captures the log, parses it,
and prints a pass/fail summary.

Usage:
    python run_regression.py [--sim vcs|xsim] [--test <test_name>]
"""

import argparse
import os
import re
import subprocess
import sys
from datetime import datetime
from pathlib import Path

TESTS = [
    "spi_apb_smoke_test",
    "spi_apb_all_regs_test",
    "spi_apb_pslverr_test",
    "spi_mode_test",
    "spi_random_test",
]


def parse_log(log_text: str) -> dict:
    """Extract key metrics from a UVM simulation log."""
    result = {
        "test": None,
        "status": "UNKNOWN",
        "uvm_errors": 0,
        "uvm_warnings": 0,
        "uvm_fatals": 0,
        "sb_passed": 0,
        "sb_failed": 0,
        "apb_txns": 0,
        "spi_txns": 0,
        "apb_coverage": None,
        "spi_coverage": None,
    }

    # Test name
    m = re.search(r"Running test (\w+)", log_text)
    if m:
        result["test"] = m.group(1)

    # UVM severity counts
    m = re.search(r"UVM_ERROR\s*:\s*(\d+)", log_text)
    if m:
        result["uvm_errors"] = int(m.group(1))
    m = re.search(r"UVM_WARNING\s*:\s*(\d+)", log_text)
    if m:
        result["uvm_warnings"] = int(m.group(1))
    m = re.search(r"UVM_FATAL\s*:\s*(\d+)", log_text)
    if m:
        result["uvm_fatals"] = int(m.group(1))

    # Scoreboard counts
    m = re.search(r"Checks passed\s*:\s*(\d+)", log_text)
    if m:
        result["sb_passed"] = int(m.group(1))
    m = re.search(r"Checks failed\s*:\s*(\d+)", log_text)
    if m:
        result["sb_failed"] = int(m.group(1))

    # APB/SPI transaction counts
    m = re.search(r"APB transactions\s*:\s*(\d+)", log_text)
    if m:
        result["apb_txns"] = int(m.group(1))
    m = re.search(r"SPI transactions\s*:\s*(\d+)", log_text)
    if m:
        result["spi_txns"] = int(m.group(1))

    # Coverage
    m = re.search(r"APB Coverage:\s*([\d\.]+)%", log_text)
    if m:
        result["apb_coverage"] = float(m.group(1))
    m = re.search(r"SPI Mode Coverage:\s*([\d\.]+)%", log_text)
    if m:
        result["spi_coverage"] = float(m.group(1))

    # Overall status
    if "TEST PASSED" in log_text and result["uvm_errors"] == 0:
        result["status"] = "PASS"
    elif "TEST FAILED" in log_text or result["uvm_errors"] > 0:
        result["status"] = "FAIL"
    else:
        result["status"] = "UNKNOWN"

    return result


def run_test(test_name: str, sim: str = "vcs") -> dict:
    """Run a single test and return its parsed result."""
    print(f"[{datetime.now().strftime('%H:%M:%S')}] Running {test_name}...", flush=True)

    log_file = f"sim_{test_name}.log"

    if sim == "vcs":
        cmd = [
            "vcs", "-full64", "-sverilog", "-ntb_opts", "uvm-1.2",
            "../rtl/spi_apb_pkg.sv",
            "../rtl/spi_master_apb_slave.sv",
            "../verif/apb_if.sv",
            "../verif/spi_if.sv",
            "../verif/sva/spi_apb_assertions.sv",
            "../verif/spi_apb_tb_pkg.sv",
            "../verif/tb_top.sv",
            "-o", "simv",
        ]
    elif sim == "xsim":
        cmd = [
            "xvlog", "--sv", "-L", "uvm",
            "../rtl/spi_apb_pkg.sv",
            "../rtl/spi_master_apb_slave.sv",
            "../verif/apb_if.sv",
            "../verif/spi_if.sv",
            "../verif/sva/spi_apb_assertions.sv",
            "../verif/spi_apb_tb_pkg.sv",
            "../verif/tb_top.sv",
        ]
    else:
        raise ValueError(f"Unknown simulator: {sim}")

    try:
        compile_proc = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
        if compile_proc.returncode != 0:
            return {
                "test": test_name,
                "status": "COMPILE_FAIL",
                "stderr": compile_proc.stderr[-500:],
            }

        if sim == "vcs":
            run_cmd = ["./simv", f"+UVM_TESTNAME={test_name}", "+UVM_VERBOSITY=UVM_LOW"]
        else:
            run_cmd = ["xelab", "tb_top", "-L", "uvm", "-s", "tb_sim", "--",
                       "xsim", "tb_sim", "-runall",
                       "-testplusarg", f"UVM_TESTNAME={test_name}",
                       "-testplusarg", "UVM_VERBOSITY=UVM_LOW"]

        run_proc = subprocess.run(run_cmd, capture_output=True, text=True, timeout=600)

        log_text = run_proc.stdout + run_proc.stderr
        with open(log_file, "w") as f:
            f.write(log_text)

        result = parse_log(log_text)
        return result

    except subprocess.TimeoutExpired:
        return {"test": test_name, "status": "TIMEOUT"}
    except FileNotFoundError as e:
        return {"test": test_name, "status": "TOOL_NOT_FOUND", "error": str(e)}


def print_summary(results: list):
    """Print a formatted summary table."""
    print("\n" + "=" * 80)
    print("REGRESSION SUMMARY")
    print("=" * 80)
    print(f"{'Test':<30} {'Status':<10} {'Passed':<8} {'Failed':<8} {'Errors':<8}")
    print("-" * 80)

    total_pass = 0
    total_fail = 0
    for r in results:
        status = r.get("status", "UNKNOWN")
        passed = r.get("sb_passed", 0)
        failed = r.get("sb_failed", 0)
        errors = r.get("uvm_errors", 0)
        marker = "✓" if status == "PASS" else "✗"
        print(f"{marker} {r.get('test', '?'):<28} {status:<10} {passed:<8} {failed:<8} {errors:<8}")
        if status == "PASS":
            total_pass += 1
        else:
            total_fail += 1

    print("-" * 80)
    print(f"TOTAL: {total_pass} passed, {total_fail} failed out of {len(results)}")
    print("=" * 80)

    return total_fail == 0


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--sim", choices=["vcs", "xsim"], default="vcs")
    parser.add_argument("--test", help="Run a single test")
    args = parser.parse_args()

    if not Path("Makefile").exists() and not Path("../sim").exists():
        print("ERROR: Run this script from the sim/ directory", file=sys.stderr)
        sys.exit(1)

    tests = [args.test] if args.test else TESTS
    results = [run_test(t, args.sim) for t in tests]
    success = print_summary(results)
    sys.exit(0 if success else 1)


if __name__ == "__main__":
    main()
