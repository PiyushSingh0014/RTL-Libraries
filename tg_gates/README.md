# Virtuoso script flow — gpdk045 (IIITDM lab, vlsi-5)

Reference for building transistor-level designs in Cadence Virtuoso by script.
Every new design follows the same pattern: one build file (`.il`), one
simulation file (`.ocn`), and this README updated with the new design.

---

## 1. How we work (rules for every new design)

- Deliverables for each design: `<design>_build.il`, `<design>_sim.ocn`,
  and this `README.md` (updated). Several designs at once → one zip, one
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

### 7.3 Gate set using transmission gates — `tg_gates.zip`

Every gate is a 2:1 mux made of two `tg` cells (select = b, or a for the
inverter), with `inv` cells only to make complements. One library per gate.

Zip layout (unzip inside `~/524ec0014/FA`):
```
tg_gates/
  README.md
  run_all.sh                                       build + simulate everything
  inv_gate/         inv_build.il   inv_sim.ocn     library INV_TG
  and_gate/         and_build.il   and_sim.ocn     library AND_TG
  or_gate/          or_build.il    or_sim.ocn      library OR_TG
  nand_gate/        nand_build.il  nand_sim.ocn    library NAND_TG
  nor_gate/         nor_build.il   nor_sim.ocn     library NOR_TG
  xor_gate/         xor_build.il   xor_sim.ocn     library XOR_TG
  xnor_gate/        xnor_build.il  xnor_sim.ocn    library XNOR_TG
  half_adder/       ha_build.il    ha_sim.ocn      library HA_TG    (7.4)
  full_adder/       fa_build.il    fa_sim.ocn      library FA_TG    (7.4)
  half_subtractor/  hs_build.il    hs_sim.ocn      library HS_TG    (7.4)
  full_subtractor/  fs_build.il    fs_sim.ocn      library FS_TG    (7.4)
```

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
unzip tg_gates.zip
bash tg_gates/run_all.sh                       # build + simulate everything
```
One gate only (example AND):
```
virtuoso -nograph -replay tg_gates/and_gate/and_build.il > build.log 2>&1
cat build_result.txt
virtuoso -nograph -replay tg_gates/and_gate/and_sim.ocn > sim.log 2>&1
```
Open views: `virtuoso &` → Tools → Library Manager → `AND_TG` (or any
`<GATE>_TG`) → `and_tg` / `inv` / `tg` / `and_tb` → double-click
`schematic` or `symbol`.
Waveforms: in the CIW `load("tg_gates/and_gate/and_sim.ocn")`
(same for the other gates).

Status: delivered, waiting for first run.

### 7.4 Adders and subtractors using transmission gates — in `tg_gates.zip`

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
virtuoso -nograph -replay tg_gates/full_adder/fa_build.il > build.log 2>&1
cat build_result.txt
virtuoso &
```
Views: Library Manager → `FA_TG` → `fa_tg` / `inv` / `tg` / `fa_tb`.
Waveforms: CIW `load("tg_gates/full_adder/fa_sim.ocn")`.

Status: delivered, waiting for first run.
