# Portable hosted-layer lookup v2 verification

Baseline: aee0f2dc779e8b875625a5560fb0f5f337f9317a.
Candidate: govbss-spec/Loom 787cf4dc9a9d3a0fa988dd508305bf8100f501b9, with matching source and tests.
The second candidate keeps original linear lookup for up to 32 mounted layers
and isolates the index path. This rechecks the small-list overhead found on
Linux in v1. Same Swift 6.3.3 Release no-WMO build, pinned available CPU,
same synthetic driver and 56 scenarios, 6 paired runs plus 8 focused pairs.
These are portable lookup/update timings, not display or native rendering FPS.

Mac recheck: same Swift 6.3.3 Release (WMO) objects, baseline aee0f2d,
candidate 787cf4d. Six alternating paired runs of seven selected synthetic
scenarios, 60 observations per run per scenario, 10 warmups. Raw samples and
summary in mac-v2-results. The large workloads improve consistently, but
small standalone lookups still show a small overhead (p50 +6–11%,
0.13–1.4 microseconds per lookup sweep); 32-half update p95 is unchanged
within noise, and 8-half lookup p95 is noisy (+14.7%, 3 of 6 wins).
No claim of zero regressions. This is not an arena benchmark.
