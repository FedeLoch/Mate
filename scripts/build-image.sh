#!/usr/bin/env bash
# Builds the base Pharo image with Ume and Mate-Experiments, once.
# Every run of run-campaign.sh starts from a copy of this image.
#
# Usage: scripts/build-image.sh
#
# Environment:
#   MATE_WORK_DIR   where images and runs live (default: $HOME/mate-experiments)
#   PHARO_VERSION   Pharo version for get.pharo.org (default: 130, i.e. Pharo 13)
#   UME_REPOSITORY  Metacello repository of Ume (default: github://FedeLoch/Ume:main)
#   MATE_REPOSITORY Metacello repository of Mate (default: github://FedeLoch/Mate:main)
#   CAIRO_PLUGIN_URL    git URL of CairoPlugin, which defines UmeBlocRender (default: git@github.com:tesonep/CairoPlugin.git).
#                       The repository is private: the user running the build needs an SSH key with access to it
#                       (with sudo, that is root's key), or an HTTPS URL with a token.
#   CAIRO_PLUGIN_COMMIT commit of CairoPlugin to load (default: 499d71a, the one of the image that produced the paper's results)
#   STEP_TIMEOUT    maximum time of each Pharo step, for `timeout` (default: 2h), so that a stuck load fails
#   REBUILD=1       build again even if the image already exists

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="${MATE_WORK_DIR:-$HOME/mate-experiments}"
PHARO_VERSION="${PHARO_VERSION:-130}"
UME_REPOSITORY="${UME_REPOSITORY:-github://FedeLoch/Ume:main}"
MATE_REPOSITORY="${MATE_REPOSITORY:-github://FedeLoch/Mate:main}"
CAIRO_PLUGIN_URL="${CAIRO_PLUGIN_URL:-git@github.com:tesonep/CairoPlugin.git}"
CAIRO_PLUGIN_COMMIT="${CAIRO_PLUGIN_COMMIT:-499d71a39355d5bb4c4db99910f392d78b85e0ec}"
STEP_TIMEOUT="${STEP_TIMEOUT:-2h}"
mkdir -p "$WORK_DIR"
BASE_DIR="$(cd "$WORK_DIR" && pwd)/base"

# build-info.txt is written only at the end of a successful build, so a build that
# failed halfway (an image without some class) is built again.
if [[ -f "$BASE_DIR/build-info.txt" && "${REBUILD:-0}" != "1" ]]; then
  echo "Base image already built: $BASE_DIR/Mate.image (REBUILD=1 to build it again)"
  exit 0
fi

# Runs a Pharo step, stopping it after STEP_TIMEOUT where `timeout` exists (Linux).
pharo_step() {
  if command -v timeout > /dev/null; then
    timeout "$STEP_TIMEOUT" ./pharo "$@"
  else
    ./pharo "$@"
  fi
}

rm -rf "$BASE_DIR"
mkdir -p "$BASE_DIR"
cd "$BASE_DIR"

echo "Downloading Pharo $PHARO_VERSION and its VM into $BASE_DIR"
curl -fsSL "https://get.pharo.org/64/${PHARO_VERSION}+vm" | bash

./pharo Pharo.image save Mate

# onWarningLog: without a UI nobody can proceed on load warnings (such as missing
# dependencies of inspector extensions), so Metacello logs them and goes on.
echo "Loading Ume from $UME_REPOSITORY; this takes a while"
pharo_step Mate.image eval --save "
Metacello new
  baseline: 'Ume';
  repository: '$UME_REPOSITORY';
  onConflictUseIncoming;
  onWarningLog;
  load.
'loaded'" 2>&1 | tee build.log

# CairoPlugin is private, so Iceberg would wait forever for credentials. Clone it with
# git first, failing at once if there is no access, and let Metacello load the local clone.
echo "Cloning CairoPlugin from $CAIRO_PLUGIN_URL at $CAIRO_PLUGIN_COMMIT"
if ! GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=30" \
     git clone -q "$CAIRO_PLUGIN_URL" CairoPlugin; then
  echo "error: cannot clone $CAIRO_PLUGIN_URL; this user needs access to the private repository (an SSH key, or CAIRO_PLUGIN_URL with a token)" >&2
  exit 1
fi
git -C CairoPlugin checkout -q "$CAIRO_PLUGIN_COMMIT"

# The baseline has no groups, so the default load includes CairoPlugin-Tests, which defines UmeBlocRender.
echo "Loading CairoPlugin from the clone"
pharo_step Mate.image eval --save "
Metacello new
  baseline: 'CairoPlugin';
  repository: 'gitlocal://$BASE_DIR/CairoPlugin/smalltalksrc';
  onConflictUseIncoming;
  onWarningLog;
  load.
'loaded'" 2>&1 | tee -a build.log

echo "Loading Mate (experiments group) from $MATE_REPOSITORY"
pharo_step Mate.image eval --save "
Metacello new
  baseline: 'Mate';
  repository: '$MATE_REPOSITORY';
  onConflictUseIncoming;
  onWarningLog;
  load: 'experiments'.
'loaded'" 2>&1 | tee -a build.log

# Errors in Bloc layout and drawing must reach Mate, as in the paper's image.
echo "Disabling the Bloc error handlers"
pharo_step Mate.image st --save --quit "$SCRIPT_DIR/bloc-patches.st" 2>&1 | tee -a build.log
if ! grep -q "Patched BlElement>>measure:" build.log; then
  echo "error: the Bloc patches were not applied; see $BASE_DIR/build.log" >&2
  exit 1
fi

# Stop here if a class the campaigns need is missing.
missing=$(pharo_step Mate.image eval "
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
  echo "ume: $UME_REPOSITORY"
  echo "mate: $MATE_REPOSITORY"
  echo "cairo plugin: $CAIRO_PLUGIN_URL $CAIRO_PLUGIN_COMMIT"
  for repo in Mate Ume; do
    echo "$repo main: $(git ls-remote "https://github.com/FedeLoch/$repo.git" main 2>/dev/null | cut -f1)"
  done
} > build-info.txt
cat build-info.txt
echo "Base image ready: $BASE_DIR/Mate.image"
