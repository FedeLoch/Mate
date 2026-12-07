#!/usr/bin/env bash
# Builds the base Pharo image with Mate, Mate-Experiments and Ume, once.
# Every run of run-campaign.sh starts from a copy of this image.
#
# Usage: scripts/build-image.sh
#
# Environment:
#   MATE_WORK_DIR   where images and runs live (default: $HOME/mate-experiments)
#   PHARO_VERSION   Pharo version for get.pharo.org (default: 130, i.e. Pharo 13)
#   MATE_REPOSITORY Metacello repository of Mate (default: github://FedeLoch/Mate:main)
#   CAIRO_PLUGIN_REPOSITORY  Metacello repository of CairoPlugin, which defines UmeBlocRender,
#                   the Bloc benchmark (default: the commit of the image that produced the paper's results)
#   REBUILD=1       build again even if the image already exists

set -euo pipefail

WORK_DIR="${MATE_WORK_DIR:-$HOME/mate-experiments}"
PHARO_VERSION="${PHARO_VERSION:-130}"
MATE_REPOSITORY="${MATE_REPOSITORY:-github://FedeLoch/Mate:main}"
CAIRO_PLUGIN_REPOSITORY="${CAIRO_PLUGIN_REPOSITORY:-github://tesonep/CairoPlugin:499d71a39355d5bb4c4db99910f392d78b85e0ec/smalltalksrc}"
BASE_DIR="$WORK_DIR/base"

if [[ -f "$BASE_DIR/Mate.image" && "${REBUILD:-0}" != "1" ]]; then
  echo "Base image already built: $BASE_DIR/Mate.image (REBUILD=1 to build it again)"
  exit 0
fi

rm -rf "$BASE_DIR"
mkdir -p "$BASE_DIR"
cd "$BASE_DIR"

echo "Downloading Pharo $PHARO_VERSION and its VM into $BASE_DIR"
curl -fsSL "https://get.pharo.org/64/${PHARO_VERSION}+vm" | bash

./pharo Pharo.image save Mate

# The experiments group loads Mate-Experiments, which requires Mate, Moose and Ume.
echo "Loading Mate (experiments group) from $MATE_REPOSITORY; this takes a while"
./pharo Mate.image eval --save "
Metacello new
  baseline: 'Mate';
  repository: '$MATE_REPOSITORY';
  onConflictUseIncoming;
  onUpgrade: [ :ex | ex useIncoming ];
  load: 'experiments'.
'loaded'" 2>&1 | tee build.log

# UmeBlocRender, which the Bloc experiments call to render each input, lives in CairoPlugin-Tests.
# It renders with BARenderer (Alexandrie), so the native Cairo plugin is not needed.
echo "Loading CairoPlugin from $CAIRO_PLUGIN_REPOSITORY"
./pharo Mate.image eval --save "
Metacello new
  baseline: 'CairoPlugin';
  repository: '$CAIRO_PLUGIN_REPOSITORY';
  onConflictUseIncoming;
  onUpgrade: [ :ex | ex useIncoming ];
  load.
'loaded'" 2>&1 | tee -a build.log

# Stop here if a class the campaigns need is missing.
missing=$(./pharo Mate.image eval "
(#(#MatePaperBlocExperiment #MatePaperBlocPerformanceExperiment #MateBlocCompleteGrammar #UmeBlocRender #MethodProfiler)
  reject: [ :name | Smalltalk hasClassNamed: name ]) asArray")
echo "Missing classes: $missing"
if [[ "$missing" != "#()" ]]; then
  echo "error: the image lacks classes the campaigns need; see $BASE_DIR/build.log" >&2
  exit 1
fi

# Record what was loaded, to know later which version of Mate produced the results.
{
  echo "built: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "pharo: $PHARO_VERSION"
  echo "repository: $MATE_REPOSITORY"
  echo "cairo plugin: $CAIRO_PLUGIN_REPOSITORY"
  for repo in Mate Ume; do
    echo "$repo main: $(git ls-remote "https://github.com/FedeLoch/$repo.git" main 2>/dev/null | cut -f1)"
  done
} > build-info.txt
cat build-info.txt
echo "Base image ready: $BASE_DIR/Mate.image"
