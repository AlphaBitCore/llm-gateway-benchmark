# artifacts/vectorscan — prebuilt libhs (Vectorscan), cached for the "install" build path

`build-box.sh` links this static `libhs.a` into `nexus-ai-gateway` instead of recompiling Vectorscan
on every build. When present it is the fast **install path**; delete it (or bump the ISA) to force a
one-time recompile that repopulates this dir.

## ⚠ THIS BUILD IS NOT PORTABLE — it is CPU-microarchitecture-specific

Built `FAT_RUNTIME=OFF` (single-microarchitecture, no runtime CPU dispatch — sidesteps the
`hs_alloc_scratch` IFUNC dispatch bug) with `-DBUILD_AVX512VBMI=ON`. Consequences:

| | |
|---|---|
| **ISA** | **x86_64 only** — will not load on ARM / Graviton (c7g/c8g). |
| **Microarchitecture** | **requires AVX512VBMI** → runs only on **Intel Ice Lake / Sapphire Rapids and newer** (c6i, c7i). On older CPUs (c5/c5n Skylake·Cascade Lake, older AMD) it **SIGILLs on the first scan**. |
| **Matches this rig?** | ✅ Yes — CFN uses `c6i.4xlarge` (Ice Lake). The gateway box's ISA is what matters, not the builder's. |

**If CFN ever changes the gateway instance family** (e.g. to c5, or Graviton), this cache is INVALID —
delete it so `build-box.sh` recompiles for the new target (for a portable x86_64 build, use a baseline
libhs with no `-DBUILD_AVX512*` flags — slower scan, runs on any x86_64; ARM still needs its own build).

A mismatch is not silent in practice: `setup.sh`'s PII probe runs a real scan at provision time, so a
wrong-ISA libhs makes the gateway SIGILL and the probe fails — caught before any benchmark runs.

## Provenance

- Source: `github.com/VectorCamp/vectorscan` tag `vectorscan/5.4.11`
- cmake: `-DCMAKE_BUILD_TYPE=Release -DFAT_RUNTIME=OFF -DBUILD_AVX512VBMI=ON -DBUILD_SHARED_LIBS=OFF`
- Built + verified on a throwaway c6i.4xlarge (AL2023) 2026-07-03: `hs_alloc_scratch` symbols present,
  statically linked into a 70 MB `nexus-ai-gateway`, runs without SIGILL.
- Link flags (in `build-box.sh`): `CGO_CFLAGS="-Iinclude -Iinclude/hs"  CGO_LDFLAGS="libhs.a -lstdc++ -lm"`
