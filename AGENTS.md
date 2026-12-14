# Afterglow project conventions

Read README.md, FIRST_TASK.md, docs/BASELINE.md and the design brief when starting. Follow the user's current milestone. Update the baseline and next steps with reproducible evidence as development proceeds.

- Keep the original browser game untouched. Build the new game in Godot 4 using GDScript and small, testable systems. Prefer open-source tools and free, appropriately licensed data. Avoid paid services and external publication unless requested.
- Use metres, seconds, kilograms and radians internally. Use km/h in the HUD. World axes are +X east, +Y up and −Z north. Keep separate local origins for the two regions. The study viewer uses a flat approximation solely to plot reference points.
- Use actual road data and document any inferred dimensions or fictional elements. Keep vehicles on the left. Review one-way restrictions, entrances, lane connectivity and kerb positions. No connecting pins to fabricate roads. Preserve the original nine-point file and keep derived layers separate.
- Keep the 120 Hz test setting until measurement warrants a change. Record engine version, physics rate and test parameters when comparing results. Never equate a test fixture with real crash validation.
- Run bash cloud/check.sh before and after substantive changes. Extend it with tests for new behaviour. Keep the study viewer accessible even after adding the main driving scene. Include *.geojson in non-resource export filters if the executable needs to load those files.
- Keep the M2 MacBook Air with 8 GB as the initial play target. Report measured hardware and distinguish simulation throughput from rendered frame rate. Only claim visual verification after viewing rendered frames.
- Keep private source and downloads in the project workspace. No account secrets, heavy map dumps, imported caches or generated captures in version control. Preserve work through a private project snapshot or existing Git workflow.
