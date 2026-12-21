#!/bin/bash
# build and simulate every design in logic_designs/transmission_gate
# run from ~/524ec0014/FA :  bash logic_designs/transmission_gate/run_all.sh
for d in inv_gate:inv and_gate:and or_gate:or nand_gate:nand nor_gate:nor \
         xor_gate:xor xnor_gate:xnor half_adder:ha full_adder:fa \
         half_subtractor:hs full_subtractor:fs; do
  f=${d%%:*}; p=${d##*:}
  echo "---- $f ----"
  virtuoso -nograph -replay logic_designs/transmission_gate/$f/${p}_build.il > build_$p.log 2>&1
  cat build_result.txt
  virtuoso -nograph -replay logic_designs/transmission_gate/$f/${p}_sim.ocn > sim_$p.log 2>&1
  tail -1 sim_$p.log
done
