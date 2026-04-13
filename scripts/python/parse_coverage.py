#!/usr/bin/env python3
"""
parse_coverage.py

Aggregates coverage numbers across all regression logs and prints
a per-covergroup breakdown.

Usage:
    python parse_coverage.py [--dir <log_dir>]
"""

import argparse
import re
from pathlib import Path


def parse_coverage_from_log(log_path: Path) -> dict:
    text = log_path.read_text(errors="ignore")
    cov = {}
    for m in re.finditer(r"(\w+) Coverage:\s*([\d\.]+)%", text):
        name = m.group(1)
        pct = float(m.group(2))
        cov[name] = pct
    return cov


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--dir", default=".", help="Directory with sim_*.log files")
    args = parser.parse_args()

    log_dir = Path(args.dir)
    logs = sorted(log_dir.glob("sim_*.log"))
    if not logs:
        print(f"No sim_*.log files found in {log_dir}")
        return

    print(f"{'Log File':<40} {'APB Cov':<10} {'SPI Cov':<10}")
    print("-" * 60)

    max_apb = 0.0
    max_spi = 0.0
    for log in logs:
        cov = parse_coverage_from_log(log)
        apb = cov.get("APB", 0.0)
        spi = cov.get("SPI", 0.0)
        print(f"{log.name:<40} {apb:<10.2f} {spi:<10.2f}")
        max_apb = max(max_apb, apb)
        max_spi = max(max_spi, spi)

    print("-" * 60)
    print(f"PEAK COVERAGE — APB: {max_apb:.2f}% | SPI: {max_spi:.2f}%")


if __name__ == "__main__":
    main()
