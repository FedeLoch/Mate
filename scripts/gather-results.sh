#!/usr/bin/env bash
# Moves the JSON results of every run of a campaign into one folder per configuration,
# numbering the files of each configuration, as results/new_results/ expects them:
#
#   <destination>/<Configuration>/<Experiment>-<Configuration><N>.json
#
# Usage: scripts/gather-results.sh <campaign-dir> [destination]
#
#   campaign-dir  folder written by run-campaign.sh, holding run-01, run-02, ...
#   destination   default: <campaign-dir>/results
#
# Numbering continues after the files already in the destination, so gathering a second
# campaign into the same destination adds runs 6 to 10 after runs 1 to 5, and never overwrites.
# The run folders keep their logs.

set -euo pipefail

CAMPAIGN_DIR="${1:?usage: $0 <campaign-dir> [destination]}"
CAMPAIGN_DIR="$(cd "$CAMPAIGN_DIR" && pwd)"
DESTINATION="${2:-$CAMPAIGN_DIR/results}"
mkdir -p "$DESTINATION"

shopt -s nullglob
runs=("$CAMPAIGN_DIR"/run-*/)
if (( ${#runs[@]} == 0 )); then
  echo "error: no run-* folders in $CAMPAIGN_DIR" >&2
  exit 1
fi

moved=0
for run_dir in "${runs[@]}"; do
  run=$(basename "$run_dir")
  status=$(cat "$run_dir/exit-code" 2>/dev/null || echo "unknown")
  files=("$run_dir"/MatePaper*-*.json)
  echo "$run: exit code $status, ${#files[@]} result files"
  if [[ "$status" != "0" ]]; then
    echo "  warning: $run did not end well; see $run_dir/run.log" >&2
  fi

  for file in "${files[@]}"; do
    name=$(basename "$file" .json)       # MatePaperBlocExperiment-MateBlocCompleteGrammar
    experiment=${name%%-*}
    configuration=${name#*-}
    target_dir="$DESTINATION/$configuration"
    mkdir -p "$target_dir"
    n=1
    while [[ -e "$target_dir/$experiment-$configuration$n.json" ]]; do
      n=$((n + 1))
    done
    mv "$file" "$target_dir/$experiment-$configuration$n.json"
    echo "  $configuration -> $experiment-$configuration$n.json"
    moved=$((moved + 1))
  done
done

echo "Moved $moved result files into $DESTINATION"
for dir in "$DESTINATION"/*/; do
  count=$(ls "$dir"*.json 2>/dev/null | wc -l | tr -d ' ')
  echo "  $(basename "$dir"): $count runs"
done
