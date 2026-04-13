# Python Automation Scripts

## Prerequisites
- Python 3.8+
- Simulator in PATH (VCS or Vivado xsim)

## Usage

### Run full regression
```bash
cd sim/
python ../scripts/python/run_regression.py --sim vcs
```

### Run a single test
```bash
python ../scripts/python/run_regression.py --sim vcs --test spi_apb_smoke_test
```

### Parse coverage across all logs
```bash
python ../scripts/python/parse_coverage.py --dir .
```

## Exit codes
- `0` — all tests passed
- `1` — one or more tests failed
