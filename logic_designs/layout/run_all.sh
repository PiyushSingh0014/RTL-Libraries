#!/bin/bash
# build, lay out and simulate every gate in logic_designs/layout
# run from ~/524ec0014/FA :  bash logic_designs/layout/run_all.sh
for d in not_gate:not nand_gate:nand nor_gate:nor and_gate:and \
         or_gate:or xor_gate:xor xnor_gate:xnor; do
  f=${d%%:*}; p=${d##*:}
  echo "---- $f ----"
  virtuoso -nograph -replay logic_designs/layout/$f/${p}_build.il > build_$p.log 2>&1
  cat build_result.txt
  virtuoso -nograph -replay logic_designs/layout/$f/${p}_layout.il > layout_$p.log 2>&1
  grep -E "saved|ERROR|warning" layout_result.txt
  virtuoso -nograph -replay logic_designs/layout/$f/${p}_sim.ocn > sim_$p.log 2>&1
  tail -1 sim_$p.log
done
