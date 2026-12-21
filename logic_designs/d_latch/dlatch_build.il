;; dlatch_build.il
;; D latch (four NAND2, static CMOS), gpdk045
;;
;; Library DLATCH_CMOS
;;   nand2      schematic + symbol (transistor level)
;;   dlatch     schematic + symbol, four nand2, pins d clk(in) q qb(out) vdd vss
;;   dlatch_tb  testbench schematic
;; all nmos W 240n, all pmos W 480n, L 45n (same as the layout)
;;
;; Run from ~/524ec0014/FA
;;   terminal : virtuoso -nograph -replay dlatch_build.il > build.log 2>&1
;;   CIW      : load("dlatch_build.il")
;; Summary is written to build_result.txt

GEN_LIB = "DLATCH_CMOS"
GEN_PDK = "gpdk045"
GEN_WN  = "240n"
GEN_WP  = "480n"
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

;; ------------------------------------------------------------------
;; cells
;; ------------------------------------------------------------------
;; nand2: MPA, MPB parallel vdd -> y; MNA y -> n1, MNB n1 -> vss
procedure(cellNand2()
  let((cv mpa mpb mna mnb)
    cv  = dbOpenCellViewByType(GEN_LIB "nand2" "schematic" "schematic" "w")
    mpa = genMos(cv "pmos1v" "MPA" list(0 5)   GEN_WP GEN_L)
    mpb = genMos(cv "pmos1v" "MPB" list(3 5)   GEN_WP GEN_L)
    mna = genMos(cv "nmos1v" "MNA" list(0 2.5) GEN_WN GEN_L)
    mnb = genMos(cv "nmos1v" "MNB" list(0 0)   GEN_WN GEN_L)
    genConnAll(cv mpa '(("S" "vdd") ("D" "y")   ("G" "a") ("B" "vdd")))
    genConnAll(cv mpb '(("S" "vdd") ("D" "y")   ("G" "b") ("B" "vdd")))
    genConnAll(cv mna '(("D" "y")   ("S" "n1")  ("G" "a") ("B" "vss")))
    genConnAll(cv mnb '(("D" "n1")  ("S" "vss") ("G" "b") ("B" "vss")))
    genPin(cv "a"   "input"       list(-3 6.0))
    genPin(cv "b"   "input"       list(-3 5.5))
    genPin(cv "y"   "output"      list(-3 5.0))
    genPin(cv "vdd" "inputOutput" list(-3 4.5))
    genPin(cv "vss" "inputOutput" list(-3 4.0))
    genSave(cv "nand2 schematic")
    genSymbol(GEN_LIB "nand2"
      '(("a" "input" "left") ("b" "input" "left") ("y" "output" "right")
        ("vdd" "inputOutput" "top") ("vss" "inputOutput" "bottom")))))

;; D latch (four NAND2, static CMOS)
;;   I0: n1 = nand(d, clk)      I1: n2 = nand(n1, clk)
;;   I2: q  = nand(n1, qb)      I3: qb = nand(n2, q)      (I2 / I3 hold the state)
;;   clk = 1 : transparent, q follows d      clk = 0 : q holds
procedure(cellTop()
  let((cv i0 i1 i2 i3)
    cv = dbOpenCellViewByType(GEN_LIB "dlatch" "schematic" "schematic" "w")
    i0 = genInst(cv GEN_LIB "nand2" "I0" list(0 0) nil)
    genConnAll(cv i0 '(("a" "d") ("b" "clk") ("y" "n1") ("vdd" "vdd") ("vss" "vss")))
    i1 = genInst(cv GEN_LIB "nand2" "I1" list(4 0) nil)
    genConnAll(cv i1 '(("a" "n1") ("b" "clk") ("y" "n2") ("vdd" "vdd") ("vss" "vss")))
    i2 = genInst(cv GEN_LIB "nand2" "I2" list(0 -3) nil)
    genConnAll(cv i2 '(("a" "n1") ("b" "qb") ("y" "q") ("vdd" "vdd") ("vss" "vss")))
    i3 = genInst(cv GEN_LIB "nand2" "I3" list(4 -3) nil)
    genConnAll(cv i3 '(("a" "n2") ("b" "q") ("y" "qb") ("vdd" "vdd") ("vss" "vss")))
    genPin(cv "d" "input" list(-4 2.5))
    genPin(cv "clk" "input" list(-4 2.0))
    genPin(cv "q" "output" list(-4 1.5))
    genPin(cv "qb" "output" list(-4 1.0))
    genPin(cv "vdd" "inputOutput" list(-4 0.5))
    genPin(cv "vss" "inputOutput" list(-4 0.0))
    genSave(cv "dlatch schematic")
    genSymbol(GEN_LIB "dlatch"
      '(("d" "input" "left") ("clk" "input" "left") ("q" "output" "right") ("qb" "output" "right")
        ("vdd" "inputOutput" "top") ("vss" "inputOutput" "bottom")))))

;; clk : high 5-10, 15-20, 25-30, 35-40 ns (10 ns period)
;; d   : changes at 3.5, 7.5, 11.5, 15.5 ... ns (8 ns period), never on a clk edge
;;       so q follows d while clk is high and holds while clk is low
;;   d   : td 3.5n  pw 4n  per 8n
;;   clk : td 5n    pw 5n  per 10n
procedure(cellTb()
  let((cv x v0 vd vclk cq cqb)
    cv = dbOpenCellViewByType(GEN_LIB "dlatch_tb" "schematic" "schematic" "w")
    x  = genInst(cv GEN_LIB "dlatch" "I0" list(0 0) nil)
    genConnAll(cv x '(("d" "d") ("clk" "clk") ("q" "q") ("qb" "qb")
                      ("vdd" "vdd") ("vss" "gnd!")))
    v0 = genInst(cv "analogLib" "vdc" "V0" list(3 0) list(list("vdc" "VDD")))
    genConnAll(cv v0 '(("PLUS" "vdd") ("MINUS" "gnd!")))
    vd = genInst(cv "analogLib" "vpulse" "VD" list(5 0)
           list(list("v1" "0") list("v2" "VDD") list("td" "3.5n") list("tr" "tr")
                list("tf" "tr") list("pw" "4n") list("per" "8n")))
    genConnAll(cv vd '(("PLUS" "d") ("MINUS" "gnd!")))
    vclk = genInst(cv "analogLib" "vpulse" "VCLK" list(7 0)
           list(list("v1" "0") list("v2" "VDD") list("td" "5n") list("tr" "tr")
                list("tf" "tr") list("pw" "5n") list("per" "10n")))
    genConnAll(cv vclk '(("PLUS" "clk") ("MINUS" "gnd!")))
    cq  = genInst(cv "analogLib" "cap" "CQ"  list(9 0)  list(list("c" "CL")))
    genConnAll(cv cq  '(("PLUS" "q")  ("MINUS" "gnd!")))
    cqb = genInst(cv "analogLib" "cap" "CQB" list(11 0) list(list("c" "CL")))
    genConnAll(cv cqb '(("PLUS" "qb") ("MINUS" "gnd!")))
    genSave(cv "dlatch_tb schematic")))

;; ------------------------------------------------------------------
;; main
;; ------------------------------------------------------------------
genMsg("build start\n")
if(genLib(GEN_LIB GEN_PDK)
  then
    foreach(step '(cellNand2 cellTop cellTb)
      unless(errset(funcall(step) t)
        genMsg("ERROR in %L: %L\n" step errset.errset)))
  else genMsg("ERROR: library %s not created\n" GEN_LIB))
genMsg("build done\n")
close(genLog)
genLog = nil
unless(isCallable('hiGraphicMode) && hiGraphicMode() exit())
