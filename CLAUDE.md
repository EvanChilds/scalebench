# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

`scalebench` is a single-file Zsh script that profiles the Big O complexity of compiled binaries. It runs parametric benchmarks via `hyperfine` and uses embedded Python (scipy curve fitting) to classify scaling behavior and generate a matplotlib chart.

## Usage

```bash
scalebench <binary> <flag> <param-name> <start> <stop> <step|2x>
# Linear steps:
scalebench ./target/release/myapp --count count 1000000 10000000 1000000
# Doubling (2^n) steps:
scalebench ./target/release/myapp --count count 1000 1000000 2x
```

## Dependencies (system-level, no package manager)

- `hyperfine` — parametric benchmarking runner
- `python3` with `numpy`, `scipy`, `matplotlib`
- `zsh`

The script checks for all dependencies at startup and exits with actionable install instructions if any are missing.

## Architecture

The entire tool lives in `scalebench.sh`. There are two logical sections:

1. **Shell layer** (lines 1–29): argument parsing, invokes `hyperfine --parameter-scan`, writes results to a temp JSON file in `/tmp/scalebench_XXXXXX`.

2. **Python heredoc** (lines 31–82): reads the hyperfine JSON, fits three complexity models (O(n), O(n log n), O(n²)) using `scipy.curve_fit`, picks the best fit by residuals, and saves a PNG chart named `scaling_<binary>_<timestamp>.png` in the current directory.

The temp JSON is deleted after analysis. The PNG is the only persistent output.

## Extending complexity models

To add a new model (e.g., O(log n)), add a function and entry to the `fits` dict in the Python heredoc, and add a color to the `colors` dict.
