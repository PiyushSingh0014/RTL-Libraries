# RTL-Libraries — scripted transistor-level cell library (gpdk045)

A small library of digital cells for **Cadence Virtuoso** on the **gpdk045
(45 nm)** PDK, written entirely as scripts. Every cell is generated, not
drawn: one SKILL file builds its schematics, symbols and testbench, one
OCEAN file simulates it, and (for the static CMOS family) one SKILL file
draws a DRC/LVS-ready layout.

Because everything is a script, a whole design comes up from an empty
Virtuoso work folder with one command:

```bash
bash RTL-Libraries/rtl.sh run cmos/dlatch     # D latch: schematic, symbol, layout, simulation
bash RTL-Libraries/rtl.sh run tgate           # all 11 transmission-gate cells
bash RTL-Libraries/rtl.sh run all             # the whole library, 30 cells
```

## What is in it

30 cells in three logic families, 349 transistors in total.

| Family | Folder | Style | Cells | Layout |
|---|---|---|---|---|
| Static CMOS | `cells/cmos/` | complementary pull-up / pull-down, standard-cell height | inv, nand2, nor2, and2, or2, xor2, xnor2, dlatch | yes, with LVS rules |
| Transmission gate | `cells/tgate/` | every output is a 2:1 mux of two TGs | inv, and2, or2, nand2, nor2, xor2, xnor2, half/full adder, half/full subtractor | schematic level |
| Pass-transistor logic | `cells/ptl/` | nMOS pass devices + level-restoring buffer | same 11 as tgate | schematic level |

Full list (`bash rtl.sh list` prints the same from `cells.tsv`):

| Cell | Function | cmos | tgate | ptl |
|---|---|---:|---:|---:|
| `inv` | y = a' | 2 T | 6 T | 9 T |
| `nand2` | y = (ab)' | 4 T | 8 T | 11 T |
| `nor2` | y = (a+b)' | 4 T | 8 T | 11 T |
| `and2` | y = ab | 6 T | 6 T | 9 T |
| `or2` | y = a+b | 6 T | 6 T | 9 T |
| `xor2` | y = a⊕b | 16 T | 8 T | 11 T |
| `xnor2` | y = (a⊕b)' | 16 T | 8 T | 11 T |
| `half_adder` | sum, carry | — | 12 T | 18 T |
| `full_adder` | sum, cout | — | 20 T | 29 T |
| `half_subtractor` | diff, borrow | — | 12 T | 18 T |
| `full_subtractor` | diff, bout | — | 20 T | 29 T |
| `dlatch` | gated D latch, q / qb | 16 T | — | — |

The same function in three families makes it easy to compare transistor
count, delay and power for one gate across logic styles.

## How a design is built from blocks

Every cell is hierarchical. Small leaf cells get their own schematic and
symbol, the top cell is wired from those symbols, and a testbench drives
the top cell:

```
 leaf cells             top cell                     testbench
 ─────────────          ─────────────────────        ──────────────────────────
 cmos   inv, nand2, nor2 ─► and2 = nand2 + inv         <top>_tb: vdc VDD = 1.0 V,
                          xor2 = 4 × nand2              vpulse inputs in Gray code,
                          dlatch = 4 × nand2            CL = 2 fF on every output,
 tgate  inv, tg       ─► full_adder = 4 inv + 6 tg      spectre transient, tt corner
 ptl    inv, pt, rbuf ─► full_adder = 4 inv + 6 pt + 3 rbuf
```

The CMOS leaf layouts all have the same height (2.6 µm) and the same rail
positions, like standard cells. A composite layout places its leaves side
by side with abutting PR boundaries, so the VDD / VSS rails and the N-well
join into continuous strips, then routes each net on its own Metal3 track.
`xor2`, `xnor2` and `dlatch` are built this way from four leaves.

`rtl.sh` runs the steps in order for any set of cells:

```
 rtl.sh run <target>
   │
   ├─ build   virtuoso -nograph -replay <cell>_build.il    → library <CELL>_<FAMILY>: schematics, symbols, testbench
   ├─ layout  virtuoso -nograph -replay <cell>_layout.il   → layout view (cmos only)
   └─ sim     virtuoso -nograph -replay <cell>_sim.ocn     → spectre transient, waveforms in <LIB>_sim/
```

Each step is checked (`build done`, `layout done`, `simulation done`, no
`ERROR`, schematic check `(0 0)`), and its log and result file are kept in
`runs/<family>_<cell>/`. Re-running is safe: a script only rewrites its
own library.

## Quick start (lab machine)

```bash
cd ~/524ec0014/FA                 # Virtuoso work folder (has cds.lib)
csh
source /home/install/cshrc        # load the Cadence tools
bash
git clone https://github.com/PiyushSingh0014/RTL-Libraries.git

bash RTL-Libraries/rtl.sh list                 # what is in the library
bash RTL-Libraries/rtl.sh run cmos/xor2        # build + layout + simulate one cell
bash RTL-Libraries/rtl.sh info cmos/xor2       # files, library, how to open it
virtuoso &                                     # then Library Manager → XOR_CMOS → xor2
```

Waveforms in the GUI: in the CIW, `load("RTL-Libraries/cells/cmos/xor2/xor2_sim.ocn")`.

### `rtl.sh` reference

| Command | Does |
|---|---|
| `list [family]` | table of cells: target, library, top cell, layout, transistors |
| `info <target>` | pins, files, library / top / testbench names, CIW command |
| `build <target>` | schematics, symbols, testbench |
| `layout <target>` | layout (cmos cells; others are skipped) |
| `sim <target>` | transient simulation |
| `run <target>` | build → layout → sim, stops a cell at its first failure |
| `check` | every file listed in `cells.tsv` exists |

Targets: `all`, a family (`cmos`, `tgate`, `ptl`), one cell (`cmos/xor2`),
or a bare cell name (`full_adder` runs both the tgate and ptl versions).
Several targets can be given at once. Options: `-w <folder>` work folder
(default: current folder), `-n` dry run (print the commands only),
`VIRTUOSO=<path>` to use another virtuoso binary. The exit code is non-zero
if any cell fails.

## Library layout

```
RTL-Libraries/
├── README.md                 this file
├── rtl.sh                    one-command build / layout / simulate tool
├── cells.tsv                 manifest: library, top cell, testbench, pins, transistors
├── docs/
│   ├── VIRTUOSO_GUIDE.md     every command step by step: GUI, waveforms, DRC, LVS, errors
│   └── DESIGN_NOTES.md       design rules, PDK facts, script helpers, design log per cell
└── cells/
    ├── cmos/<cell>/          <cell>_build.il  <cell>_layout.il  <cell>_sim.ocn  lvs.rul  <cell>_layout.png
    ├── tgate/<cell>/         <cell>_build.il  <cell>_sim.ocn
    └── ptl/<cell>/           <cell>_build.il  <cell>_sim.ocn
```

Naming: folder = cell name; files are `<cell>_build.il`, `<cell>_layout.il`,
`<cell>_sim.ocn`; Virtuoso library = `<CELL>_<CMOS|TG|PT>` (for example
`XOR_CMOS`, `FA_TG`, `FA_PT`; the CMOS inverter library is `NOT_CMOS`);
testbench cell = `<top>_tb`.

## Design rules (short)

- gpdk045 `nmos1v` / `pmos1v`, L = 45 nm, VDD = 1.0 V, `tt` corner.
- CMOS: every nMOS W = 240 nm, every pMOS W = 480 nm (same in schematic and
  layout, so LVS matches and all leaf cells have one height).
- TG / PTL: Wn = 120 nm, Wp = 240 nm. PTL uses `nmos1v_lvt` as the pass
  device when the PDK has it, and a level-restoring buffer (`rbuf`) on
  every pass node, because an nMOS alone only passes VDD − Vt at 1.0 V.
- Every cell has explicit `vdd` / `vss` pins; sources live only in the
  testbench.
- Testbench inputs change one at a time (Gray code), 5 ns per state,
  tr = 20 ps, CL = 2 fF, two full cycles (40 ns; 80 ns for 3-input cells).
  Delay and power are measured from the waveforms, not in the scripts.
- Layouts follow the lab manual style: pcells with integrated body ties,
  N-well around the pMOS row, poly gates, M1_PO input contacts, Metal1 in
  the leaf, Metal2/Metal3 between leaves, VDD / VSS rails as pins.

Full rules, PDK facts, the SKILL helper set (`genLib`, `genInst`, `genSymbol`, …),
expected truth tables and lessons learned are in `docs/DESIGN_NOTES.md`.

## Verification

Before delivery every generated netlist was parsed back and simulated in
ngspice with generic level-1 models: outputs match the truth tables with
full swing and no testbench glitches, and every CMOS layout was mirrored in
Python to check net connectivity and metal / poly spacing. DRC and LVS run
in PVS (`docs/VIRTUOSO_GUIDE.md`, sections 8 and 9).

## Adding a cell

1. Make `cells/<family>/<cell>/` and copy the nearest cell's files, renamed
   to `<cell>_build.il` / `<cell>_sim.ocn` (and `<cell>_layout.il`, `lvs.rul`
   for cmos). Keep the helper block unchanged; set `GEN_LIB` and write the
   cell procedures.
2. Add one line for it to `cells.tsv`.
3. `bash rtl.sh check`, then `bash rtl.sh run <family>/<cell>`.

## Environment

Written for the IIITDM Kurnool VLSI lab: Virtuoso IC6.1.8, Spectre 21.1,
PVS 22.20, gpdk045 v3.5 under `/home/install/FOUNDRY/analog/45nm`. The model
file path is set in each `<cell>_sim.ocn`; change it there for another
installation.
