;; full_subtractor_build.il
;; Full subtractor using pass transistors, gpdk045
;;
;; Library FS_PT
;;   inv     schematic + symbol   pins a(in) y(out) vdd vss
;;   pt      schematic + symbol   nmos pass transistor, pins vin vout(inout) g(in) vss
;;   rbuf    schematic + symbol   level restoring buffer, pins x(inout) y(out) vdd vss
;;   fs_pt   schematic + symbol   pins a b bin(in) diff bout(out) vdd vss
;;           each output: two pass transistors into node <out>x, then rbuf -> <out>
;;           4 inv + 6 pt + 3 rbuf = 29 transistors
;;   fs_tb   testbench schematic
;;
;; Run from the Virtuoso work folder (the one with cds.lib), or use rtl.sh
;;   terminal : virtuoso -nograph -replay full_subtractor_build.il > build.log 2>&1
;;   CIW      : load("full_subtractor_build.il")
;; Summary is written to build_result.txt

GEN_LIB = "FS_PT"
GEN_PDK = "gpdk045"
GEN_WN  = "120n"
GEN_WP  = "240n"
GEN_L   = "45n"
genLog  = outfile("build_result.txt")

;; ------------------------------------------------------------------
;; general helpers (same set is used for every design)
;; ------------------------------------------------------------------
procedure(genMsg(fmt @rest args)
  apply('printf cons(fmt args))
  when(genLog
    apply('fprintf cons(genLog cons(fmt args)))
    drain(genLog)))

procedure(genLib(libName techLib)
  let((lib path p)
    lib = ddGetObj(libName)
    unless(lib
      path = strcat(getWorkingDir() "/" libName)
      ddCreateLib(libName path)
      unless(ddGetObj(libName)
        p = outfile("cds.lib" "a")
        fprintf(p "DEFINE %s %s\n" libName path)
        close(p)
        ddUpdateLibList())
      lib = ddGetObj(libName))
    when(lib errset(techSetTechLibName(lib techLib)))
    genMsg("library %s: %s\n" libName if(lib "ok" "FAILED"))
    lib))

;; connection point of a terminal (nil = first terminal / origin)
procedure(genTermPt(inst termName)
  let((term fig)
    term = if(termName
              car(setof(x inst~>master~>terminals x~>name == termName))
              car(inst~>master~>terminals))
    cond(
      (term
        fig = car(car(term~>pins)~>figs)
        centerBox(dbTransformBBox(fig~>bBox inst~>transform)))
      (termName
        error("terminal %s not found on %s" termName inst~>name))
      (t inst~>xy))))

;; direction pointing away from the instance centre
procedure(genDir(inst pt)
  let((c dx dy)
    c  = centerBox(inst~>bBox)
    dx = xCoord(pt) - xCoord(c)
    dy = yCoord(pt) - yCoord(c)
    if(abs(dx) >= abs(dy)
      then if(dx >= 0 "right" "left")
      else if(dy >= 0 "up" "down"))))

;; short wire with a net label at its end
procedure(genStub(cv pt dir net)
  let((x y q w)
    x = xCoord(pt)
    y = yCoord(pt)
    q = cond((dir == "up"   list(x y+0.25))
             (dir == "down" list(x y-0.25))
             (dir == "left" list(x-0.25 y))
             (t             list(x+0.25 y)))
    w = schCreateWire(cv "draw" "full" list(pt q) 0.0625 0.0625 0.0)
    schCreateWireLabel(cv car(w) q net "lowerCenter" "R0" "stick" 0.0625 nil)
    q))

procedure(genConn(cv inst termName net)
  let((pt)
    pt = genTermPt(inst termName)
    genStub(cv pt genDir(inst pt) net)))

;; pairs: list of (terminal net)
procedure(genConnAll(cv inst pairs)
  foreach(p pairs genConn(cv inst car(p) cadr(p))))

;; place a symbol and set CDF parameters, params: list of (name value)
procedure(genInst(cv lib cell name xy params)
  let((master inst cdf par)
    master = dbOpenCellViewByType(lib cell "symbol" "" "r")
    unless(master error("cannot open %s/%s/symbol" lib cell))
    inst = schCreateInst(cv master name xy "R0")
    when(params
      cdf = cdfGetInstCDF(inst)
      foreach(p params
        par = cdfFindParamByName(cdf car(p))
        if(par
          then par~>value = cadr(p)
          else genMsg("warning: %s/%s has no parameter %s\n" lib cell car(p)))))
    inst))

procedure(genPin(cv name dir xy)
  let((mname master pin)
    mname  = cond((dir == "input" "ipin") (dir == "output" "opin") (t "iopin"))
    master = dbOpenCellViewByType("basic" mname "symbol" "" "r")
    pin    = schCreatePin(cv master name dir nil xy "R0")
    genStub(cv genTermPt(pin nil) "right" name)))

procedure(genSave(cv what)
  let((chk)
    chk = schCheck(cv)
    dbSave(cv)
    genMsg("%s saved, check (errors warnings) = %L\n" what chk)
    dbClose(cv)
    t))

;; nmos / pmos with sizes
procedure(genNmos(cv name xy)
  genInst(cv GEN_PDK "nmos1v" name xy
    list(list("w" GEN_WN) list("fw" GEN_WN) list("fingers" "1") list("l" GEN_L))))
procedure(genPmos(cv name xy)
  genInst(cv GEN_PDK "pmos1v" name xy
    list(list("w" GEN_WP) list("fw" GEN_WP) list("fingers" "1") list("l" GEN_L))))

;; box symbol drawn with db functions
;; spec: list of (name direction side), side = "left" "right" "top" "bottom"
procedure(genSymbol(libName cellName spec)
  let((cv sp ln h left right top bottom wb hb mwb mhb n i pos mpos
       side edge pend lpt just net fig ex ey lb)
    sp = 0.375   ln = 0.25   h = 0.03125
    left   = setof(p spec nth(2 p) == "left")
    right  = setof(p spec nth(2 p) == "right")
    top    = setof(p spec nth(2 p) == "top")
    bottom = setof(p spec nth(2 p) == "bottom")
    n   = max(length(left) length(right))
    hb  = max(0.5 n*sp/2 - sp/2 + 0.25)
    n   = max(length(top) length(bottom))
    wb  = max(0.5 n*sp/2 - sp/2 + 0.25)
    mwb = 0 - wb
    mhb = 0 - hb
    cv = dbOpenCellViewByType(libName cellName "symbol" "schematicSymbol" "w")
    dbCreateRect(cv list("device" "drawing") list(list(mwb mhb) list(wb hb)))
    foreach(grp list(list("left" left) list("right" right) list("top" top) list("bottom" bottom))
      side = car(grp)
      n = length(cadr(grp))
      i = 0
      foreach(p cadr(grp)
        pos  = n*sp/2 - sp/2 - i*sp
        mpos = 0 - pos
        cond(
          (side == "left"
            edge = list(mwb pos)  pend = list(mwb-ln pos)  lpt = list(mwb+0.05 pos)  just = "centerLeft")
          (side == "right"
            edge = list(wb pos)   pend = list(wb+ln pos)   lpt = list(wb-0.05 pos)   just = "centerRight")
          (side == "top"
            edge = list(mpos hb)  pend = list(mpos hb+ln)  lpt = list(mpos hb-0.05)  just = "upperCenter")
          (t
            edge = list(mpos mhb) pend = list(mpos mhb-ln) lpt = list(mpos mhb+0.05) just = "lowerCenter"))
        dbCreateLine(cv list("device" "drawing") list(edge pend))
        net = dbMakeNet(cv car(p))
        dbCreateTerm(net car(p) cadr(p))
        ex = xCoord(pend)
        ey = yCoord(pend)
        fig = dbCreateRect(cv list("pin" "drawing") list(list(ex-h ey-h) list(ex+h ey+h)))
        dbCreatePin(net fig car(p))
        dbCreateLabel(cv list("pin" "drawing") lpt car(p) just "R0" "stick" 0.0625)
        i = i + 1))
    dbCreateRect(cv list("instance" "drawing")
      list(list(mwb-ln mhb-ln) list(wb+ln hb+ln)))
    errset(dbCreateLabel(cv list("device" "label") list(0 0) cellName
             "centerCenter" "R0" "stick" 0.0625))
    errset(
      progn(
        lb = dbCreateLabel(cv list("annotate" "drawing7") list(wb+0.05 hb+0.05)
               "[@instanceName]" "lowerLeft" "R0" "stick" 0.0625)
        lb~>labelType = "NLPLabel"))
    dbSave(cv)
    dbClose(cv)
    genMsg("%s symbol: %s\n" cellName if(ddGetObj(libName cellName "symbol") "ok" "FAILED"))
    t))

;; any mos with its own size
procedure(genMos(cv cell name xy w l)
  genInst(cv GEN_PDK cell name xy
    list(list("w" w) list("fw" w) list("fingers" "1") list("l" l))))

;; pass transistor device: low-Vt nmos if the PDK has it, else nmos1v
procedure(genPassDev()
  let((cells)
    cells = setof(c ddGetObj(GEN_PDK)~>cells~>name rexMatchp("^nmos" c))
    genMsg("nmos cells in %s: %L\n" GEN_PDK cells)
    if(member("nmos1v_lvt" cells) "nmos1v_lvt" "nmos1v")))

;; ------------------------------------------------------------------
;; cells
;; ------------------------------------------------------------------
procedure(cellInv()
  let((cv mp mn)
    cv = dbOpenCellViewByType(GEN_LIB "inv" "schematic" "schematic" "w")
    mp = genPmos(cv "MP0" list(0 2))
    mn = genNmos(cv "MN0" list(0 0))
    genConnAll(cv mp '(("S" "vdd") ("D" "y") ("G" "a") ("B" "vdd")))
    genConnAll(cv mn '(("S" "vss") ("D" "y") ("G" "a") ("B" "vss")))
    genPin(cv "a"   "input"       list(-3 2.5))
    genPin(cv "y"   "output"      list(-3 2.0))
    genPin(cv "vdd" "inputOutput" list(-3 1.5))
    genPin(cv "vss" "inputOutput" list(-3 1.0))
    genSave(cv "inv schematic")
    genSymbol(GEN_LIB "inv"
      '(("a" "input" "left") ("y" "output" "right")
        ("vdd" "inputOutput" "top") ("vss" "inputOutput" "bottom")))))

;; single nmos pass transistor
procedure(cellPt()
  let((cv mn)
    cv = dbOpenCellViewByType(GEN_LIB "pt" "schematic" "schematic" "w")
    mn = genMos(cv GEN_PASS "MN0" list(0 0) GEN_WN GEN_L)
    genConnAll(cv mn '(("D" "vin") ("S" "vout") ("G" "g") ("B" "vss")))
    genPin(cv "vin"  "inputOutput" list(-3 1.5))
    genPin(cv "vout" "inputOutput" list(-3 1.0))
    genPin(cv "g"    "input"       list(-3 0.5))
    genPin(cv "vss"  "inputOutput" list(-3 0.0))
    genSave(cv "pt schematic")
    genSymbol(GEN_LIB "pt"
      '(("vin" "inputOutput" "left") ("vout" "inputOutput" "right")
        ("g" "input" "top") ("vss" "inputOutput" "bottom")))))

;; level restoring buffer, x = pass network node, y = full swing copy of x
;;   M1 M2 : inverter x -> xb, low switching point (Wn 240n, Wp 120n)
;;   M3    : weak pmos, pulls x up to vdd when xb = 0 (W 120n, L 180n)
;;   M4 M5 : inverter xb -> y
procedure(cellRbuf()
  let((cv m1 m2 m3 m4 m5)
    cv = dbOpenCellViewByType(GEN_LIB "rbuf" "schematic" "schematic" "w")
    m2 = genMos(cv "pmos1v" "M2" list(0 2) "120n" GEN_L)
    m1 = genMos(cv "nmos1v" "M1" list(0 0) "240n" GEN_L)
    m3 = genMos(cv "pmos1v" "M3" list(3 2) "120n" "180n")
    m5 = genMos(cv "pmos1v" "M5" list(6 2) GEN_WP GEN_L)
    m4 = genMos(cv "nmos1v" "M4" list(6 0) GEN_WN GEN_L)
    genConnAll(cv m2 '(("S" "vdd") ("D" "xb") ("G" "x")  ("B" "vdd")))
    genConnAll(cv m1 '(("S" "vss") ("D" "xb") ("G" "x")  ("B" "vss")))
    genConnAll(cv m3 '(("S" "vdd") ("D" "x")  ("G" "xb") ("B" "vdd")))
    genConnAll(cv m5 '(("S" "vdd") ("D" "y")  ("G" "xb") ("B" "vdd")))
    genConnAll(cv m4 '(("S" "vss") ("D" "y")  ("G" "xb") ("B" "vss")))
    genPin(cv "x"   "inputOutput" list(-3 2.5))
    genPin(cv "y"   "output"      list(-3 2.0))
    genPin(cv "vdd" "inputOutput" list(-3 1.5))
    genPin(cv "vss" "inputOutput" list(-3 1.0))
    genSave(cv "rbuf schematic")
    genSymbol(GEN_LIB "rbuf"
      '(("x" "inputOutput" "left") ("y" "output" "right")
        ("vdd" "inputOutput" "top") ("vss" "inputOutput" "bottom")))))

procedure(cellTop()
  let((cv i0 i1 i2 i3 n0 n1 n2 n3 n4 n5 r0 r1 r2)
    cv = dbOpenCellViewByType(GEN_LIB "fs_pt" "schematic" "schematic" "w")
    i0 = genInst(cv GEN_LIB "inv" "I0" list(0 0) nil)
    genConnAll(cv i0 '(("a" "a") ("y" "ab") ("vdd" "vdd") ("vss" "vss")))
    i1 = genInst(cv GEN_LIB "inv" "I1" list(0 3) nil)
    genConnAll(cv i1 '(("a" "b") ("y" "bb") ("vdd" "vdd") ("vss" "vss")))
    i2 = genInst(cv GEN_LIB "inv" "I2" list(0 6) nil)
    genConnAll(cv i2 '(("a" "bin") ("y" "binb") ("vdd" "vdd") ("vss" "vss")))
    i3 = genInst(cv GEN_LIB "inv" "I3" list(0 9) nil)
    genConnAll(cv i3 '(("a" "p") ("y" "pb") ("vdd" "vdd") ("vss" "vss")))
    n0 = genInst(cv GEN_LIB "pt" "N0" list(4 3) nil)
    genConnAll(cv n0 '(("vin" "a") ("vout" "px") ("g" "bb") ("vss" "vss")))
    n1 = genInst(cv GEN_LIB "pt" "N1" list(4 0) nil)
    genConnAll(cv n1 '(("vin" "ab") ("vout" "px") ("g" "b") ("vss" "vss")))
    n2 = genInst(cv GEN_LIB "pt" "N2" list(8 3) nil)
    genConnAll(cv n2 '(("vin" "p") ("vout" "diffx") ("g" "binb") ("vss" "vss")))
    n3 = genInst(cv GEN_LIB "pt" "N3" list(8 0) nil)
    genConnAll(cv n3 '(("vin" "pb") ("vout" "diffx") ("g" "bin") ("vss" "vss")))
    n4 = genInst(cv GEN_LIB "pt" "N4" list(12 3) nil)
    genConnAll(cv n4 '(("vin" "bin") ("vout" "boutx") ("g" "pb") ("vss" "vss")))
    n5 = genInst(cv GEN_LIB "pt" "N5" list(12 0) nil)
    genConnAll(cv n5 '(("vin" "ab") ("vout" "boutx") ("g" "p") ("vss" "vss")))
    r0 = genInst(cv GEN_LIB "rbuf" "R0" list(16 0) nil)
    genConnAll(cv r0 '(("x" "px") ("y" "p") ("vdd" "vdd") ("vss" "vss")))
    r1 = genInst(cv GEN_LIB "rbuf" "R1" list(16 3) nil)
    genConnAll(cv r1 '(("x" "diffx") ("y" "diff") ("vdd" "vdd") ("vss" "vss")))
    r2 = genInst(cv GEN_LIB "rbuf" "R2" list(16 6) nil)
    genConnAll(cv r2 '(("x" "boutx") ("y" "bout") ("vdd" "vdd") ("vss" "vss")))
    genPin(cv "a" "input" list(-4 13.5))
    genPin(cv "b" "input" list(-4 13.0))
    genPin(cv "bin" "input" list(-4 12.5))
    genPin(cv "diff" "output" list(-4 12.0))
    genPin(cv "bout" "output" list(-4 11.5))
    genPin(cv "vdd" "inputOutput" list(-4 11.0))
    genPin(cv "vss" "inputOutput" list(-4 10.5))
    genSave(cv "fs_pt schematic")
    genSymbol(GEN_LIB "fs_pt"
      '(("a" "input" "left") ("b" "input" "left") ("bin" "input" "left")
        ("diff" "output" "right") ("bout" "output" "right")
        ("vdd" "inputOutput" "top") ("vss" "inputOutput" "bottom")))))

;; inputs in gray code, one change at a time, 5 ns per state
;;   abbin : 000 -> 001 -> 011 -> 010 -> 110 -> 111 -> 101 -> 100
;;   a   : td 20n  pw 20n  per 40n
;;   b   : td 10n  pw 20n  per 40n
;;   bin : td 5n  pw 10n  per 20n
procedure(cellTb()
  let((cv x v0 va vb vbin cdiff cbout)
    cv = dbOpenCellViewByType(GEN_LIB "fs_tb" "schematic" "schematic" "w")
    x  = genInst(cv GEN_LIB "fs_pt" "I0" list(0 0) nil)
    genConnAll(cv x '(("a" "a") ("b" "b") ("bin" "bin") ("diff" "diff") ("bout" "bout")
                      ("vdd" "vdd") ("vss" "gnd!")))
    v0 = genInst(cv "analogLib" "vdc" "V0" list(3 0) list(list("vdc" "VDD")))
    genConnAll(cv v0 '(("PLUS" "vdd") ("MINUS" "gnd!")))
    va = genInst(cv "analogLib" "vpulse" "VA" list(5 0)
           list(list("v1" "0") list("v2" "VDD") list("td" "20n") list("tr" "tr")
                list("tf" "tr") list("pw" "20n") list("per" "40n")))
    genConnAll(cv va '(("PLUS" "a") ("MINUS" "gnd!")))
    vb = genInst(cv "analogLib" "vpulse" "VB" list(7 0)
           list(list("v1" "0") list("v2" "VDD") list("td" "10n") list("tr" "tr")
                list("tf" "tr") list("pw" "20n") list("per" "40n")))
    genConnAll(cv vb '(("PLUS" "b") ("MINUS" "gnd!")))
    vbin = genInst(cv "analogLib" "vpulse" "VBIN" list(9 0)
           list(list("v1" "0") list("v2" "VDD") list("td" "5n") list("tr" "tr")
                list("tf" "tr") list("pw" "10n") list("per" "20n")))
    genConnAll(cv vbin '(("PLUS" "bin") ("MINUS" "gnd!")))
    cdiff = genInst(cv "analogLib" "cap" "CDIFF" list(11 0) list(list("c" "CL")))
    genConnAll(cv cdiff '(("PLUS" "diff") ("MINUS" "gnd!")))
    cbout = genInst(cv "analogLib" "cap" "CBOUT" list(13 0) list(list("c" "CL")))
    genConnAll(cv cbout '(("PLUS" "bout") ("MINUS" "gnd!")))
    genSave(cv "fs_tb schematic")))

;; ------------------------------------------------------------------
;; main
;; ------------------------------------------------------------------
genMsg("build start\n")
GEN_PASS = genPassDev()
genMsg("pass transistor device: %s\n" GEN_PASS)
if(genLib(GEN_LIB GEN_PDK)
  then
    foreach(step '(cellInv cellPt cellRbuf cellTop cellTb)
      unless(errset(funcall(step) t)
        genMsg("ERROR in %L: %L\n" step errset.errset)))
  else genMsg("ERROR: library %s not created\n" GEN_LIB))
genMsg("build done\n")
close(genLog)
genLog = nil
unless(isCallable('hiGraphicMode) && hiGraphicMode() exit())
