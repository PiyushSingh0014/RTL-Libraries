;; dlatch_layout.il
;; layout of DLATCH_CMOS/dlatch (D latch (four NAND2, static CMOS)), gpdk045
;; run dlatch_build.il first
;; lab manual style: pcells with integrated body ties, N-well around the
;; pmos, poly gates, M1_PO input contacts, metal1 routing, VDD / VSS rails
;; at the top / bottom edge of the PR boundary
;; cells made here: nand2, dlatch
;;   dlatch = I0 nand2 | I1 nand2 | I2 nand2 | I3 nand2 side by side,
;;   joined on metal2 / metal3 (one metal3 track per net)
;;
;;   terminal : virtuoso -nograph -replay dlatch_layout.il > layout.log 2>&1
;;   CIW      : load("dlatch_layout.il")
;; Summary (pcell parameters, pins, rules) is written to layout_result.txt

LY_LIB = "DLATCH_CMOS"
LY_PDK = "gpdk045"
LY_WN  = "240n"
LY_WP  = "480n"
LY_L   = "45n"
LY_LEAFPINS = nil      ; t: the leaf cell is the top cell and gets its pins

;; ------------------------------------------------------------------
;; layout helpers (lab manual style, gpdk045)
;; ------------------------------------------------------------------
LY_TF  = techGetTechFile(ddGetObj(LY_PDK))
LY_SP  = 0.1        ; gap between neighbouring pcells
LY_GAP = 0.9        ; gap between the nmos and pmos rows
LY_RH  = 0.12       ; rail height
LY_PC  = 0.06       ; half size of the poly contact metal pad
LY_PINLOC = makeTable("pins" nil)
lyLog  = outfile("layout_result.txt")

procedure(lyMsg(fmt @rest args)
  apply('printf cons(fmt args))
  when(lyLog
    apply('fprintf cons(lyLog cons(fmt args)))
    drain(lyLog)))

procedure(lyRule(rule layer default)
  let((v)
    v = car(errset(techGetSpacingRule(LY_TF rule layer)))
    lyMsg("rule %s %s = %L\n" rule layer v)
    if(numberp(v) v default)))

;; set a pcell parameter by its CDF name or by the prompt in the form
procedure(lySet(inst key value)
  let((cdf par)
    cdf = cdfGetInstCDF(inst)
    par = car(setof(p cdf~>parameters p~>name == key || p~>prompt == key))
    if(par
      then par~>value = value
           lyMsg("  %s: %s (%s) = %L\n" inst~>name par~>prompt par~>name value)
      else lyMsg("  warning: %s has no parameter %s\n" inst~>name key))
    par))

procedure(lyPin(inst term)
  let((tm fig)
    tm = car(setof(x inst~>master~>terminals x~>name == term))
    when(tm
      fig = car(car(tm~>pins)~>figs)
      dbTransformBBox(fig~>bBox inst~>transform))))

procedure(lyXY(b) centerBox(b))
procedure(lyX(b) xCoord(centerBox(b)))
procedure(lyY(b) yCoord(centerBox(b)))
procedure(lyLeft(i) xCoord(lowerLeft(i~>bBox)))
procedure(lyRight(i) xCoord(upperRight(i~>bBox)))
procedure(lyBot(i) yCoord(lowerLeft(i~>bBox)))
procedure(lyTop(i) yCoord(upperRight(i~>bBox)))

;; transistor pcell
;;   sLeft : t = source must end up on the left, nil = on the right
;;   tap   : t = integrated body tie on the source side
procedure(lyMos(cv cell name sLeft tap w)
  let((inst s d pcellSLeft)
    inst = dbCreateParamInstByMasterName(cv LY_PDK cell "layout" name list(0 0) "R0")
    unless(inst error("cannot place %s/%s/layout" LY_PDK cell))
    lySet(inst "w" w)
    lySet(inst "fw" w)
    lySet(inst "fingers" "1")
    lySet(inst "l" LY_L)
    s = lyPin(inst "S")
    d = lyPin(inst "D")
    unless(s && d error("no S/D pins on %s" name))
    pcellSLeft = xCoord(centerBox(s)) < xCoord(centerBox(d))
    when(tap
      lySet(inst "Bodytie Type" "Integrated")
      lySet(inst "Left Tap"  pcellSLeft)
      lySet(inst "Right Tap" !pcellSLeft))
    unless(pcellSLeft == sLeft
      inst~>orient = "MY")
    lyMsg("%s %s orient %s bBox %L terminals %L\n" name cell inst~>orient
          inst~>bBox inst~>master~>terminals~>name)
    inst))

;; gate centre: G pin if present, else halfway between S and D
procedure(lyGate(inst)
  let((g s d)
    g = lyPin(inst "G")
    s = lyPin(inst "S")
    d = lyPin(inst "D")
    if(g
      then centerBox(g)
      else list(lyX(s)/2 + lyX(d)/2 lyY(s)))))

;; move an instance so that its gate is at x = gx and its bBox bottom at y = by
procedure(lyPlace(inst gx by)
  let((g)
    g = lyGate(inst)
    inst~>xy = list(xCoord(inst~>xy) + gx - xCoord(g)
                    yCoord(inst~>xy) + by - lyBot(inst))))

;; move an instance just right of another one, bBox bottom at y = by
procedure(lyPlaceRight(inst prev by)
  inst~>xy = list(xCoord(inst~>xy) + lyRight(prev) - lyLeft(inst) + LY_SP
                  yCoord(inst~>xy) + by - lyBot(inst)))

procedure(lyPath(cv layer pts w)
  let((clean)
    foreach(p pts
      unless(clean && xCoord(car(clean)) == xCoord(p) && yCoord(car(clean)) == yCoord(p)
        clean = cons(p clean)))
    dbCreatePath(cv list(layer "drawing") reverse(clean) w)))

procedure(lyBox(cv layer purpose x1 y1 x2 y2)
  car(errset(dbCreateRect(cv list(layer purpose) list(list(x1 y1) list(x2 y2))))))

procedure(lyVia(cv name pt)
  let((vd)
    vd = techFindViaDefByName(LY_TF name)
    if(vd
      then dbCreateVia(cv vd pt "R0")
      else lyMsg("warning: via %s not in techfile\n" name) nil)))

;; pin = pin shape + terminal + label
procedure(lyIOPin(cv name dir layer x1 y1 x2 y2)
  let((fig net)
    fig = lyBox(cv layer "pin" x1 y1 x2 y2)
    unless(fig fig = lyBox(cv layer "drawing" x1 y1 x2 y2))
    net = dbMakeNet(cv name)
    dbCreateTerm(net name dir)
    dbCreatePin(net fig name)
    unless(errset(dbCreateLabel(cv list(layer "pin") list(x1/2+x2/2 y1/2+y2/2)
                                name "centerCenter" "R0" "stick" 0.04))
      dbCreateLabel(cv list(layer "drawing") list(x1/2+x2/2 y1/2+y2/2)
                    name "centerCenter" "R0" "stick" 0.04))))

;; signal pin of a leaf cell: remember where it is; draw the pin only when
;; the leaf is the top cell (LY_LEAFPINS = t)
procedure(lyLeafPin(cv cell name dir x y hw hh)
  LY_PINLOC[strcat(cell ":" name)] = list(x y)
  when(LY_LEAFPINS
    lyIOPin(cv name dir "Metal1" x-hw y-hh x+hw y+hh)))

;; PR boundary, N-well, rails (and rail pins when the leaf is the top cell)
procedure(lyFrame(cv xL xR vssY vddY pBot)
  unless(lyBox(cv "prBoundary" "drawing" xL vssY-LY_RH/2 xR vddY+LY_RH/2)
    lyBox(cv "prBoundary" "boundary" xL vssY-LY_RH/2 xR vddY+LY_RH/2))
  lyBox(cv "Nwell" "drawing" xL pBot-0.1 xR vddY+LY_RH/2)
  lyBox(cv "Metal1" "drawing" xL vssY-LY_RH/2 xR vssY+LY_RH/2)
  lyBox(cv "Metal1" "drawing" xL vddY-LY_RH/2 xR vddY+LY_RH/2)
  when(LY_LEAFPINS
    lyIOPin(cv "vdd" "inputOutput" "Metal1" xL vddY-LY_RH/2 xR vddY+LY_RH/2)
    lyIOPin(cv "vss" "inputOutput" "Metal1" xL vssY-LY_RH/2 xR vssY+LY_RH/2))
  LY_VSSY = vssY
  LY_VDDY = vddY
  LY_PBOT = pBot)

;; gate poly from nmos channel to pmos channel, stub to an M1_PO contact
procedure(lyGatePoly(cv gx yN yP xc yc)
  lyPath(cv "Poly" list(list(gx yN) list(gx yP)) LY_WPO)
  lyPath(cv "Poly" list(list(gx yc) list(xc yc)) LY_WPO)
  lyVia(cv "M1_PO" list(xc yc)))

;; ------------------------------------------------------------------
;; leaf cell: inverter
;;   [tap|S  MP  D]        pmos
;;     [a]|      | y
;;   [tap|S  MN  D]        nmos
;; ------------------------------------------------------------------
procedure(lyInv(cell)
  let((cv mn mp g nTop nBot pBot pTop nS nD pS pD yc xa xL xR vssY vddY)
    cv = dbOpenCellViewByType(LY_LIB cell "layout" "maskLayout" "w")
    mn = lyMos(cv "nmos1v" "MN" t t LY_WN)
    mp = lyMos(cv "pmos1v" "MP" t t LY_WP)
    g  = xCoord(lyGate(mn))
    lyPlace(mn g 0)
    nTop = lyTop(mn)  nBot = lyBot(mn)
    lyPlace(mp g nTop + LY_GAP)
    pBot = lyBot(mp)  pTop = lyTop(mp)
    nS = lyPin(mn "S")  nD = lyPin(mn "D")
    pS = lyPin(mp "S")  pD = lyPin(mp "D")
    xL = min(lyLeft(mn) lyLeft(mp)) - 0.1
    xR = max(lyRight(mn) lyRight(mp)) + 0.1
    vssY = nBot - 0.1 - LY_RH/2
    vddY = pTop + 0.1 + LY_RH/2
    yc = nTop/2 + pBot/2
    lyFrame(cv xL xR vssY vddY pBot)
    lyPath(cv "Metal1" list(lyXY(nS) list(lyX(nS) vssY)) LY_WM)
    lyPath(cv "Metal1" list(lyXY(pS) list(lyX(pS) vddY)) LY_WM)
    lyPath(cv "Metal1" list(lyXY(pD) list(lyX(pD) yc) list(lyX(nD) yc) lyXY(nD)) LY_WM)
    xa = g - 0.25
    lyGatePoly(cv g lyY(nS) lyY(pS) xa yc)
    lyLeafPin(cv cell "a" "input"  xa yc LY_PC LY_PC)
    lyLeafPin(cv cell "y" "output" lyX(nD) yc 0.04 0.04)
    dbSave(cv)
    lyMsg("%s layout saved, %L x %L um\n" cell xR - xL vddY - vssY + LY_RH)
    dbClose(cv)
    t))

;; ------------------------------------------------------------------
;; leaf cell: nand2
;;   [tap|S  MPB  D]-y-[D  MPA  S|tap]    pmos parallel, drains face each other
;;            b    \__y__/   a   |        y bar below the pmos row
;;          [b]|          [a]|  y         contacts near the nmos row
;;   [tap|S  MNB  D]-n1-[S  MNA  D]       nmos series
;; ------------------------------------------------------------------
procedure(lyNand(cell)
  let((cv mnb mna mpb mpa gb ga nTop nBot pBot pTop nbS nbD naS naD pbS pbD paS paD
       ypc ymid xL xR vssY vddY xa xb)
    cv  = dbOpenCellViewByType(LY_LIB cell "layout" "maskLayout" "w")
    mnb = lyMos(cv "nmos1v" "MNB" t   t   LY_WN)    ; source vss + tap, left
    mna = lyMos(cv "nmos1v" "MNA" t   nil LY_WN)    ; source n1, left
    mpb = lyMos(cv "pmos1v" "MPB" t   t   LY_WP)    ; source vdd + tap, left
    mpa = lyMos(cv "pmos1v" "MPA" nil t   LY_WP)    ; source vdd + tap, right
    lyPlace(mnb xCoord(lyGate(mnb)) 0)
    lyPlaceRight(mna mnb 0)
    gb = xCoord(lyGate(mnb))
    ga = xCoord(lyGate(mna))
    nTop = max(lyTop(mnb) lyTop(mna))  nBot = min(lyBot(mnb) lyBot(mna))
    lyPlace(mpb gb nTop + LY_GAP)
    lyPlace(mpa ga nTop + LY_GAP)
    pBot = min(lyBot(mpb) lyBot(mpa))  pTop = max(lyTop(mpb) lyTop(mpa))
    when(lyRight(mpb) > lyLeft(mpa)
      lyMsg("note: MPB and MPA bBoxes overlap by %L\n" lyRight(mpb) - lyLeft(mpa)))
    nbS = lyPin(mnb "S")  nbD = lyPin(mnb "D")
    naS = lyPin(mna "S")  naD = lyPin(mna "D")
    pbS = lyPin(mpb "S")  pbD = lyPin(mpb "D")
    paS = lyPin(mpa "S")  paD = lyPin(mpa "D")
    xL = min(lyLeft(mnb) lyLeft(mpb)) - 0.1
    xR = max(lyRight(mna) lyRight(mpa)) + 0.1
    vssY = nBot - 0.1 - LY_RH/2
    vddY = pTop + 0.1 + LY_RH/2
    ypc  = nTop + 0.3
    ymid = pBot - 0.3
    lyFrame(cv xL xR vssY vddY pBot)
    lyPath(cv "Metal1" list(lyXY(nbS) list(lyX(nbS) vssY)) LY_WM)
    lyPath(cv "Metal1" list(lyXY(pbS) list(lyX(pbS) vddY)) LY_WM)
    lyPath(cv "Metal1" list(lyXY(paS) list(lyX(paS) vddY)) LY_WM)
    lyPath(cv "Metal1" list(lyXY(nbD) list(lyX(naS) lyY(nbD))) LY_WM)
    lyPath(cv "Metal1" list(lyXY(pbD) list(lyX(paD) lyY(pbD))) LY_WM)
    lyPath(cv "Metal1"
      list(lyXY(paD) list(lyX(paD) ymid) list(lyX(naD) ymid) lyXY(naD)) LY_WM)
    xb = gb - 0.25
    xa = ga - 0.25
    lyGatePoly(cv gb lyY(nbS) lyY(pbS) xb ypc)
    lyGatePoly(cv ga lyY(naS) lyY(paS) xa ypc)
    lyLeafPin(cv cell "b" "input"  xb ypc LY_PC LY_PC)
    lyLeafPin(cv cell "a" "input"  xa ypc LY_PC LY_PC)
    lyLeafPin(cv cell "y" "output" ga ymid 0.04 0.04)
    dbSave(cv)
    lyMsg("%s layout saved, %L x %L um\n" cell xR - xL vddY - vssY + LY_RH)
    dbClose(cv)
    t))

;; ------------------------------------------------------------------
;; leaf cell: nor2
;;   [tap|S  MPA  D]-p1-[S  MPB  D]       pmos series
;;          [a]|         [b]|    |        contacts near the pmos row
;;             a    __y__   b    |        y bar above the nmos row
;;   [tap|S  MNA  D]-y-[D  MNB  S|tap]    nmos parallel, drains face each other
;; ------------------------------------------------------------------
procedure(lyNor(cell)
  let((cv mna mnb mpa mpb ga gb nTop nBot pBot pTop naS naD nbS nbD paS paD pbS pbD
       ypc ymid xL xR vssY vddY xa xb)
    cv  = dbOpenCellViewByType(LY_LIB cell "layout" "maskLayout" "w")
    mpa = lyMos(cv "pmos1v" "MPA" t   t   LY_WP)    ; source vdd + tap, left
    mpb = lyMos(cv "pmos1v" "MPB" t   nil LY_WP)    ; source p1, left
    mna = lyMos(cv "nmos1v" "MNA" t   t   LY_WN)    ; source vss + tap, left
    mnb = lyMos(cv "nmos1v" "MNB" nil t   LY_WN)    ; source vss + tap, right
    ;; pmos pitch sets the gate positions, nmos row goes under them
    lyPlace(mpa xCoord(lyGate(mpa)) 10)
    lyPlaceRight(mpb mpa 10)
    ga = xCoord(lyGate(mpa))
    gb = xCoord(lyGate(mpb))
    lyPlace(mna ga 0)
    lyPlace(mnb gb 0)
    nTop = max(lyTop(mna) lyTop(mnb))  nBot = min(lyBot(mna) lyBot(mnb))
    when(lyRight(mna) > lyLeft(mnb)
      lyMsg("note: MNA and MNB bBoxes overlap by %L\n" lyRight(mna) - lyLeft(mnb)))
    lyPlace(mpa ga nTop + LY_GAP)
    lyPlace(mpb gb nTop + LY_GAP)
    pBot = min(lyBot(mpa) lyBot(mpb))  pTop = max(lyTop(mpa) lyTop(mpb))
    paS = lyPin(mpa "S")  paD = lyPin(mpa "D")
    pbS = lyPin(mpb "S")  pbD = lyPin(mpb "D")
    naS = lyPin(mna "S")  naD = lyPin(mna "D")
    nbS = lyPin(mnb "S")  nbD = lyPin(mnb "D")
    xL = min(lyLeft(mna) lyLeft(mpa)) - 0.1
    xR = max(lyRight(mnb) lyRight(mpb)) + 0.1
    vssY = nBot - 0.1 - LY_RH/2
    vddY = pTop + 0.1 + LY_RH/2
    ypc  = pBot - 0.3
    ymid = nTop + 0.3
    lyFrame(cv xL xR vssY vddY pBot)
    lyPath(cv "Metal1" list(lyXY(paS) list(lyX(paS) vddY)) LY_WM)
    lyPath(cv "Metal1" list(lyXY(naS) list(lyX(naS) vssY)) LY_WM)
    lyPath(cv "Metal1" list(lyXY(nbS) list(lyX(nbS) vssY)) LY_WM)
    lyPath(cv "Metal1" list(lyXY(paD) list(lyX(pbS) lyY(paD))) LY_WM)
    lyPath(cv "Metal1" list(lyXY(naD) list(lyX(nbD) lyY(naD))) LY_WM)
    lyPath(cv "Metal1"
      list(lyXY(pbD) list(lyX(pbD) ymid) list(lyX(nbD) ymid) lyXY(nbD)) LY_WM)
    xa = ga - 0.25
    xb = gb - 0.25
    lyGatePoly(cv ga lyY(naS) lyY(paS) xa ypc)
    lyGatePoly(cv gb lyY(nbS) lyY(pbS) xb ypc)
    lyLeafPin(cv cell "a" "input"  xa ypc LY_PC LY_PC)
    lyLeafPin(cv cell "b" "input"  xb ypc LY_PC LY_PC)
    lyLeafPin(cv cell "y" "output" gb ymid 0.04 0.04)
    dbSave(cv)
    lyMsg("%s layout saved, %L x %L um\n" cell xR - xL vddY - vssY + LY_RH)
    dbClose(cv)
    t))

;; ------------------------------------------------------------------
;; composite cell: leaf layouts side by side (shared rails and N-well),
;; connections: M2_M1 via on the leaf pin, metal2 straight to a metal3
;; track (one per net, over the pmos row, then over the nmos row)
;;   leaves : list of (instName leafCell)
;;   nets   : list of (net dir ((inst pin) ...)), dir nil for internal nets
;; ------------------------------------------------------------------
procedure(lyComposite(cell leaves nets)
  let((cv x master bb inst places off pts tY xs xmin xmax i w2 w3 pinX)
    cv = dbOpenCellViewByType(LY_LIB cell "layout" "maskLayout" "w")
    w2 = max(lyRule("minWidth" "Metal2" 0.07) 0.07)
    w3 = max(lyRule("minWidth" "Metal3" 0.07) 0.07)
    x = 0
    foreach(lf leaves
      master = dbOpenCellViewByType(LY_LIB cadr(lf) "layout" "" "r")
      bb  = master~>bBox
      off = x - xCoord(lowerLeft(bb))
      inst = dbCreateInst(cv master car(lf) list(off 0) "R0")
      places = cons(list(car(lf) cadr(lf) off) places)
      x = x + xCoord(upperRight(bb)) - xCoord(lowerLeft(bb)))
    ;; outline, rails as pins across the whole cell
    unless(lyBox(cv "prBoundary" "drawing" 0 LY_VSSY-LY_RH/2 x LY_VDDY+LY_RH/2)
      lyBox(cv "prBoundary" "boundary" 0 LY_VSSY-LY_RH/2 x LY_VDDY+LY_RH/2))
    lyIOPin(cv "vdd" "inputOutput" "Metal1" 0 LY_VDDY-LY_RH/2 x LY_VDDY+LY_RH/2)
    lyIOPin(cv "vss" "inputOutput" "Metal1" 0 LY_VSSY-LY_RH/2 x LY_VSSY+LY_RH/2)
    ;; nets
    i = 0
    foreach(n nets
      ;; tracks: four over the pmos row, then over the nmos row
      tY = if(i < 4 then LY_PBOT + 0.1 + 0.2 * i else LY_VSSY + 0.25 + 0.2 * (i - 4))
      xs = nil
      foreach(ip caddr(n)
        let((pl loc p)
          pl  = car(setof(q places car(q) == car(ip)))
          loc = LY_PINLOC[strcat(cadr(pl) ":" cadr(ip))]
          unless(loc error("no pin %s on %s" cadr(ip) cadr(pl)))
          p = list(xCoord(loc) + caddr(pl) yCoord(loc))
          lyMsg("  net %s: %s.%s at %L\n" car(n) car(ip) cadr(ip) p)
          lyVia(cv "M2_M1" p)
          lyPath(cv "Metal2" list(p list(xCoord(p) tY)) w2)
          lyVia(cv "M3_M2" list(xCoord(p) tY))
          xs = cons(xCoord(p) xs)))
      xmin = apply('min xs)
      xmax = apply('max xs)
      ;; single-pin nets get a short track so the top pin has room
      when(xmax - xmin < 0.3 xmax = xmin + 0.3)
      lyPath(cv "Metal3" list(list(xmin tY) list(xmax tY)) w3)
      when(cadr(n)
        pinX = if(cadr(n) == "output" xmax xmin)
        lyIOPin(cv car(n) cadr(n) "Metal3" pinX-0.1 tY-w3/2 pinX+0.1 tY+w3/2))
      i = i + 1)
    dbSave(cv)
    lyMsg("%s layout saved, %L x %L um\n" cell x LY_VDDY - LY_VSSY + LY_RH)
    dbClose(cv)
    t))

;; ------------------------------------------------------------------
;; main
;; ------------------------------------------------------------------
lyMsg("layout start\n")
unless(LY_TF lyMsg("ERROR: no techfile for %s\n" LY_PDK))
LY_WM  = max(lyRule("minWidth" "Metal1" 0.06) 0.08)
LY_WPO = lyRule("minWidth" "Poly" 0.045)
unless(errset(
    progn(
      lyNand("nand2")
      lyComposite("dlatch"
      '(("I0" "nand2") ("I1" "nand2") ("I2" "nand2") ("I3" "nand2"))
      '(("d" "input" (("I0" "a")))
       ("clk" "input" (("I0" "b") ("I1" "b")))
       ("n1" nil (("I0" "y") ("I1" "a") ("I2" "a")))
       ("n2" nil (("I1" "y") ("I3" "a")))
       ("q" "output" (("I2" "y") ("I3" "b")))
       ("qb" "output" (("I3" "y") ("I2" "b"))))))
    t)
  lyMsg("ERROR in layout: %L\n" errset.errset))
lyMsg("layout done\n")
close(lyLog)
lyLog = nil
unless(isCallable('hiGraphicMode) && hiGraphicMode() exit())
