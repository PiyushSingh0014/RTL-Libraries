#!/bin/bash
# build, lay out and simulate the D latch
# run from ~/524ec0014/FA :  bash logic_designs/d_latch/run.sh
virtuoso -nograph -replay logic_designs/d_latch/dlatch_build.il  > build_dlatch.log 2>&1
cat build_result.txt
virtuoso -nograph -replay logic_designs/d_latch/dlatch_layout.il > layout_dlatch.log 2>&1
grep -E "saved|ERROR|warning" layout_result.txt
virtuoso -nograph -replay logic_designs/d_latch/dlatch_sim.ocn   > sim_dlatch.log 2>&1
tail -1 sim_dlatch.log
