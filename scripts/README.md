# Campaign scripts

Run the coverage and performance campaigns several times in parallel, each run in its own Pharo image and folder, and gather the results.

| Script | What it does |
|---|---|
| `build-image.sh` | Downloads Pharo 13 and its VM, loads Ume (`BaselineOfUme`) and then Mate's `experiments` group, and saves `Mate.image`. It stops if a class the campaigns need is missing. Runs once; the other scripts reuse the image. |
| `run-campaign.sh coverage\|performance [runs]` | Copies the image into one folder per run (`run-01` … `run-10` by default), starts every run at the same time, waits for all of them and gathers the results. |
| `gather-results.sh <campaign-dir> [destination]` | Moves the JSON files of every run into one folder per configuration, numbered `1`, `2`, …, the layout `results/new_results/` uses. |

## Running

```bash
scripts/run-campaign.sh coverage
scripts/run-campaign.sh performance
```

Each run evaluates `MatePaperBlocExperiment runDuring: <DURATION>` (coverage) or `MatePaperBlocPerformanceExperiment runDuring: <DURATION>` (performance). `DURATION` is the time **per configuration**, and the experiment runs its 5 configurations one after the other, so a run lasts about 5 × `DURATION`. The default is `2 minutes`, for testing; for the paper:

```bash
DURATION="1 hour" scripts/run-campaign.sh coverage
```

It starts 10 runs by default. Give another number as the second argument, or in `RUNS`:

```bash
scripts/run-campaign.sh coverage 3
RUNS=3 scripts/run-campaign.sh performance
```

To leave it running for the night after closing the ssh session:

```bash
DURATION="1 hour" nohup scripts/run-campaign.sh coverage > coverage.log 2>&1 &
```

## Where everything goes

Everything lives in `MATE_WORK_DIR` (default `$HOME/mate-experiments`):

```
mate-experiments/
  base/                        Pharo, the VM and Mate.image (build.log, build-info.txt)
  coverage-20261207-220000/
    build-info.txt             Pharo version, Mate and Ume commits, experiment and duration
    run-01/ … run-10/          each run's image, run.log and exit-code
    results/
      MateBlocCompleteGrammar/
        MatePaperBlocExperiment-MateBlocCompleteGrammar1.json … 10.json
      ...
```

To add the runs to the paper's results, gather into the results folder; numbering continues after the files already there and never overwrites:

```bash
scripts/gather-results.sh ~/mate-experiments/coverage-20261207-220000 results/new_results/bloc
```

## Notes

- `REBUILD=1` builds the image again, for example after pushing changes to Mate. `UME_REPOSITORY` and `MATE_REPOSITORY` load another branch, such as `github://FedeLoch/Mate:my-branch`.
- Each Pharo step of the build stops after `STEP_TIMEOUT` (default `2h`), so a stuck load fails instead of hanging.
- The runs compete for the machine: check that it has enough memory for as many images as runs at the same time. Method calls and paths do not depend on it, but the times in the performance campaign do, so running the two campaigns at the same time slows both.
