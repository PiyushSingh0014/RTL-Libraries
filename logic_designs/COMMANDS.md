# Commands — quick reference

How to run everything in `logic_designs.zip` on the lab machine (vlsi-5,
Virtuoso IC6.1.8, Spectre 21.1, PVS 22.20, gpdk045).
Design details, rules and folder information are in `README.md`.

---

## 1. Every new terminal

```
cd ~/524ec0014/FA
csh
source /home/install/cshrc
bash
```
- `csh` + `source` loads the Cadence tools.
- `bash` afterwards, because commands like `2>&1` and `2>/dev/null` do not
  work in csh ("Ambiguous output redirect").
- Always run from `~/524ec0014/FA` (that folder has the `cds.lib`).

## 2. Unpack the zip

```
cd ~/524ec0014/FA
rm -rf logic_designs          # only if an older copy is there
unzip logic_designs.zip
```

## 3. Build, lay out and simulate from the terminal

General form (no window opens, results go to log files):

| What | Command |
|---|---|
| build schematics, symbols, testbench | `virtuoso -nograph -replay <folder>/<x>_build.il > build.log 2>&1` |
| check the build | `cat build_result.txt` |
| make the layout (layout folders only) | `virtuoso -nograph -replay <folder>/<x>_layout.il > layout.log 2>&1` |
| check the layout | `cat layout_result.txt` |
| run the transient simulation | `virtuoso -nograph -replay <folder>/<x>_sim.ocn > sim.log 2>&1` |
| check the simulation | `tail -5 sim.log` (last line `simulation done`) |

Good results:
- `build_result.txt`: `library ...: ok`, every cell `saved, check (errors warnings) = (0 0)`, `build done`.
- `layout_result.txt`: every cell `layout saved`, no `ERROR`, `layout done`.

Order: build first, then layout, then simulation.

### Everything in one go

| Set | Command |
|---|---|
| transmission-gate designs (11) | `bash logic_designs/transmission_gate/run_all.sh` |
| pass-transistor designs (11) | `bash logic_designs/pass_transistor/run_all.sh` |
| CMOS gates with layout (7) | `bash logic_designs/layout/run_all.sh` |
| D latch | `bash logic_designs/d_latch/run.sh` |

### File names per design

Transmission gate — `logic_designs/transmission_gate/<folder>/`:

| Design | Folder | Build | Simulation | Library |
|---|---|---|---|---|
| NOT | `inv_gate` | `inv_build.il` | `inv_sim.ocn` | `INV_TG` |
| AND | `and_gate` | `and_build.il` | `and_sim.ocn` | `AND_TG` |
| OR | `or_gate` | `or_build.il` | `or_sim.ocn` | `OR_TG` |
| NAND | `nand_gate` | `nand_build.il` | `nand_sim.ocn` | `NAND_TG` |
| NOR | `nor_gate` | `nor_build.il` | `nor_sim.ocn` | `NOR_TG` |
| XOR | `xor_gate` | `xor_build.il` | `xor_sim.ocn` | `XOR_TG` |
| XNOR | `xnor_gate` | `xnor_build.il` | `xnor_sim.ocn` | `XNOR_TG` |
| Half adder | `half_adder` | `ha_build.il` | `ha_sim.ocn` | `HA_TG` |
| Full adder | `full_adder` | `fa_build.il` | `fa_sim.ocn` | `FA_TG` |
| Half subtractor | `half_subtractor` | `hs_build.il` | `hs_sim.ocn` | `HS_TG` |
| Full subtractor | `full_subtractor` | `fs_build.il` | `fs_sim.ocn` | `FS_TG` |

Pass transistor — `logic_designs/pass_transistor/<same folder>/`: same
names with `_pt` (`and_pt_build.il`, `and_pt_sim.ocn`), libraries `<X>_PT`.

CMOS with layout — `logic_designs/layout/<folder>/`:

| Design | Folder | Build | Layout | Simulation | Library | Top cell |
|---|---|---|---|---|---|---|
| NOT | `not_gate` | `not_build.il` | `not_layout.il` | `not_sim.ocn` | `NOT_CMOS` | `inv` |
| NAND | `nand_gate` | `nand_build.il` | `nand_layout.il` | `nand_sim.ocn` | `NAND_CMOS` | `nand2` |
| NOR | `nor_gate` | `nor_build.il` | `nor_layout.il` | `nor_sim.ocn` | `NOR_CMOS` | `nor2` |
| AND | `and_gate` | `and_build.il` | `and_layout.il` | `and_sim.ocn` | `AND_CMOS` | `and2` |
| OR | `or_gate` | `or_build.il` | `or_layout.il` | `or_sim.ocn` | `OR_CMOS` | `or2` |
| XOR | `xor_gate` | `xor_build.il` | `xor_layout.il` | `xor_sim.ocn` | `XOR_CMOS` | `xor2` |
| XNOR | `xnor_gate` | `xnor_build.il` | `xnor_layout.il` | `xnor_sim.ocn` | `XNOR_CMOS` | `xnor2` |

D latch — `logic_designs/d_latch/`: `dlatch_build.il`, `dlatch_layout.il`,
`dlatch_sim.ocn`, library `DLATCH_CMOS`, top cell `dlatch`.

Example — CMOS AND from start to end:
```
virtuoso -nograph -replay logic_designs/layout/and_gate/and_build.il  > build.log 2>&1
cat build_result.txt
virtuoso -nograph -replay logic_designs/layout/and_gate/and_layout.il > layout.log 2>&1
cat layout_result.txt
virtuoso -nograph -replay logic_designs/layout/and_gate/and_sim.ocn   > sim.log 2>&1
tail -5 sim.log
```

## 4. Open Virtuoso

```
cd ~/524ec0014/FA
virtuoso &
```
The first window is the **CIW** (title "Virtuoso 6.1.8-64b – Log: …").
Its bottom line is where SKILL commands are typed (one line at a time).
SKILL commands never work in the terminal.

## 5. Open schematic, symbol, testbench

1. CIW → **Tools → Library Manager**.
2. Click the library (e.g. `AND_CMOS`, `XOR_TG`, `FA_PT`).
3. Click the cell, double-click the view:

| To see | Cell | View |
|---|---|---|
| the circuit | top cell (`and2`, `xor_tg`, `fa_pt`, `dlatch`, …) | `schematic` |
| the symbol | top cell | `symbol` |
| the testbench | `<top>_tb` (`and2_tb`, `xor_tb`, `dlatch_tb`, …) | `schematic` |
| a sub-cell | `inv`, `tg`, `pt`, `rbuf`, `nand2`, `nor2` | `schematic` / `symbol` |
| the layout | top cell (CMOS and D latch only) | `layout` |

Schematic keys:

| Key | Action |
|---|---|
| **E** | descend into the selected instance |
| **Ctrl+E** | go back up |
| **F** | fit view |
| **Q** | properties of the selected object |
| **L** | wire label (net name) |
| toolbar check-and-save button (File → Check and Save) | Check and Save |

## 6. Simulate and see waveforms

In the CIW (Virtuoso open from `~/524ec0014/FA`):
```
load("logic_designs/layout/and_gate/and_sim.ocn")
```
Change the path for any other design, e.g.
```
load("logic_designs/transmission_gate/full_adder/fa_sim.ocn")
load("logic_designs/pass_transistor/xor_gate/xor_pt_sim.ocn")
load("logic_designs/d_latch/dlatch_sim.ocn")
```
It runs the transient (gpdk045 `tt`, VDD 1.0 V) and opens the waveform
window with plain names (`a`, `b`, `y`, …). Delay and power are measured
from this window (Measurements / Calculator).

Conventional way (ADE L), if preferred:
1. Open the testbench schematic → **Launch → ADE L**.
2. **Setup → Model Libraries**:
   `/home/install/FOUNDRY/analog/45nm/models/spectre/gpdk045.scs`, section `tt`.
3. **Variables → Copy From Cellview**, set `VDD = 1.0`, `tr = 20p`, `CL = 2f`.
4. **Analyses → Choose → tran**, stop time 40n (80n for full adder / full subtractor).
5. **Outputs → To Be Plotted → Select On Schematic** (click the input and output wires).
6. **Simulation → Netlist and Run**.

## 7. Open the layout

1. Library Manager → library (e.g. `NAND_CMOS`) → top cell → double-click **layout**.
   Or open the schematic and use **Launch → Layout XL → Open existing**.
2. Keys:

| Key | Action |
|---|---|
| **Shift+F** | show all levels (inside the transistors / sub-cells) |
| **Ctrl+F** | top level only |
| **F** | fit view |
| **K** / **Shift+K** | ruler / clear rulers |
| **Q** | properties (e.g. transistor Bodytie Type, Left / Right Tap) |
| right-click → **Descend Read** | look inside a sub-cell (nand2, inv, nor2) |

Picture of the intended layout: `<top>_layout_plan.png` in each folder.

## 8. DRC (PVS)

In the layout window:
1. **PVS → Run DRC**.
2. **Run Data**: Run Directory, e.g. `~/524ec0014/FA/pvs_drc`
   (make it first: `mkdir -p ~/524ec0014/FA/pvs_drc`).
3. **Rules**:
   - Technology mapping file: `/home/install/FOUNDRY/analog/45nm/pvtech.lib` → **Reload**
   - Technology: `gpdk045_pvs`
   - `/home/install/FOUNDRY/analog/45nm/pvs/pvlDRC.rul` appears in the list by itself — nothing to add.
4. **Input**: library / cell / view of the layout (filled from the open window).
5. **Submit**. Errors open in the results window; click one to see it in the layout.

The message "Technology does not Contain Any GuiPreset Files" is harmless.

## 9. LVS (PVS)

1. Copy `my.rul` from the design folder into the run directory
   (e.g. `cp logic_designs/layout/and_gate/my.rul ~/524ec0014/FA/pvs_lvs/`).
   It contains:
   ```
   lvs_netlist yes -allow_inconsistent_model
   lvs_abort -ignore_check_device_for_property_rule yes
   ```
2. Layout window → **PVS → Run LVS**.
3. **Run Data**: Run Directory, e.g. `~/524ec0014/FA/pvs_lvs`.
4. **Rules**: same mapping file and technology as DRC; **Add…** `my.rul`
   (`pvlLVS.rul` appears by itself).
5. **Input**: layout = library / top cell / `layout`, schematic = same
   library / top cell / `schematic`; **Convert Pin to → Geometry + Text**.
6. **Submit**.

## 10. Useful terminal commands

| What | Command |
|---|---|
| find PVS deck files | `find /home/install/FOUNDRY/analog/45nm -name "pvtech.lib" -o -name "pvl*.rul"` |
| errors in a build log | `grep -n -i error build.log \| head -20` |
| last lines of a log | `tail -30 sim.log` |
| Virtuoso log file | `tail -40 ~/CDS.log` |
| license server reachable? | `ping -c 3 14.139.1.126` |
| tool versions | `virtuoso -W ; spectre -W` |

## 11. When something goes wrong

| Message | Meaning / fix |
|---|---|
| `Ambiguous output redirect` | still in csh → type `bash` |
| `syntax error near unexpected token '~'` | a SKILL command typed in the terminal → type it in the CIW |
| `LMF-02015 … Cannot connect to license server` | license server not reachable → check network, try later |
| `ocean: command not found` | normal here → use `virtuoso -nograph -replay file.ocn` |
| terminal run stops at a `>` prompt | type `exit()` |
| `cat: build_result.txt: No such file` | the script did not run → `tail -40 ~/CDS.log` |
| `ERROR in …` in a result file | send `build_result.txt` / `layout_result.txt` and the log |
| DRC / LVS errors | send the rule names / mismatch list and `layout_result.txt` |

Re-running any script is safe: it rebuilds only its own library.
