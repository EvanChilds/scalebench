# scalebench

Profile the Big O complexity of any compiled binary by running parametric benchmarks and fitting complexity curves to the results.

```
scalebench ./myapp --size size 1000 1000000 2x

📊 Running benchmarks...
🔍 Analyzing scaling behavior...

✅ Best fit: O(n log n)
Residuals (lower = better fit):
  O(n log n): 1.23e-05 ← best
  O(n):       4.71e-04
  O(n²):      2.89e-02

📈 Chart saved to scaling_myapp_20260418_143021.png
```

## How it works

scalebench runs your binary across a range of input sizes using [hyperfine](https://github.com/sharkdp/hyperfine), then fits O(n), O(n log n), and O(n²) curves to the timing data using scipy. The best fit is chosen by lowest sum of squared residuals, and a chart is saved to the current directory.

## Installation

### Dependencies

| Tool | Install |
|------|---------|
| `hyperfine` | `brew install hyperfine` / [releases](https://github.com/sharkdp/hyperfine/releases) |
| `python3` | `brew install python` / [python.org](https://www.python.org/downloads/) |
| `numpy scipy matplotlib` | `pip install numpy scipy matplotlib` |

scalebench checks for all dependencies at startup and tells you what's missing.

### Install scalebench

```bash
git clone https://github.com/yourname/scalebench
cd scalebench
chmod +x scalebench.sh
# optionally symlink onto your PATH:
ln -s "$PWD/scalebench.sh" /usr/local/bin/scalebench
```

## Usage

```
scalebench <binary> <flag> <param-name> <start> <stop> <step|2x>
```

| Argument | Description |
|----------|-------------|
| `binary` | Path to the executable to benchmark |
| `flag` | CLI flag used to pass the parameter (e.g. `--count`) |
| `param-name` | Name for the scanned variable (e.g. `count`) |
| `start` | First parameter value |
| `stop` | Last parameter value (inclusive) |
| `step\|2x` | Numeric step for a linear scan, or `2x` for doubling |

### Linear scan

Runs the binary at evenly-spaced values from `start` to `stop`:

```bash
scalebench ./myapp --count count 1000000 10000000 1000000
# runs at: 1M, 2M, 3M, ..., 10M
```

### Exponential scan (`2x`)

Doubles the input size each run — better for distinguishing complexity classes across a wide range:

```bash
scalebench ./myapp --count count 1000 1000000 2x
# runs at: 1000, 2000, 4000, 8000, ..., 512000, 1024000
```

## Output

- **Console:** best-fit complexity class and residuals for all models
- **PNG chart:** scatter plot of measured times with fitted curves overlaid, saved as `scaling_<binary>_<timestamp>.png` in the current directory

## Tips

- Use `2x` mode when your input range spans more than one order of magnitude — it gives better log-scale coverage.
- If `curve_fit` fails on a model it will be skipped and noted; you need at least 3 data points.
- Increase `--warmup` in the script if your binary has significant startup or cache-warming costs.
