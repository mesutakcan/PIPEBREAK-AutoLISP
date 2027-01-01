; PIPEBREAK AutoLISP
; ------------------------------------------------
; Break a pipe drawn with two lines and add break symbols in AutoCAD
; ------------------------------------------------
; - Commands: PIPEBREAK (PBR) and PIPEEND (PBE)
; - Works with parallel LINE and LWPOLYLINE straight segments
; - Break symbol can also be added to an existing pipe end
; - Default gap, custom gap or removal of one pipe end
; - S-shaped break symbol on the layer of the first line
; ------------------------------------------------
; v1.0
; 01/01/2027
; https://github.com/mesutakcan/PIPEBREAK-AutoLISP
;-------------------------------------------------
; Mesut Akcan
; makcan@gmail.com
; https://mesutakcan.blogspot.com
; https://www.youtube.com/@mesutakcan
;-------------------------------------------------

(setq pbr:bulge 0.4 ; Bulge factor controls the curvature of the break symbol
      pbr:gap   0.5 ; Default gap width as a ratio of the distance between pipe lines
)

; Basic arithmetic helpers for 3D point and vector lists
(defun pbr:add (a b) (mapcar '+ a b)) ; Add corresponding vector components
(defun pbr:sub (a b) (mapcar '- a b)) ; Subtract the second vector from the first
(defun pbr:mul (v k) (mapcar '(lambda (x) (* x k)) v)) ; Scale each component by k
(defun pbr:dot (a b) (apply '+ (mapcar '* a b))) ; Dot product, used for projection and alignment checks
(defun pbr:unit (v) (pbr:mul v (/ 1.0 (distance '(0.0 0.0 0.0) v)))) ; Normalize v to unit length
(defun pbr:val (code data) (cdr (assoc code data))) ; Read a DXF group value from an entity list

; Return the signed distance from org to pt along the unit direction u
(defun pbr:station (pt org u) (pbr:dot (pbr:sub pt org) u))

; Return the 2D distance from pt to the polyline segment a b with the given bulge
(defun pbr:segdist (pt a b bulge / d len k cen r ang)
  (setq d   (pbr:sub b a) ; Chord vector
        len (distance a b) ; Chord length
  )
  (if (equal bulge 0.0 1e-8)
    (progn
      ; Straight segment: project pt onto the chord and clamp the result to its ends
      (setq k (max 0.0 (min 1.0 (/ (pbr:dot (pbr:sub pt a) d) (* len len)))))
      (distance pt (pbr:add a (pbr:mul d k)))
    )
    (progn
      ; Arc segment: find the center from the chord midpoint and the bulge value
      (setq k   (/ (- 1.0 (* bulge bulge)) (* 4.0 bulge))
            cen (list (- (/ (+ (car a) (car b)) 2.0) (* k (cadr d)))
                      (+ (/ (+ (cadr a) (cadr b)) 2.0) (* k (car d))))
            r   (distance cen a)
            ; Angle from the start point to pt, measured in the direction of the arc
            ang (- (angle cen pt) (angle cen a))
      )
      (if (< bulge 0.0) (setq ang (- ang)))
      (setq ang (rem (+ ang (* 4.0 pi)) (* 2.0 pi)))
      ; Inside the sweep use the radial distance, otherwise the nearer end point
      (if (<= ang (* 4.0 (atan (abs bulge))))
        (abs (- (distance cen pt) r))
        (min (distance pt a) (distance pt b))
      )
    )
  )
)

; Build the edge record of the LWPOLYLINE segment nearest to the WCS point pt.
; Returns an error message when that segment cannot be used.
(defun pbr:segment (ent data pt / verts bulges n i a b dist best idx z)
  ; Collect the vertices and bulge values in drawing order
  (foreach g data
    (cond
      ((= (car g) 10) (setq verts (cons (cdr g) verts)))
      ((= (car g) 42) (setq bulges (cons (cdr g) bulges)))
    )
  )
  (setq verts  (reverse verts)
        bulges (reverse bulges)
        n      (length verts)
        ; Vertices are stored in OCS, so the pick point is converted to OCS too
        pt     (trans pt 0 ent)
        pt     (list (car pt) (cadr pt))
        i      0
  )
  ; Find the segment with the smallest distance to the pick point
  (while (< i (1- n))
    (setq a (nth i verts)
          b (nth (1+ i) verts)
    )
    (if (> (distance a b) 1e-8) ; Zero length segments are ignored
      (progn
        (setq dist (pbr:segdist pt a b (nth i bulges)))
        (if (or (not best) (< dist best))
          (setq best dist
                idx  i
          )
        )
      )
    )
    (setq i (1+ i))
  )
  (cond
    ((= 1 (logand 1 (pbr:val 70 data))) "Closed polylines are not supported.")
    ((not idx) "Polyline has no usable segment.")
    ((not (equal (nth idx bulges) 0.0 1e-8)) "Arc segments are not supported.")
    (T
     (setq z (pbr:val 38 data)) ; Elevation of the polyline
     (list
       (cons 'p (trans (append (nth idx verts) (list z)) ent 0))
       (cons 'q (trans (append (nth (1+ idx) verts) (list z)) ent 0))
       ; An end is free only when it is also an end of the whole polyline
       (cons 'pfree (= idx 0))
       (cons 'qfree (= idx (- n 2)))
     )
    )
  )
)

; Keep prompting until a usable pipe edge is selected; Enter returns nil.
; The edge record holds the entity, pick point, DXF data, end points and free end flags.
(defun pbr:pick (msg / sel data kind edge done)
  (while (not done) ; Loop until a valid selection is made or Enter is pressed
    ; Reset errno so a missed pick can be distinguished from Enter
    (setvar 'errno 0)
    (setq sel (entsel msg)) ; Prompt the user to select an entity and return its name and pick point
    (cond
      (sel ; If an entity was selected, check its type and layer lock status
       (setq data (entget (car sel)) ; Get the DXF data for the selected entity
             kind (pbr:val 0 data)
       )
       (cond
         ((not (member kind '("LINE" "LWPOLYLINE")))
          (princ "\nObject is not a LINE or LWPOLYLINE."))

         ; Bit 4 in the layer's DXF 70 flags indicates a locked layer
         ((= 4 (logand 4 (pbr:val 70 (tblsearch "LAYER" (pbr:val 8 data)))))
          (princ "\nObject is on a locked layer.")
         )
         (T
          (setq edge (if (= kind "LINE")
                       ; Both ends of a LINE are free
                       (list (cons 'p (pbr:val 10 data))
                             (cons 'q (pbr:val 11 data))
                             '(pfree . T)
                             '(qfree . T))
                       (pbr:segment (car sel) data (trans (cadr sel) 1 0))
                     )
          )
          (cond
            ((= (type edge) 'STR) (princ (strcat "\n" edge)))
            ((equal (pbr:val 'p edge) (pbr:val 'q edge) 1e-8) (princ "\nObject has zero length."))
            (T
             (setq edge (append (list (cons 'ent (car sel))
                                      (cons 'pick (cadr sel))
                                      (cons 'data data))
                                edge)
                   done T ; Valid selection made
             )
             (redraw (car sel) 3) ; Highlight the selected object
             (setq marked (cons (car sel) marked)) ; Remember it so the highlight can be removed
            )
          )
         )
       )
      )
      ; If no entity was selected, errno 7 means a missed pick, otherwise Enter was pressed
      ((= (getvar 'errno) 7) (princ "\nNothing selected."))
      (T (setq edge nil done T)) ; Exit the loop on Enter
    )
  )
  (if (= (type edge) 'LIST) edge) ; Return the edge record, or nil if Enter was pressed
)

; Select two pipe edges and return (edge1 edge2 u org offs width), or nil
(defun pbr:select (msg / e1 e2 u u2 org offs width)
  (if
    (and (setq e1 (pbr:pick msg))
         (setq e2 (pbr:pick "\nSelect second pipe line: "))
    )
    (progn
      (setq ; u is the normalized direction of the first edge, u2 of the second
            u     (pbr:unit (pbr:sub (pbr:val 'q e1) (pbr:val 'p e1)))
            u2    (pbr:unit (pbr:sub (pbr:val 'q e2) (pbr:val 'p e2)))
            ; Convert the pick point from UCS to WCS, then project it onto the first edge
            org   (pbr:add
                    (pbr:val 'p e1)
                    (pbr:mul u (pbr:station (trans (pbr:val 'pick e1) 1 0) (pbr:val 'p e1) u))
                  )
            ; Remove the axis component to get the perpendicular offset to the second edge
            offs  (pbr:sub (pbr:val 'p e2) org)
            offs  (pbr:sub offs (pbr:mul u (pbr:dot offs u)))
            width (distance '(0.0 0.0 0.0) offs) ; Distance between the two parallel pipe lines
      )
      ; Validate that the selection is two distinct, parallel, planar pipe edges
      (cond
        ((eq (pbr:val 'ent e1) (pbr:val 'ent e2)) (princ "\nSelect two different objects."))
        ; A dot product close to 1 or -1 confirms both edges are parallel
        ((< (abs (pbr:dot u u2)) 0.99999999) (princ "\nLines are not parallel."))
        ((< width 1e-8) (princ "\nLines are collinear."))
        ((not (and (equal (caddr u) 0.0 1e-8) (equal (caddr offs) 0.0 1e-8)))
         (princ "\nLines must be parallel to the WCS XY plane.")
        )
        (T (list e1 e2 u org offs width))
      )
    )
  )
)

; Return the station range of an edge as (lo hi lofree hifree)
(defun pbr:range (edge org u / t0 t1)
  (setq t0 (pbr:station (pbr:val 'p edge) org u) ; Station of the first endpoint
        t1 (pbr:station (pbr:val 'q edge) org u) ; Station of the second endpoint
  )
  ; Order the stations and keep each free end flag with its station
  (if (< t0 t1)
    (list t0 t1 (pbr:val 'pfree edge) (pbr:val 'qfree edge))
    (list t1 t0 (pbr:val 'qfree edge) (pbr:val 'pfree edge))
  )
)

; A gap from a to b must not reach a polyline corner
(defun pbr:fits (range a b)
  (and (or (caddr range) (> a (+ (car range) 1e-8)))
       (or (cadddr range) (< b (- (cadr range) 1e-8)))
  )
)

; Remove the portion of an edge between stations a and b with the BREAK command
(defun pbr:break (edge range org u a b / p t0)
  (setq a  (max a (car range)) ; Limit the gap to the edge itself
        b  (min b (cadr range))
        p  (pbr:val 'p edge)
        t0 (pbr:station p org u)
  )
  (if (> b (+ a 1e-8)) ; Nothing to do when the gap misses this edge
    (command "_.BREAK"
             (list (pbr:val 'ent edge) (pbr:val 'pick edge))
             "_F" ; Specify both break points explicitly
             "_non" (trans (pbr:add p (pbr:mul u (- a t0))) 0 1) ; _non disables object snaps
             "_non" (trans (pbr:add p (pbr:mul u (- b t0))) 0 1)
    )
  )
)

; Draw an S shaped break symbol from p1 to p2, with its first half forming a closed lobe.
; out is the unit vector pointing away from the pipe segment that remains.
(defun pbr:symbol (p1 p2 out data / m w k) 
  (setq m (pbr:mul (pbr:add p1 p2) 0.5) ; midpoint of the symbol's baseline
        w (pbr:unit (pbr:sub p2 p1)) ; direction of the symbol's baseline
         ; The 2D cross-product sign selects the bulge direction facing outward
        k (if (> (- (* (cadr w) (car out)) (* (car w) (cadr out))) 0.0) 
            pbr:bulge
            (- pbr:bulge)
          )
  )
  (entmake 
    (append 
      '((0 . "LWPOLYLINE") (100 . "AcDbEntity"))
      ; Copy display and layer properties from the first pipe LINE
      (vl-remove-if-not '(lambda (g) (member (car g) '(8 62 67 370 410 420 430 440))) data)
      (list '(100 . "AcDbPolyline") 
            '(90 . 4) ; Number of vertices in the lightweight polyline
            '(70 . 0) ; Keep the polyline open
            (cons 38 (caddr p1)) ; Apply the shared Z elevation to its 2D vertices

            ; Vertex order and bulge values form the S profile (m -> p1 -> m -> p2); the first half forms a closed lobe
            (list 10 (car m) (cadr m))
            (cons 42 (- k))
            (list 10 (car p1) (cadr p1))
            (cons 42 (- k))
            (list 10 (car m) (cadr m))
            (cons 42 k)
            (list 10 (car p2) (cadr p2))
            '(42 . 0.0)
      )
    )
  )
)

; Remove the highlight; marked belongs to the calling command
(defun pbr:unmark ()
  (foreach ent marked (redraw ent 4))
  (setq marked nil)
)

; Suppress command echo and group the following edits into one undo operation
(defun pbr:begin ()
  (setq echo (getvar 'cmdecho)) ; Save the current CMDECHO value
  (setvar 'cmdecho 0) ; Suppress command echo
  (command "_.UNDO" "_Begin") ; Start an undo group
  (setq undo T) ; Flag that an undo group is open
)

; Close the undo group and restore CMDECHO; echo and undo belong to the calling command
(defun pbr:end ()
  (if undo (command-s "_.UNDO" "_End")) ; Close the undo group if it was opened
  (if echo (setvar 'cmdecho echo)) ; Restore the previous CMDECHO value if it was saved
  (setq undo nil
        echo nil
  )
)

; Error and Esc handler shared by both commands
(defun pbr:error (msg)
  (pbr:end)
  (pbr:unmark)
  ; Display the error message unless it was a break, cancel or exit
  (if (and msg (not (wcmatch (strcase msg) "*BREAK*,*CANCEL*,*EXIT*")))
    (princ (strcat "\nError: " msg))
  )
  (princ)
)

; Main command: break two parallel pipe lines and draw break symbols
(defun c:PIPEBREAK (/ *error* echo undo marked sel e1 e2 u org offs width pt s a b r1 r2 lo hi
                    cut1 cut2 q
                   )
  (setq *error* pbr:error)

  ; Prompt the user to select two pipe lines and compute the pipe geometry
  (if (setq sel (pbr:select "\nSelect first pipe line at break point: "))
    (progn
      (mapcar 'set '(e1 e2 u org offs width) sel)
      ; A second point sets the other end of the gap; Enter uses the centered default gap
      (setq pt (getpoint (trans org 0 1) "\nSpecify second break point <default gap>: "))
      (if pt ; If the user specified a second point, use its station to set the gap width
        (setq s (pbr:station (trans pt 1 0) org u) ; Signed station of the second break point
              a (min 0.0 s)
              b (max 0.0 s)
        )
        (setq b (* 0.5 pbr:gap width) ; Default gap is a ratio of the distance between the two lines
              a (- b)
        )
      )

      ; Find the station range shared by both selected edges
      (setq r1   (pbr:range e1 org u)
            r2   (pbr:range e2 org u)
            lo   (max (car r1) (car r2))
            hi   (min (cadr r1) (cadr r2))
            ; A cut inside the shared range leaves an exposed end for a break symbol
            cut1 (< lo a hi) ; Station a is inside the shared range
            cut2 (< lo b hi) ; Station b is inside the shared range
      )

      (cond
        ((< (- b a) 1e-8) (princ "\nBreak points coincide."))
        ((not (or cut1 cut2)) (princ "\nBreak points are outside the pipe."))
        ((not (and (pbr:fits r1 a b) (pbr:fits r2 a b)))
         (princ "\nThe gap cannot cross a polyline corner.")
        )
        (T
         (pbr:begin)
         (pbr:break e1 r1 org u a b) ; Break the first pipe line and retain any outer pieces
         (pbr:break e2 r2 org u a b) ; Break the second pipe line and retain any outer pieces
         (if cut1
           (progn
             ; Locate the first gap boundary and draw its symbol across the pipe width
             (setq q (pbr:add org (pbr:mul u a)))
             (pbr:symbol q (pbr:add q offs) u (pbr:val 'data e1))
           )
         )
         (if cut2
           (progn
             ; Locate the second gap boundary and draw its symbol across the pipe width
             (setq q (pbr:add org (pbr:mul u b)))
             ; Reversing the endpoints and direction rotates the second symbol by 180 degrees
             (pbr:symbol (pbr:add q offs) q (pbr:mul u -1.0) (pbr:val 'data e1))
           )
         )
         (pbr:end)
        )
      )
    )
  )
  (pbr:unmark)
  (princ)
)

; Command: draw a break symbol on one existing pipe end without changing the lines
(defun c:PIPEEND (/ *error* echo undo marked sel e1 e2 u org offs width r1 r2 high s q tol)
  (setq *error* pbr:error)

  (if (setq sel (pbr:select "\nSelect first pipe line near the end: "))
    (progn
      (mapcar 'set '(e1 e2 u org offs width) sel)
      (setq r1   (pbr:range e1 org u)
            r2   (pbr:range e2 org u)
            ; The pick point is station 0, so this finds the end nearest to the pick
            high (< (+ (car r1) (cadr r1)) 0.0)
            s    (if high (cadr r1) (car r1))
            tol  (* width 1e-4) ; Allowed misalignment between the two pipe ends
      )
      (cond
        ((not (if high
                (and (cadddr r1) (cadddr r2))
                (and (caddr r1) (caddr r2))
              )
         )
         (princ "\nA polyline corner is not a pipe end.")
        )
        ((not (equal s (if high (cadr r2) (car r2)) tol))
         (princ "\nPipe ends are not aligned.")
        )
        (T
         (setq q (pbr:add org (pbr:mul u s)))
         (pbr:begin)
         ; The closed half is always on the first selected line, the symbol faces outward
         (pbr:symbol q (pbr:add q offs) (if high u (pbr:mul u -1.0)) (pbr:val 'data e1))
         (pbr:end)
        )
      )
    )
  )
  (pbr:unmark)
  (princ)
)

(defun c:PBR () (c:PIPEBREAK)) ; Short command alias for PIPEBREAK
(defun c:PBE () (c:PIPEEND)) ; Short command alias for PIPEEND

(princ "\nPIPEBREAK.LSP loaded. v1.0 :: 2027.01.01")
(princ "\nMesut Akcan - makcan@gmail.com")
(princ "\nhttps://github.com/mesutakcan/PIPEBREAK-AutoLISP")
(princ "\nType PIPEBREAK (PBR) or PIPEEND (PBE) to run.")
(princ)
