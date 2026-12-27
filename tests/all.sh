#!/bin/sh
# All rule tests in 4 parts at the same time, then the tests of speed alone. Run it in the folder of the project.
out=$(mktemp -d)
for i in 1 2 3 4; do
	godot --headless --path . --script tests/run_tests.gd -- $i/4 > "$out/$i.log" 2>&1 &
done
wait
godot --headless --path . --script tests/run_tests.gd -- speed > "$out/speed.log" 2>&1
grep -hE "FAIL|failed: |SCRIPT ERROR" "$out"/*.log
grep -E "checks, " "$out"/*.log
