# Portable hosted-layer lookup verification

Baseline: TelegramMessenger/Loom aee0f2dc779e8b875625a5560fb0f5f337f9317a.
Candidate: govbss-spec/Loom 5f66b0e (source and tests match the verification
commit 5039f75607efcc370744e98c8fe14a030b86a5e7).
The workflow checks Linux with Swift 6.3.3, Release without WMO, running a
single pinned available CPU. Both revisions use the same synthetic driver and
toolchain. The workload times lookups or update plus lookups, not drawing or
native display presentation. There are 6 alternating pairs across 56 scenarios,
plus 8 focused pairs of 128 half-hosted rows with an update.

The Mac comparison used macOS 26.5.1 / arm64 / Swift 6.3.3 Release (SwiftPM's
default WMO). It built the LoomUI and LoomCompiler targets in portable mode,
linked the harness with the regular Release module objects, saved the baseline
binary, changed only the two candidate source/test files, then rebuilt LoomUI
using SwiftPM's actual module command and linked the candidate. Both binaries
were run one at a time, with alternating order.

`mac-results/mac-paired-results.json` includes all samples for the six full
pairs and eight focused pairs. `mac-summary.json` has pooled p50/p95 and pair
wins per scenario. The three small 32-half scenarios with higher pooled p95
were repeated in 12 additional pairs; those results are reported separately as
`mac-control32-*.json`. The instruction counts are process totals from
`/usr/bin/time -l`, including initialization, not per-frame counts. All
tests checked the number of hosted content matches. No user images, accounts,
or private application data are used.

To reproduce on Linux, use the included workflow or run the two Release
builds in `run-linux.sh` and the paired driver. On macOS the same source
can also be compiled by enabling DOT_HOSTED_BENCH and LOOM_PORTABLE in
the verification branch, and running the dedicated SwiftPM product.
