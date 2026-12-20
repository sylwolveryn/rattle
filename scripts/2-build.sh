#!/bin/bash
# Compiles src/ to build/hello with Rattle's bootstrap compiler, which runs on AnTT. No contract is checked.
# Usage: 2-build.sh [ROOT_FILE OUTPUT]
set -euo pipefail

LAB=${LAB:-$HOME/rattle-lab}
here=$(cd "$(dirname "$0")/.." && pwd)
rattle=$LAB/src/rattle
root=${1:-src/main.rt} output=${2:-build/hello}

cd "$here"
mkdir -p build "$LAB/work"
export ANTT=$rattle/build/cargo/release/antt

# A run resumes from its folder of steps, so each version of the sources gets its own, with its own cache.
hash_of() { find "$@" -name '*.rt' | sort | xargs cat | sha256sum | cut -c -16; }
library=$(hash_of mini_std)
export WORK=$LAB/work/$library-$(hash_of "$(dirname "$root")") ANTT_CACHE_DIR=
ANTT_CACHE_DIR=$WORK.cache

# The steps for core and std depend on nothing in src/, so they are copied from an earlier build.
seed() {
  local from=$1 first file name
  first=$(head -c 200 "$from/Crate_hello" | sed -En '1s/^[^=]*= \[\]; count = ([0-9]+).*/\1/p')
  [ "$first" ] || return 0
  mkdir -p "$WORK/src"
  : > "$WORK/src/Lib.antt"
  for file in "$from"/{Syntax*_,Part*_,Imported_,Crate_}{core,std} "$from"/Mir*; do
    name=${file##*/}
    case $name in
      *.*) continue ;;
      Mir*) ((${name#Mir} < first)) || continue ;;
    esac
    [ -s "$file" ] && [ -s "$from/src/$name.antt" ] || continue
    cp "$file" "$WORK/"
    cp "$from/src/$name.antt" "$WORK/src/"
    echo "pub mod $name" >> "$WORK/src/Lib.antt"
  done
  cp -r "$from.cache" "$ANTT_CACHE_DIR"
  echo "copied the library's steps from $from"
}
if [ ! -d "$WORK" ]; then
  earlier=$(ls -td "$LAB/work/$library"-*/Whole.done 2> /dev/null | head -1 || true)
  [ -z "$earlier" ] || seed "${earlier%/Whole.done}"
fi

crates=$(mktemp)
trap 'rm -f "$crates"' EXIT
cat > "$crates" <<END
core $rattle/library/core/src/lib.rt
std $here/mini_std/lib.rt
hello $here/$root std
END

# Each job may take 2 GiB, so only as many run as fit. One that needs more is run again, with fewer beside it.
export JOB_MEMORY=${JOB_MEMORY:-2}
fit=$(awk -v each="$JOB_MEMORY" '/^MemAvailable/ { print int($2 / (each * 1100000)) }' /proc/meminfo)
cores=$(nproc)
export JOBS=${JOBS:-$((fit < 1 ? 1 : fit < cores ? fit : cores))}
echo "steps are in $WORK, jobs: $JOBS"
"$rattle/reference/stage0/stage0.sh" --unproved "$crates" "$LAB/program"
touch "$WORK/Whole.done"
install "$LAB/program" "$output"
ls -l "$output"
