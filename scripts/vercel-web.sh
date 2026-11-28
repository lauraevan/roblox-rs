#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$PWD/.web-tools/bin:${CARGO_HOME:-/rust}/bin:/rust/bin:$HOME/.cargo/bin:$PATH"
export RUSTUP_TOOLCHAIN=1.99.1
case "${1:-build}" in
  install)
    rustup toolchain install "$RUSTUP_TOOLCHAIN" --profile minimal --component rust-src --target wasm32-unknown-unknown
    mkdir -p .web-tools/bin
    if ! (curl -fsSL --retry 3 https://github.com/wasm-bindgen/wasm-bindgen/releases/download/0.2.130/wasm-bindgen-0.2.130-x86_64-unknown-linux-musl.tar.gz -o .web-tools/bindgen.tgz &&
          tar -xzf .web-tools/bindgen.tgz -C .web-tools/bin --strip-components=1 &&
          test "$(wasm-bindgen --version)" = "wasm-bindgen 0.2.130"); then
      cargo install wasm-bindgen-cli --version 0.2.130 --locked --root "$PWD/.web-tools" --force
    fi
    wasm-bindgen --version
    ;;
  build)
    cargo xtask web --release
    for d in assets/content assets/platform-content/pc assets/inexperience tests/places; do
      if [ -d "$d" ]; then cp -a --parents "$d" dist/web; fi
    done
    test -s dist/web/mt/player_bg.wasm
    test -s dist/web/st/player_bg.wasm
    ;;
  *) exit 2 ;;
esac
