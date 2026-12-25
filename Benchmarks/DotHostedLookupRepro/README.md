# Portable hosted-layer lookup v2 verification

Baseline: aee0f2dc779e8b875625a5560fb0f5f337f9317a.
Candidate: govbss-spec/Loom 787cf4dc9a9d3a0fa988dd508305bf8100f501b9, with matching source and tests.
The second candidate keeps original linear lookup for up to 32 mounted layers
and isolates the index path. This rechecks the small-list overhead found on
Linux in v1. Same Swift 6.3.3 Release no-WMO build, pinned available CPU,
same synthetic driver and 56 scenarios, 6 paired runs plus 8 focused pairs.
These are portable lookup/update timings, not display or native rendering FPS.
