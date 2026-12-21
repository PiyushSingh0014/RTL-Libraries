# Virtuoso script flow — gpdk045 (IIITDM lab, vlsi-5)

Reference for building transistor-level designs in Cadence Virtuoso by script.
Every new design follows the same pattern: one build file (`.il`), one
simulation file (`.ocn`), and this README updated with the new design.

---

Step-by-step commands for every operation (build, open schematic /
symbol / testbench / layout, simulate, waveforms, DRC, LVS) are in
`COMMANDS.md` next to this file.

## 1. How we work (rules for every new design)

- Deliverables for each design: `<design>_build.il`, `<design>_sim.ocn`,
  this `README.md` (updated) and `COMMANDS.md` (updated with the new
  file names). Several designs at once → one zip, one
  folder per design, this README at the top of the zip. Plus the exact commands to build, open the
  schematic / symbol / testbench, simulate, and open the waveforms.
- Design at transistor level with gpdk045 `nmos1v` / `pmos1v`, hierarchical:
  small cells (inv, tg, ...) with their own schematic + symbol, then the top
  cell built from those symbols, then a testbench.
- Simulation is conventional: transient, `vpulse` inputs, `vdc` supply,
  load cap on outputs, plot inputs and outputs. **No delay / power
  measurements in the scripts** — the user measures those from the waveforms.
- Plots must look clean (sharp edges, no testbench-made glitches):
  - inputs change **one at a time** (Gray code: 00 → 01 → 11 → 10 for two
    inputs; for 3 inputs 000 → 001 → 011 → 010 → 110 → 111 → 101 → 100),
    so no hazard glitches from two inputs switching together
  - 5 ns per input state, `tr` = 20 ps, `CL` = 2 fF, two full cycles
  - real edges still have a small slope when zoomed in (that is the delay
    the user measures); at full scale they look vertical
- Plot legends use plain net names only (`a`, `b`, `y`, `vin`, `vout`), via
  `plot(... ?expr '("a" "b" "y"))`.
- Keep scripts and comments plain and short, like normal lab scripts.
- If something is needed from the user (a value, a choice, a log), ask.

## 2. Environment

| Item | Value |
|---|---|
| Machine / user | `vlsi-5`, `iiitdmkec-c2s` |
| Working folder | `~/524ec0014/FA` (has the `cds.lib` to run from) |
| Tool setup | `csh` then `source /home/install/cshrc`, then `bash` |
| Virtuoso | IC6.1.8-64b.500.29 |
| Spectre | 21.1.0.546.isr13 |
| License server | `5280@14.139.1.126` (LMF-02015 / FLEXnet -15 = server not reachable) |
| Internet | none on the lab machine; files are copied in by the user |

Shell notes:
- Default shell is csh: `2>/dev/null` gives "Ambiguous output redirect".
  Switch to `bash` first, or use `|&` in csh.
- SKILL commands (`ddGetLibList()` etc.) only work in the **CIW** or in a
  `.il` file run by Virtuoso, never typed in the terminal.
- The CIW input line takes one line at a time.
- `ocean` is **not on the PATH**. Run OCEAN files with
  `virtuoso -nograph -replay file.ocn` or `load("file.ocn")` in the CIW.
- `virtuoso -nograph -replay file.il > log 2>&1` runs a script with no
  window; the script must end with `exit()` (our scripts exit only when not
  in graphics mode, so the same file also works with `load()` in the CIW).

cds.lib chain: `~/524ec0014/FA/cds.lib` →
`SOFTINCLUDE /home/install/IC618/share/cdssetup/cds.lib` → `$FOUNDRY/cds.lib`.
Libraries seen: analogLib, basic, connectLib, gpdk045, gpdk090, gpdk180,
gpdk045_sc, gpdk45_iolib, cds_ff_mpt, Sky_water_130nm, full_adder, and the
script-made libraries (TG_auto, XOR_TG, ...). New libraries are added to
`~/524ec0014/FA/cds.lib` by the build script.

## 3. PDK facts (gpdk045 v3.5)

| Item | Value |
|---|---|
| Library | `gpdk045` → `/home/install/FOUNDRY/analog/45nm/gpdk045` |
| Std cells | `gpdk045_sc` → `/home/install/FOUNDRY/stdcell/gsclib045` |
| Devices | `nmos1v`, `pmos1v` (1 V core devices) |
| Terminals | `D G S B` (pmos symbol: S at top, D at bottom) |
| CDF params | `w` `l` `fw` `fingers` `m` (defaults w=fw=120n, l=45n, fingers=1) |
| Sizing rule | set `w` and `fw` to the same value, `fingers` = "1" |
| Model file | `/home/install/FOUNDRY/analog/45nm/models/spectre/gpdk045.scs` |
| Corners | sections `tt`, `ff`, (`ss`, `fs`, `sf`) — use `tt` by default |
| Supply | VDD = 1.0 V (1v devices) |

Default sizes: Wn = 120n, Wp = 240n, L = 45n.

analogLib (testbench parts), terminals `PLUS` / `MINUS`:
- `vdc`: `vdc`
- `vpulse`: `v1 v2 td tr tf pw per`
- `cap`: `c`
- ground: label the net `gnd!` (no gnd symbol needed)

## 4. Design conventions

- One library per design (e.g. `XOR_TG`), attached to gpdk045. Re-running a
  build script overwrites only that library's cells.
- Every cell has explicit `vdd` / `vss` pins (inputOutput). No global
  `vdd!`. pMOS bulk → `vdd`, nMOS bulk → `vss`. In testbenches the DUT `vss`
  goes to `gnd!`.
- Transmission gate pass terminals `vin` / `vout` are **inputOutput**
  (avoids "shorted output" warnings when two TG outputs share a net).
- Connections are made with short wire stubs + wire labels (same name =
  same net). Pins sit in a column on the left of each schematic.
- Symbols are boxes drawn with db functions (`genSymbol`), pins on chosen
  sides, pin names inside, cell name in the middle.

## 5. Script structure (`<design>_build.il`)

Header variables (read by the helpers): `GEN_LIB`, `GEN_PDK`, `GEN_WN`,
`GEN_WP`, `GEN_L`, and `genLog = outfile("build_result.txt")`.
(The XOR file used `XOR_*` names; from AND onward it is `GEN_*`.)
Cell procedures are named `cellInv`, `cellTg`, `cell<Top>`, `cellTb`.

General helpers (copy unchanged into every new build file):

| Helper | Use |
|---|---|
| `genMsg(fmt args...)` | print + write to `build_result.txt` |
| `genLib(lib tech)` | create library, register in cds.lib, attach tech |
| `genInst(cv lib cell name xy params)` | place symbol, set CDF params `list(list("w" "240n") ...)` |
| `genNmos / genPmos(cv name xy)` | nmos1v / pmos1v with default sizes |
| `genConn(cv inst term net)` | stub + label on one terminal |
| `genConnAll(cv inst '((term net) ...))` | several terminals |
| `genPin(cv name dir xy)` | schematic pin + labelled stub, dir = input / output / inputOutput |
| `genSave(cv what)` | schCheck, save, report (errors warnings) |
| `genSymbol(lib cell '((name dir side) ...))` | box symbol, side = left / right / top / bottom |

Cell procedures write the schematic with `dbOpenCellViewByType(lib cell
"schematic" "schematic" "w")`, then call `genSymbol`. Main block: `genLib`,
then each cell procedure inside `errset` so errors are reported by name.

Simulation file (`<design>_sim.ocn`): `simulator('spectre)`, `design(lib
tb "schematic")`, `resultsDir`, `modelFile` (path above, `"tt"`), `desVar`
(VDD, tr, CL), `analysis('tran ...)`, `run()`, `plot(... ?expr ...)` when in
graphics mode, otherwise `exit()`.

### Lessons learned (do not repeat)

- `schViewToView(... "schPinListToSymbol")` silently fails in `-nograph`
  → draw symbols with db functions (`genSymbol`).
- `printf("%s" symbol)` errors → use `%L` for symbols/lists.
- SKILL parsing: `f(a -b)` is read as `a - b`. Never write a unary minus
  on a variable inside an argument list; compute `m = 0 - x` first.
  Avoid an argument starting with `(` (can be read as a Lisp call).
- Symbol and schematic pins must match exactly (names and directions), or
  Check gives "Terminal ... not found / is (inputOutput) but is (output)".
- No sources inside cells. Supplies live only in the testbench.
- nMOS pass transistors only pass VDD − Vt (≈0.4–0.6 V at VDD 1.0 V with
  body effect). Without restoration, pass-transistor logic fails at 1.0 V
  (outputs stuck low in simulation). Fix used: low-Vt pass device
  (`nmos1v_lvt` when the PDK has it) + level-restoring buffer `rbuf` on
  every pass-transistor node (section 7.5).
- Layout scripts never hard-code PDK geometry they cannot see: they place
  the gpdk045 pcells, read terminal boxes from the placed instances, read
  min widths from the techfile (`techGetSpacingRule`), use techfile via
  definitions (`M1_PO`, `M1_PSUB`, `M1_NWELL`) and keep generous spacing.
  Everything found is logged to `layout_result.txt` for fixing.
- Layout style follows the lab manual (Entuple "Analog StepWise Manual",
  gpdk045 / PVS): transistor pcells with **integrated body ties**
  (Bodytie Type = Integrated, tap on the source side), an **N-well
  rectangle** around the pmos, gates joined with **poly**, inputs through
  **M1_PO** contacts next to the gate, **Metal1** routing, **VDD / VSS
  horizontal rails** at the top / bottom edge (HRail style, rails are the
  pins), a **PR boundary**, compact placement (neighbouring pcells 0.1 µm
  apart, drains / series nodes placed side by side).
- pcell parameters are set by their CDF name or by the prompt shown in
  the Edit Properties form ("Bodytie Type", "Left Tap", "Right Tap"),
  because only the prompts are known from the manual.
- Before delivery a layout is mirrored in Python (approximate pcell
  geometry) to check net connectivity and metal / poly spacing.
- Verification before delivery: every generated `.il` is parsed back into
  a SPICE netlist (leaf cells, top, testbench) and run in ngspice with
  generic level-1 models (Vt 0.45 V, body effect) — outputs checked
  against the truth table and for glitches.

## 6. Commands (same for every design)

Setup (every new terminal):
```
cd ~/524ec0014/FA
csh
source /home/install/cshrc
bash
```

Build, then check the summary:
```
virtuoso -nograph -replay <design>_build.il > build.log 2>&1
cat build_result.txt
```

Simulate from the terminal (no window):
```
virtuoso -nograph -replay <design>_sim.ocn > sim.log 2>&1
tail -5 sim.log
```

Open schematic / symbol / testbench:
```
virtuoso &
```
CIW → Tools → Library Manager → library → cell → double-click the view
(`schematic` or `symbol`). In a schematic, select an instance and press
**E** to descend into it, **Ctrl+E** to return.

Simulate and open the waveforms (graphics):
- CIW: `load("<design>_sim.ocn")` — runs the transient and opens the plot.
- Or conventional ADE L: open the testbench schematic → Launch → ADE L →
  Setup → Model Libraries (gpdk045.scs, section tt) → Variables → Copy From
  Cellview (set VDD, tr, CL) → Analyses → tran → Outputs → To Be Plotted →
  Select On Schematic → Simulation → Netlist and Run.

If something fails, send:
```
cat build_result.txt ; grep -n -i error build.log | head -20
tail -30 sim.log
```

---

## 7. Design log

### 7.1 TG_auto — transmission gate (done, verified)
- Files: `tg_build.il`, `tg_sim.ocn` (first version, helper names `TG...`).
- vout follows vin rail to rail when s = 1, holds on CL when s = 0.

### 7.2 First XOR_TG and AND_TG (superseded by 7.3)
- XOR built and simulated, function correct. Its testbench switched a and b
  together (01 → 10) → short dip on y (real hazard), and CL = 10 fF gave
  slow edges. That led to the clean-plot rules in section 1.
- Both are rebuilt by the gate set below (same library names, cells are
  overwritten).

### 7.3 Gate set using transmission gates — `logic_designs.zip` → `transmission_gate/`

Every gate is a 2:1 mux made of two `tg` cells (select = b, or a for the
inverter), with `inv` cells only to make complements. One library per gate.

Zip layout — `logic_designs.zip` (unzip inside `~/524ec0014/FA`):
```
logic_designs/
  README.md                          design rules, PDK facts, folders, design log
  COMMANDS.md                        every command, step by step
  transmission_gate/                 section 7.3, 7.4
    run_all.sh
    inv_gate/  and_gate/  or_gate/  nand_gate/  nor_gate/  xor_gate/  xnor_gate/
    half_adder/  full_adder/  half_subtractor/  full_subtractor/
        <x>_build.il  <x>_sim.ocn            libraries <X>_TG
  pass_transistor/                   section 7.5
    run_all.sh
    (same 11 folders)
        <x>_pt_build.il  <x>_pt_sim.ocn      libraries <X>_PT
  d_latch/                           section 7.8  (static CMOS D latch, with layout)
    run.sh  dlatch_build.il  dlatch_layout.il  dlatch_sim.ocn  my.rul
    dlatch_layout_plan.png           library DLATCH_CMOS
  layout/                            section 7.7  (static CMOS, with layout)
    run_all.sh
    not_gate/ nand_gate/ nor_gate/ and_gate/ or_gate/ xor_gate/ xnor_gate/
        <x>_build.il  <x>_layout.il  <x>_sim.ocn  my.rul  <top>_layout_plan.png
                                     libraries <X>_CMOS
```
<x> = inv and or nand nor xor xnor ha fa hs fs

Each library has `inv`, `tg`, the gate cell `<gate>_tg` (schematic +
symbol) and the testbench `<gate>_tb`.

| Gate | Cell | Inverters | T0 (vin, on when) | T1 (vin, on when) | Transistors |
|---|---|---|---|---|---|
| INV | `inv_tg` | a→ab | vdd, a = 0 | vss, a = 1 | 6 |
| AND | `and_tg` | b→bb | a, b = 1 | vss, b = 0 | 6 |
| OR | `or_tg` | b→bb | a, b = 0 | vdd, b = 1 | 6 |
| NAND | `nand_tg` | a→ab, b→bb | ab, b = 1 | vdd, b = 0 | 8 |
| NOR | `nor_tg` | a→ab, b→bb | ab, b = 0 | vss, b = 1 | 8 |
| XOR | `xor_tg` | a→ab, b→bb | a, b = 0 | ab, b = 1 | 8 |
| XNOR | `xnor_tg` | a→ab, b→bb | ab, b = 0 | a, b = 1 | 8 |

TG "on when b = 1" means s = b, sbar = bb; "on when b = 0" means s = bb,
sbar = b. Both TG outputs go to y.

Note on INV: a TG needs both a and a' on its gates, so the TG inverter uses
a CMOS `inv` to make the control complement and two TGs to drive y from
the rails. The plain 2-transistor CMOS inverter is the `inv` cell itself.

Testbench (all gates): VDD = 1.0 V, tr = 20 ps, CL = 2 fF, 40 ns run.
- 2-input gates, Gray code, 5 ns per state, 20 ns period:
  ab = 00 (0–5 ns), 01 (5–10), 11 (10–15), 10 (15–20), repeat.
  VB: td 5n pw 10n per 20n, VA: td 10n pw 10n per 20n.
- INV: a 5 ns low / 5 ns high (VA td 5n pw 5n per 10n).

Expected y over one period (ab = 00, 01, 11, 10):

| Gate | y |
|---|---|
| AND | 0 0 1 0 |
| OR | 0 1 1 1 |
| NAND | 1 1 0 1 |
| NOR | 1 0 0 0 |
| XOR | 0 1 0 1 |
| XNOR | 1 0 1 0 |
| INV | inverse of a |

All truth tables were checked with a switch-level model of the generated
connections (exactly one TG on for every input).

Commands (from `~/524ec0014/FA`, after the setup in section 6):
```
unzip logic_designs.zip
bash logic_designs/transmission_gate/run_all.sh                       # build + simulate everything
```
One gate only (example AND):
```
virtuoso -nograph -replay logic_designs/transmission_gate/and_gate/and_build.il > build.log 2>&1
cat build_result.txt
virtuoso -nograph -replay logic_designs/transmission_gate/and_gate/and_sim.ocn > sim.log 2>&1
```
Open views: `virtuoso &` → Tools → Library Manager → `AND_TG` (or any
`<GATE>_TG`) → `and_tg` / `inv` / `tg` / `and_tb` → double-click
`schematic` or `symbol`.
Waveforms: in the CIW `load("logic_designs/transmission_gate/and_gate/and_sim.ocn")`
(same for the other gates).

Status: delivered, waiting for first run in Virtuoso.

### 7.4 Adders and subtractors using transmission gates — `transmission_gate/`

Same method: each output is a TG 2:1 mux; inverters make the complements
and are shared between outputs. One library per design, cells `inv`, `tg`,
the top cell and the testbench.

**Half adder** — `half_adder/`, library `HA_TG`, cell `ha_tg`, 12 T
(2 inv + 4 tg). Pins a, b → sum, carry.

| Inst | Connections |
|---|---|
| I0 / I1 inv | a → ab, b → bb |
| T0 / T1 | sum: a when b = 0, ab when b = 1 |
| T2 / T3 | carry: a when b = 1, vss when b = 0 |

**Half subtractor** — `half_subtractor/`, library `HS_TG`, cell `hs_tg`,
12 T. Pins a, b → diff, borrow (a − b).

| Inst | Connections |
|---|---|
| I0 / I1 inv | a → ab, b → bb |
| T0 / T1 | diff: a when b = 0, ab when b = 1 |
| T2 / T3 | borrow = a'·b: ab when b = 1, vss when b = 0 |

**Full adder** — `full_adder/`, library `FA_TG`, cell `fa_tg`, 20 T
(4 inv + 6 tg). Pins a, b, cin → sum, cout.
p = a⊕b, sum = p⊕cin, cout = p ? cin : a.

| Inst | Connections |
|---|---|
| I0..I3 inv | a → ab, b → bb, cin → cinb, p → pb |
| T0 / T1 | p: a when b = 0, ab when b = 1 |
| T2 / T3 | sum: p when cin = 0, pb when cin = 1 |
| T4 / T5 | cout: a when p = 0, cin when p = 1 |

**Full subtractor** — `full_subtractor/`, library `FS_TG`, cell `fs_tg`,
20 T. Pins a, b, bin → diff, bout (a − b − bin).
p = a⊕b, diff = p⊕bin, bout = p ? a' : bin
(a = b → borrow passes through; a ≠ b → borrow = a').

| Inst | Connections |
|---|---|
| I0..I3 inv | a → ab, b → bb, bin → binb, p → pb |
| T0 / T1 | p: a when b = 0, ab when b = 1 |
| T2 / T3 | diff: p when bin = 0, pb when bin = 1 |
| T4 / T5 | bout: bin when p = 0, ab when p = 1 |

Note: library `FA_TG` is separate from the hand-drawn `full_adder` library.

Testbenches: VDD 1.0 V, tr 20 ps, CL 2 fF on every output, Gray code,
5 ns per state.
- 2 inputs (HA, HS): as the gates, 40 ns run.
- 3 inputs (FA, FS): order a b c(in) = 000 001 011 010 110 111 101 100,
  40 ns period, 80 ns run. Sources: a td 20n pw 20n per 40n;
  b td 10n pw 20n per 40n; cin/bin td 5n pw 10n per 20n.

Expected outputs per state:

| Design | Inputs order | Output values |
|---|---|---|
| HA | ab 00 01 11 10 | sum 0 1 0 1, carry 0 0 1 0 |
| HS | ab 00 01 11 10 | diff 0 1 0 1, borrow 0 1 0 0 |
| FA | abc 000 001 011 010 110 111 101 100 | sum 0 1 0 1 0 1 0 1, cout 0 0 1 0 1 1 1 0 |
| FS | ab·bin 000 001 011 010 110 111 101 100 | diff 0 1 0 1 0 1 0 1, bout 0 1 1 1 0 1 0 0 |

All four checked with a switch-level model of the generated connections
and against the arithmetic definitions.

Commands (example full adder; same pattern for ha, hs, fs):
```
virtuoso -nograph -replay logic_designs/transmission_gate/full_adder/fa_build.il > build.log 2>&1
cat build_result.txt
virtuoso &
```
Views: Library Manager → `FA_TG` → `fa_tg` / `inv` / `tg` / `fa_tb`.
Waveforms: CIW `load("logic_designs/transmission_gate/full_adder/fa_sim.ocn")`.

Status: delivered, waiting for first run in Virtuoso.

### 7.5 Pass-transistor versions of all 11 designs — `pass_transistor/`

Same functions, same mux structure, same testbenches and expected outputs
as 7.3 / 7.4. Each transmission gate is replaced by one nMOS pass
transistor (gate = the TG's `s` signal), and every pass-transistor node
goes through a level-restoring buffer.

Library per design: `INV_PT AND_PT OR_PT NAND_PT NOR_PT XOR_PT XNOR_PT
HA_PT FA_PT HS_PT FS_PT`. Cells in each:

| Cell | Contents | Pins |
|---|---|---|
| `inv` | CMOS inverter (240n / 120n) | a (in), y (out), vdd, vss |
| `pt` | one nMOS pass transistor, W 120n L 45n | vin, vout (inout), g (in), vss |
| `rbuf` | M1/M2 inverter x → xb (Wn 240n, Wp 120n, low switching point); M3 weak pMOS restorer (W 120n, L 180n, gate xb, pulls x to vdd); M4/M5 inverter xb → y | x (inout), y (out), vdd, vss |
| `<x>_pt` | top cell | same pins as the TG version |
| `<x>_tb` | testbench | — |

Pass device: the build script lists the PDK's nMOS cells in
`build_result.txt` and uses `nmos1v_lvt` if present, else `nmos1v`
(line "pass transistor device: ..."). The `tt` model section already
includes the lvt models. If it falls back to `nmos1v` and outputs stay
low, tell Claude the nMOS cell list from `build_result.txt`.

Top cell structure: every TG `(vin, vout, s, sbar)` of the TG version →
`pt` with vin, vout = `<vout>x`, g = s. Each node `<out>x` → `rbuf` →
`<out>`. Internal nodes (p in FA / FS) are restored too, so p and pb are
full swing before they drive the next stage.

| Design | inv | pt | rbuf | Transistors |
|---|---|---|---|---|
| INV | 1 | 2 | 1 | 9 |
| AND, OR | 1 | 2 | 1 | 9 |
| NAND, NOR, XOR, XNOR | 2 | 2 | 1 | 11 |
| HA, HS | 2 | 4 | 2 | 18 |
| FA, FS | 4 | 6 | 3 | 29 |

Commands (example AND; same for every design, add `_pt`):
```
virtuoso -nograph -replay logic_designs/pass_transistor/and_gate/and_pt_build.il > build.log 2>&1
cat build_result.txt
virtuoso &
```
Views: Library Manager → `AND_PT` → `and_pt` / `inv` / `pt` / `rbuf` /
`and_tb`. Waveforms: CIW
`load("logic_designs/pass_transistor/and_gate/and_pt_sim.ocn")`.
All at once: `bash logic_designs/pass_transistor/run_all.sh`.

Pre-delivery check (ngspice, level-1, VDD 1.0 V): all 22 files (TG + PT)
give correct, full-swing outputs; no glitches (largest dip 88 mV on bout
of the TG full subtractor, all others < 15 mV). PT designs failed with a
0.45 V pass threshold and passed with ≤ 0.35 V — hence the lvt choice.

Status: delivered, waiting for first run in Virtuoso.

### 7.6 NAND_CMOS — 2-input CMOS NAND, schematic to layout (separate, not in the zip)

Folder `nand_cmos/`: `nand_build.il` (schematic, symbol, testbench),
`nand_sim.ocn`, `nand_layout.il` (layout, manual style), `my.rul` (for
PVS LVS), `nand2_layout_plan.png` (picture of the intended layout).

Library `NAND_CMOS`:

| Cell / view | Contents |
|---|---|
| `nand2` schematic | MPA, MPB pmos1v parallel vdd → y (gates a, b); MNA (gate a) y → n1, MNB (gate b) n1 → vss; all W 240n L 45n; bulks to vdd / vss |
| `nand2` symbol | a, b left; y right; vdd top; vss bottom |
| `nand2` layout | made by `nand_layout.il` |
| `nand2_tb` schematic | Gray-code a/b, CY = CL on y, VDD 1.0 V, 40 ns |

Sizing: series nMOS 240n (2 × 120n) so the pull-down matches one 120n
nMOS; parallel pMOS 240n each. Expected y (ab = 00, 01, 11, 10): 1 1 0 1
(schematic checked in ngspice).

Layout (second version, redone from the lab manual; first version was
spread out with separate tap vias — replaced):

```
  ================ vdd rail (pin) ================  PR boundary top
  [tap|S  MPB  D]-y-[D  MPA  S|tap]     pmos row, inside N-well
         |  b             a  |
       [B]|           [A]|  y            M1_PO contacts left of the gates
  [tap|S  MNB  D]-n1-[S  MNA  D]        nmos row
  ================ vss rail (pin) ================  PR boundary bottom
```
- Layout instance names = schematic names (MPA, MPB, MNA, MNB).
- MNB, MPB, MPA: integrated body tie on the source side (S/B = vss or
  vdd). MNA has no tie (its source is n1); its body is the common
  substrate tied by MNB.
- Each transistor is mirrored if needed so that: MNB source left, MNA
  source left (n1 link is between them), MPB source left, MPA source
  right (the two y drains face each other).
- pMOS gates are placed exactly above the nMOS gates; one straight poly
  line per input (b on the left, a on the right).
- y: MPB drain — MPA drain (short bar), then down beside gate a, across
  under it, down to MNA drain.
- Rows 0.9 µm apart; A / B contacts 0.3 µm above the nmos row; y bar
  0.3 µm below the pmos row.
- Rails 0.12 µm high across the full PR width; rails are the vdd / vss
  pins. a, b pins on the contact pads, y pin on the y bar (Metal1 pin +
  label).
- About 2.1 × 2.4 µm.
- Python mirror: every net one piece; min metal1 gap between nets
  0.145 µm; min poly gap 0.32 µm; no routing poly over active.
- `layout_result.txt` lists each pcell parameter that was set (with the
  real CDF names), orientation, terminal boxes and rules read.

Commands (copy `nand_cmos/` into `~/524ec0014/FA`):
```
virtuoso -nograph -replay nand_cmos/nand_build.il > build.log 2>&1
cat build_result.txt
virtuoso -nograph -replay nand_cmos/nand_layout.il > layout.log 2>&1
cat layout_result.txt
virtuoso &
```
- Schematic / symbol / testbench: Library Manager → `NAND_CMOS` →
  `nand2` / `nand2_tb` → `schematic` or `symbol`.
- Waveforms: CIW `load("nand_cmos/nand_sim.ocn")`.

Opening the layout (as in the manual):
- Library Manager → `NAND_CMOS` → `nand2` → double-click `layout`, or
  open the `nand2` schematic and use Launch → Layout XL → "Open existing"
  (the layout is matched to the schematic by instance names).
- **Shift+F** shows all levels (terminals and layers inside the pcells),
  **Ctrl+F** top level only, **F** fit.
- **K** ruler, **Shift+K** clear rulers, **Q** properties of the selected
  object (e.g. a transistor: Bodytie Type, Left / Right Tap).

DRC with PVS (manual Figures 92–96):
- Layout window → PVS → Run DRC.
- Run Data: choose a run directory (e.g. `~/524ec0014/FA/pvs_drc`).
- Rules: Technology Mapping File =
  `/home/install/FOUNDRY/analog/45nm/pvtech.lib` → Reload, Technology =
  `gpdk045_pvs`; `/home/install/FOUNDRY/analog/45nm/pvs/pvlDRC.rul`
  then appears in the Rules list by itself (confirmed on this machine,
  PVS 22.20). Nothing to add. Input: NAND_CMOS / nand2 / layout → Submit.

LVS with PVS (manual Figures 97–102):
- Copy `my.rul` into the run directory (or `~/524ec0014/FA`). Contents:
  `lvs_netlist yes -allow_inconsistent_model` and
  `lvs_abort -ignore_check_device_for_property_rule yes`.
- Layout window → PVS → Run LVS. Run Data: run directory. Rules: same
  Technology Mapping File, Technology `gpdk045_pvs`, add `my.rul`
  (`pvlLVS.rul` appears).
- Input tab: Convert Pin to → **Geometry + Text**. Submit.
- Find the deck files if needed:
  `find /home/install/FOUNDRY/analog/45nm -name "pvtech.lib" -o -name "pvl*.rul"`

If DRC/LVS report errors, send the rule names / mismatch list and
`layout_result.txt`; the layout script is then adjusted.

Status: superseded by `logic_designs/layout/nand_gate/` (section 7.7):
same layout style, but pMOS now 480n so every layout cell has the same
height. Library `NAND_CMOS` is overwritten by the newer files.

### 7.7 Layout set — static CMOS gates with layout — `logic_designs/layout/`

Gates: NOT, NAND, NOR, AND, OR, XOR, XNOR. One folder and one library each:

| Gate | Folder | Library | Top cell | Built from | Transistors |
|---|---|---|---|---|---|
| NOT | `not_gate` | `NOT_CMOS` | `inv` | transistors | 2 |
| NAND | `nand_gate` | `NAND_CMOS` | `nand2` | transistors | 4 |
| NOR | `nor_gate` | `NOR_CMOS` | `nor2` | transistors | 4 |
| AND | `and_gate` | `AND_CMOS` | `and2` | `nand2` + `inv` | 6 |
| OR | `or_gate` | `OR_CMOS` | `or2` | `nor2` + `inv` | 6 |
| XOR | `xor_gate` | `XOR_CMOS` | `xor2` | 4 × `nand2` | 16 |
| XNOR | `xnor_gate` | `XNOR_CMOS` | `xnor2` | 4 × `nor2` | 16 |

XOR: n1 = NAND(a,b), n2 = NAND(a,n1), n3 = NAND(n1,b), y = NAND(n2,n3).
XNOR: same with NOR2. Testbench `<top>_tb` in every library (Gray-code
inputs, CL 2 fF on y, VDD 1.0 V, 40 ns). Expected y for ab = 00 01 11 10:
AND 0010, OR 0111, NAND 1101, NOR 1000, XOR 0101, XNOR 1010; NOT = a'.
All seven schematics checked in ngspice.

Files per folder: `<x>_build.il` (schematics, symbols, testbench),
`<x>_layout.il` (layouts), `<x>_sim.ocn`, `my.rul`,
`<top>_layout_plan.png` (picture from the Python mirror).

Sizes (schematic = layout, needed for LVS): every nMOS W 240n, every
pMOS W 480n, L 45n. Same widths everywhere → every leaf cell has the same
height and rail positions, so cells sit side by side like standard cells.

Leaf layouts (manual style, `lyInv`, `lyNand`, `lyNor`):
- nmos row with bBox bottom at y = 0, pmos row 0.9 µm above, gates of
  pmos placed exactly above the nmos gates, one straight poly per input.
- integrated body ties on the source side of every vdd / vss transistor.
- inv: y = MP drain straight down to MN drain; A contact left of the gate.
- nand2: as 7.6 (MPB/MPA drains face each other, n1 link between MNB and
  MNA, contacts 0.3 µm above the nmos row, y bar 0.3 µm below the pmos).
- nor2: mirror image of nand2 in function: MPA–p1–MPB series link in the
  pmos row, MNA/MNB drains face each other (y), contacts 0.3 µm below the
  pmos row, y bar 0.3 µm above the nmos row.
- N-well, PR boundary, rails as in 7.6. Leaf pins (a, b, y, vdd, vss) are
  drawn only when the leaf is the top cell (`LY_LEAFPINS = t`); inside
  composites the leaves have no pins/labels, so no lower-level text can
  clash during LVS.

Composite layouts (`lyComposite`):
- leaf layouts placed left to right, PR boundaries abutting; rails and
  N-well join into continuous strips.
- each net: `M2_M1` via on the leaf pin → vertical Metal2 → `M3_M2` via →
  one horizontal Metal3 track per net. Tracks 1–4 over the pmos row
  (0.2 µm pitch), tracks 5–6 over the nmos row.
- top pins: a, b, y on Metal3 (inputs at the left end of their track,
  output at the right end); vdd / vss on the full-width Metal1 rails.

Sizes from the mirror: NOT 1.2 × 2.6, NAND 2.1 × 2.6, NOR 2.2 × 2.6,
AND 3.3 × 2.6, OR 3.4 × 2.6, XOR 8.4 × 2.6, XNOR 8.8 × 2.6 µm.
Mirror check (approximate pcells): every net one piece; min gap between
different nets Metal1 0.145, Metal2 0.139, Metal3 0.100, Poly 0.32 µm.

Commands (from `~/524ec0014/FA`):
```
bash logic_designs/layout/run_all.sh          # all seven: build, layout, sim
```
One gate (example AND):
```
virtuoso -nograph -replay logic_designs/layout/and_gate/and_build.il > build.log 2>&1
cat build_result.txt
virtuoso -nograph -replay logic_designs/layout/and_gate/and_layout.il > layout.log 2>&1
cat layout_result.txt
virtuoso &
```
- Views: Library Manager → `AND_CMOS` → `and2` → `schematic` / `symbol`
  / `layout`; leaf cells `nand2`, `inv`; testbench `and2_tb`.
- Waveforms: CIW `load("logic_designs/layout/and_gate/and_sim.ocn")`.
- In the layout: Shift+F all levels, Ctrl+F top only, F fit; to look
  inside a leaf instance: select it, right-click → Descend Read (return
  with Ctrl+B / Edit → Hierarchy → Return).
- DRC / LVS: PVS as in 7.6 (`pvtech.lib`, `gpdk045_pvs`, `pvlDRC.rul`;
  LVS adds `my.rul` from the gate folder and Convert Pin to Geometry +
  Text). Paths on this machine:
  `/home/install/FOUNDRY/analog/45nm/pvtech.lib`,
  `/home/install/FOUNDRY/analog/45nm/pvs/pvlDRC.rul` (confirmed in the
  PVS form), LVS deck `pvlLVS.rul` in the same `pvs/` folder.

Status: delivered, waiting for first run in Virtuoso.

### 7.8 DLATCH_CMOS — D latch, static CMOS, schematic to layout — `logic_designs/d_latch/`

Gated D latch from four NAND2 (16 transistors, no transmission gates, no
pass transistors, no inverter needed):

| Inst | Function | Pins |
|---|---|---|
| I0 nand2 | n1 = nand(d, clk) | a = d, b = clk, y = n1 |
| I1 nand2 | n2 = nand(n1, clk) | a = n1, b = clk, y = n2 |
| I2 nand2 | q = nand(n1, qb) | a = n1, b = qb, y = q |
| I3 nand2 | qb = nand(n2, q) | a = n2, b = q, y = qb |

clk = 1: n1 = d', n2 = d → q follows d (transparent).
clk = 0: n1 = n2 = 1 → I2 / I3 cross-coupled pair holds q.

Library `DLATCH_CMOS`: `nand2` (schematic, symbol, layout — same leaf as
section 7.7), `dlatch` (schematic, symbol, layout; pins d, clk in; q, qb
out; vdd, vss), `dlatch_tb`. Sizes nMOS 240n, pMOS 480n, L 45n.

Testbench `dlatch_tb`: clk vpulse td 5n pw 5n per 10n (high 5–10, 15–20,
25–30, 35–40 ns); d vpulse td 3.5n pw 4n per 8n (edges at 3.5, 7.5,
11.5 … ns, never on a clk edge); CL 2 fF on q and qb; VDD 1.0 V; 40 ns.
Plot: clk, d, q, qb. Before the first clk high (0–5 ns) q is not yet
defined (latch state at power-up) — this is normal.

ngspice check (generic models): q follows d while clk is high (6, 8, 16,
19.8, 26, 28, 36, 39.8 ns), holds while clk is low (12–14 → 0, 22–24 → 1,
32–34 → 1) although d changes; qb = q' at full swing.

Layout: composite of four nand2 side by side (`lyComposite`), 6 Metal3
tracks (d, clk, n1, n2 over the pmos row; q, qb over the nmos row), top
pins d, clk, q, qb on Metal3, vdd / vss rails. About 8.4 × 2.6 µm.
Mirror check: every net one piece; min gaps M1 0.145, M2 0.139,
M3 0.100, Poly 0.32 µm.

Commands (from `~/524ec0014/FA`):
```
bash logic_designs/d_latch/run.sh            # build + layout + simulate
virtuoso &
```
- Views: Library Manager → `DLATCH_CMOS` → `dlatch` → `schematic` /
  `symbol` / `layout`; testbench `dlatch_tb`; leaf `nand2`.
- Waveforms: CIW `load("logic_designs/d_latch/dlatch_sim.ocn")`.
- DRC / LVS: PVS as in 7.6 / 7.7 (`my.rul` is in the folder).

Status: delivered, waiting for first run in Virtuoso.
