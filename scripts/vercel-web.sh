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
    # Fetch only public thumbnail images. Preserve cross-origin isolation by serving local copies.
    node --input-type=module <<'NODE' || echo "Classic thumbnails unavailable; catalog will still work."
import {readFile, mkdir, writeFile} from 'node:fs/promises';
const html=await readFile('dist/web/index.html','utf8');
const match=html.match(/<script type="application\/json" id="classic-data">(.*?)<\/script>/s);
if(!match) process.exit(0);
const catalog=JSON.parse(match[1]);
const folder='dist/web/classic-thumbs';
await mkdir(folder,{recursive:true});
async function download(kind, rows) {
  const ids=rows.map(row=>row[0]).join(',');
  const url=kind==='game'
    ? 'https://thumbnails.roblox.com/v1/places/gameicons?placeIds='+ids+'&size=150x150&format=Png&isCircular=false'
    : 'https://thumbnails.roblox.com/v1/assets?assetIds='+ids+'&size=150x150&format=Png&isCircular=false';
  const resp=await fetch(url,{signal:AbortSignal.timeout(20000)});
  if(!resp.ok) throw Error('Thumbnail API '+resp.status);
  const {data}=await resp.json();
  const allowed=new Set(rows.map(row=>Number(row[0])));
  await Promise.allSettled((data||[]).filter(x=>allowed.has(x.targetId)&&x.state==='Completed'&&x.imageUrl).map(async x=>{
    const u=new URL(x.imageUrl);
    if(u.protocol!=='https:'||!u.hostname.endsWith('.rbxcdn.com'))return;
    const res=await fetch(u,{signal:AbortSignal.timeout(15000)});
    if(!res.ok||!res.headers.get('content-type')?.startsWith('image/'))return;
    const bytes=Buffer.from(await res.arrayBuffer());
    if(bytes.length<2_000_000)await writeFile(folder+'/'+kind+'-'+x.targetId+'.png',bytes);
  }));
  console.log('Classic '+kind+' thumbnail requests complete');
}
await Promise.allSettled([download('game',catalog.games),download('item',catalog.items)]).then(results=>results.forEach(r=>{if(r.status==='rejected')console.warn(String(r.reason))}));
NODE
    test -s dist/web/mt/player_bg.wasm
    test -s dist/web/st/player_bg.wasm
    ;;
  *) exit 2 ;;
esac
