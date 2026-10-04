# EER-AC source code

MATLAB/GNU Octave simulator and analysis code for the EER-AC IoT sensor-network study. This source release contains no saved simulation runs, manuscript, figures, or result tables. It includes the fixed deployment CSVs used to compare protocols on identical networks in MATLAB and Octave.

## Requirements

- MATLAB R2016b or newer, or GNU Octave 7 or newer. The original runs used Octave 8.4.0; the additional experiments used Octave 11.3.0.
- Python 3 with NumPy and SciPy for the additional paired analyses. Install with `python3 -m pip install -r requirements.txt`.
- No MATLAB toolboxes are required.

Run commands from the repository root. A complete run takes several hours. Each experiment skips result files already present, so interrupted runs can be resumed.

## Reproduce the original experiments

In MATLAB or Octave:

```matlab
main_run_all
```

This generates validation, main, ablation, and sensitivity runs; selects tuned parameters; and writes numerical summaries under `results/`. The analysis also writes local LaTeX tables. Generated outputs are ignored by Git.

To split a stage across two sessions, run `worker('main', 1, 2)` in one session and `worker('main', 2, 2)` in the other. Available stages are `tuning`, `main`, `ablation`, and `sensitivity`. Complete tuning and run `select_tuned_params('results')` before the other stages.

## Reproduce the additional comparisons

After `main_run_all` has finished, run in MATLAB or Octave:

```matlab
addpath('src', 'experiments', 'analysis');
run_adhoc_jobs(1, 1);
run_replication_jobs(1, 1);
run_metric_trace_jobs(1, 1);
run_charged_control_jobs(1, 1, 100);
run_charged_control_jobs(1, 1, 200);
```

The first two arguments to each function are worker number and total workers. For example, use `(1, 2)` and `(2, 2)` in separate sessions to divide the jobs. The charged-control function has a third argument for network size.

Then generate the paired numerical summaries with Python:

```sh
python3 analysis/analyze_adhoc.py
python3 analysis/analyze_replication.py
python3 analysis/analyze_service_sensitivity.py
python3 analysis/analyze_charged_control.py
```

The outputs are written under `results/`. The optional plotting scripts in `analysis/` generate local figures from completed runs; the Python plotting scripts additionally require Matplotlib. No generated figure is included in this repository.

## Repository contents

- `src/`: simulator, protocol logic, metrics, and topology generation.
- `experiments/`: job definitions, tuning, and additional comparisons.
- `analysis/`: numerical and optional plotting scripts.
- `data/topologies/`: small fixed deployment inputs. Seeds 101–110 are the test set; validation uses seeds 1–5 at 100 nodes and 1–3 at 200 nodes; seeds 201–210 provide an independent 100-node replication.
- `main_run_all.m` and `worker.m`: entry points for the original pipeline.

The study uses static deployments, a round-based radio-energy model, and perfect aggregation. It does not simulate contention, collisions, retransmissions, or fading. The EER-DRL implementation is a documented reconstruction because its original code is unavailable.

## License

MIT; see [LICENSE](LICENSE).
