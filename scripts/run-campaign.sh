#!/usr/bin/env bash
# Runs a campaign several times in parallel, each run in its own copy of the base image
# and its own folder, then gathers the results of all the runs.
#
# Usage: scripts/run-campaign.sh coverage|performance [runs]
#
#   coverage     runs `MatePaperBlocExperiment runDuring: <DURATION>`
#   performance  runs `MatePaperBlocPerformanceExperiment runDuring: <DURATION>`
#   runs         number of parallel runs (default: $RUNS, or 10)
#
# Each run evaluates every configuration of the experiment one after the other,
# so a run lasts about 5 x DURATION (5 configurations).
#
# Environment:
#   DURATION       Pharo expression for the time per configuration (default: 2 minutes)
#   RUNS           number of parallel runs when the runs argument is not given (default: 10)
#   MATE_WORK_DIR  where images and runs live (default: $HOME/mate-experiments)
#
# To leave it running after closing the ssh session:
#   nohup scripts/run-campaign.sh coverage > coverage.log 2>&1 &

set -euo pipefail

# Time per configuration. For the paper: DURATION="1 hour".
DURATION="${DURATION:-2 minutes}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="${MATE_WORK_DIR:-$HOME/mate-experiments}"
BASE_DIR="$WORK_DIR/base"

CAMPAIGN="${1:-}"
RUNS="${2:-${RUNS:-10}}"

case "$CAMPAIGN" in
  coverage) EXPERIMENT=MatePaperBlocExperiment ;;
  performance) EXPERIMENT=MatePaperBlocPerformanceExperiment ;;
  *) echo "usage: $0 coverage|performance [runs]" >&2; exit 2 ;;
esac

if ! [[ "$RUNS" =~ ^[1-9][0-9]*$ ]]; then
  echo "error: runs must be a positive number, got '$RUNS'" >&2
  exit 2
fi

"$SCRIPT_DIR/build-image.sh"

CAMPAIGN_DIR="$WORK_DIR/$CAMPAIGN-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$CAMPAIGN_DIR"
cp "$BASE_DIR/build-info.txt" "$CAMPAIGN_DIR/"
echo "experiment: $EXPERIMENT runDuring: $DURATION" >> "$CAMPAIGN_DIR/build-info.txt"

echo "Starting $RUNS runs of $EXPERIMENT runDuring: $DURATION in $CAMPAIGN_DIR"
pids=()
for i in $(seq -w 1 "$RUNS"); do
  run_dir="$CAMPAIGN_DIR/run-$i"
  mkdir -p "$run_dir"
  cp "$BASE_DIR"/Mate.image "$BASE_DIR"/Mate.changes "$BASE_DIR"/*.sources "$run_dir/"
  # The experiment writes its JSON files in the working directory, so each run starts in its own folder.
  (
    cd "$run_dir"
    started=$(date +%s)
    status=0
    "$BASE_DIR/pharo" Mate.image eval "$EXPERIMENT runDuring: $DURATION. 'done'" > run.log 2>&1 || status=$?
    echo "$status" > exit-code
    echo "run-$i finished with exit code $status after $(( $(date +%s) - started )) s"
  ) &
  pids+=($!)
done

for pid in "${pids[@]}"; do
  wait "$pid" || true
done

echo "All runs finished"
"$SCRIPT_DIR/gather-results.sh" "$CAMPAIGN_DIR"
