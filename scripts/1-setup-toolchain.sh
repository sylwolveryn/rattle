#!/bin/bash
# Builds AnTT, the proof assistant that runs Rattle's bootstrap compiler, inside ~/rattle-lab (WSL/Linux).
# Everything, including the Rust toolchain, stays in that folder. Remove it all with: rm -rf ~/rattle-lab
set -euo pipefail

LAB=${LAB:-$HOME/rattle-lab}
export RUSTUP_HOME=$LAB/rustup CARGO_HOME=$LAB/cargo
export PATH=$CARGO_HOME/bin:/usr/local/bin:/usr/bin:/bin
mkdir -p "$LAB"

if [ ! -d "$LAB/src/.git" ]; then
  # Skips the 380 MB Mathlib translation, which the compiler doesn't use.
  git clone --depth 1 --filter=blob:none --no-checkout https://github.com/anthropics/rattle "$LAB/src"
  git -C "$LAB/src" sparse-checkout set --no-cone '/*' '!/antt/mathlib/'
  git -C "$LAB/src" checkout
fi
echo "rattle commit: $(git -C "$LAB/src" rev-parse HEAD)"

if [ ! -x "$CARGO_HOME/bin/rustup" ]; then
  base=https://static.rust-lang.org/rustup/dist/x86_64-unknown-linux-gnu
  mkdir -p "$LAB/download" && cd "$LAB/download"
  curl --proto '=https' --tlsv1.2 -fsSLO "$base/rustup-init"
  echo "$(curl -fsSL "$base/rustup-init.sha256" | cut -d' ' -f1)  rustup-init" | sha256sum --check
  chmod +x rustup-init
  ./rustup-init -y --no-modify-path --profile minimal --default-toolchain none
fi
cd "$LAB/src/antt" && rustup toolchain install && rustup target add x86_64-unknown-linux-musl

cd "$LAB/src/rattle"
set +u; source bootstrap/steps.sh; set -u
# The project's own lighter settings, which keep the linker within 8 GB of memory.
build_antt --config profile.release.lto=false --config profile.release.codegen-units=16
ls -l build/cargo/release/antt
echo "AnTT is ready."
