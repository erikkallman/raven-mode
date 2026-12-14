;;; raven-mode.el --- A raven shows buffer position in the mode line -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Erik Källman

;; Author: Erik Källman <erik.kallman@gmail.com>
;; Maintainer: Erik Källman <erik.kallman@gmail.com>
;; Assisted-by: Claude:claude-opus-5-5
;; URL: https://github.com/erikkallman/raven-mode
;; Version: 2.1
;; Package-Requires: ((emacs "29.1"))
;; Keywords: convenience, mode-line
;; SPDX-License-Identifier: Apache-2.0

;; This file is not part of GNU Emacs.

;; Licensed under the Apache License, Version 2.0 (the "License");
;; you may not use this file except in compliance with the License.
;; You may obtain a copy of the License at
;;
;;     https://www.apache.org/licenses/LICENSE-2.0
;;
;; Unless required by applicable law or agreed to in writing, software
;; distributed under the License is distributed on an "AS IS" BASIS,
;; WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
;; See the License for the specific language governing permissions and
;; limitations under the License.

;;; Commentary:

;; A raven flies across a landscape in the mode line to show where point
;; is in the buffer.  Behind it the mountains, forest and lake lie in the
;; last light of dusk; ahead of it the same land waits in the night, under
;; stars and a moon.  Inspired by nyan-mode, written fresh for Emacs 29
;; and later.
;;
;; The raven reacts to what you do:
;;
;;   perched    on a branch, at the very start or end of the buffer
;;   flapping   one wingbeat per command that moves point
;;   gliding    wings spread, once point has been still for a moment
;;   asleep     head tucked, after `raven-sleep-delay' idle seconds
;;   cawing     beak open, for a moment after you save
;;
;; While the buffer has unsaved changes the raven carries a gold trinket
;; in its beak.  It lets go when you save.
;;
;; Click anywhere on the bar to jump to that part of the buffer.
;;
;; The bar is a picture 22 pixels high and, by default, 256 pixels wide.
;; Where the mode line text is less than 22 pixels high, the mode line
;; grows to fit the bar.  A 24 pixel mode line becomes 30 pixels.
;;
;; Frames that cannot show XPM images, such as a terminal, get a line of
;; text instead, with a few characters for the raven.
;;
;; The mode takes the place of the scroll percentage in
;; `mode-line-position'.  A custom mode line can show the bar with
;; (:eval (raven-create)).
;;
;; Usage: (raven-mode 1)

;;; Code:

(require 'cl-lib)
(require 'seq)

(defgroup raven nil
  "A raven shows buffer position in the mode line."
  :group 'mode-line
  :prefix "raven-")

(defcustom raven-bar-length 32
  "Length of the bar in units.  Each unit is 8 pixels wide."
  :type 'integer)

(defcustom raven-minimum-window-width 64
  "Windows narrower than this many columns show no raven."
  :type 'integer)

(defcustom raven-glide-delay 0.5
  "Seconds of stillness before the raven stops flapping and glides."
  :type 'number)

(defcustom raven-sleep-delay 60
  "Idle seconds before the raven falls asleep."
  :type 'number)

(defcustom raven-caw-duration 1.5
  "Seconds the raven caws after a save."
  :type 'number)

(defconst raven--size 4
  "Width of the raven in units of 8 pixels.")

(defconst raven--height 22
  "Height of the bar in pixels.")

;;; Sprites

(defconst raven--palette
  '((?. . "None")                       ; see-through: the landscape shows
    (?K . "#0d0f14")                    ; raven black
    (?W . "#e6e9f0")                    ; eye glint
    (?T . "#5c4433")                    ; branch
    (?Z . "#eef0f6")                    ; sleep z and caw lines
    (?Y . "#f2c94c"))                   ; gold trinket
  "Raven pixel characters and their XPM colors.")

(defconst raven--sprites
  '((perched
     "................................"
     "..............KKKKK............."
     ".............KKKKKKKK..........."
     "............KKKWKKKKKKK........."
     "............KKKKKKKKKKKKKKK....."
     "............KKKKKKKKKKKKK......."
     "............KKKKKKKK............"
     "...........KKKKKKK.............."
     "..........KKKKKKKKK............."
     ".........KKKKKKKKKKK............"
     "........KKKKKKKKKKKK............"
     ".......KKKKKKKKKKKKK............"
     "......KKKKKKKKKKKKK............."
     ".....KKKKKKKKKKKKK.............."
     "....KKKKKKKKKKKKK..............."
     "...KKKKKKKKKKKK................."
     "..KKKKK....K...K................"
     ".KKKK......K...K................"
     "KKK.......KK..KK................"
     "..TTTTTTTTTTTTTTTTTTTTTTTTTT...."
     "................................"
     "................................")
    (flap-up
     ".....K..K......................."
     ".....K.KK......................."
     "......KKK.K....................."
     "......KKKKK....................."
     ".......KKKKK...................."
     "........KKKKK..................."
     ".........KKKKKK................."
     "..........KKKKKK................"
     "...........KKKKKKK.............."
     "............KKKKKKK............."
     "..........KKKKKKKKKKKKK........."
     "KK....KKKKKKKKKKKKKWKKKKK......."
     "KKKKKKKKKKKKKKKKKKKKKKKKKKKKK..."
     ".KKKKKKKKKKKKKKKKKKKKKKKKKK....."
     "..KKKKKKKKKKKKKKKKKKKKK........."
     "....KKKKKKKKKKKKKKKKK..........."
     "........KKKKKKKKKKK............."
     "................................"
     "................................"
     "................................"
     "................................"
     "................................")
    (flap-down
     "................................"
     "................................"
     "................................"
     "................................"
     "................................"
     "................................"
     "................................"
     "................................"
     "................................"
     "................................"
     "..............KKKKKKKKK........."
     "KK....KKKKKKKKKKKKKWKKKKK......."
     "KKKKKKKKKKKKKKKKKKKKKKKKKKKKK..."
     ".KKKKKKKKKKKKKKKKKKKKKKKKKK....."
     "..KKKKKKKKKKKKKKKKKKKKK........."
     "....KKKKKKKKKKKKKKKKK..........."
     "........KKKKKKKKKKK............."
     "..........KKKKKK................"
     ".........KKKKK.................."
     "........KKKK...................."
     ".......KKKK....................."
     ".......KKK......................")
    (glide
     "................................"
     "................................"
     "................................"
     "................................"
     "K..............................."
     "K.K.K..........................."
     "KKKKKKK........................."
     ".KKKKKKKKKK....................."
     "...KKKKKKKKKKKKKK..............."
     "......KKKKKKKKKKKKKKKK.........."
     ".......KKKKKKKKKKKKKKKKK........"
     "KK....KKKKKKKKKKKKKWKKKKK......."
     "KKKKKKKKKKKKKKKKKKKKKKKKKKKKK..."
     ".KKKKKKKKKKKKKKKKKKKKKKKKKK....."
     "..KKKKKKKKKKKKKKKKKKKKK........."
     "....KKKKKKKKKKKKKKKKK..........."
     "........KKKKKKKKKKK............."
     "................................"
     "................................"
     "................................"
     "................................"
     "................................")
    (sleep
     ".......................ZZZZ....."
     "..........................Z....."
     ".........................Z......"
     "........................Z......."
     ".......................ZZZZ....."
     "....................ZZZ........."
     "......................Z........."
     ".....................Z.........."
     "....................ZZZ........."
     "................................"
     ".............KKKKKK............."
     "...........KKKKKKKKKK..........."
     "..........KKKKKKKKKKKKK........."
     ".........KKKKKKKKKKKKKKK........"
     "........KKKKKKKKKKKKKKKK........"
     ".......KKKKKKKKKKKKKKKK........."
     ".....KKKKKKKKKKKKKKKKK.........."
     "...KKKK.......K...K............."
     ".KKKK.........K...K............."
     "..TTTTTTTTTTTTTTTTTTTTTTTTTT...."
     "................................"
     "................................")
    (caw
     "............................Z..."
     "..............KKKKK........Z...."
     ".............KKKKKKKKKKK........"
     "............KKKWKKKKKKKKK......."
     "............KKKKK..........ZZZ.."
     "............KKKKKKKKKKKK........"
     "............KKKKKKKK.......Z...."
     "...........KKKKKKK..........Z..."
     "..........KKKKKKKKK............."
     ".........KKKKKKKKKKK............"
     "........KKKKKKKKKKKK............"
     ".......KKKKKKKKKKKKK............"
     "......KKKKKKKKKKKKK............."
     ".....KKKKKKKKKKKKK.............."
     "....KKKKKKKKKKKKK..............."
     "...KKKKKKKKKKKK................."
     "..KKKKK....K...K................"
     ".KKKK......K...K................"
     "KKK.......KK..KK................"
     "..TTTTTTTTTTTTTTTTTTTTTTTTTT...."
     "................................"
     "................................"))
  "Raven pixel grids, one character per pixel, keyed by state.")

(defconst raven--states '(perched flap-up flap-down glide sleep caw)
  "Sprite names that show the raven itself.")

(defconst raven--trinket-cells
  '((perched (5 . 26) (5 . 27) (6 . 26) (6 . 27))
    (flap-up (13 . 27) (13 . 28) (14 . 27) (14 . 28))
    (flap-down (13 . 27) (13 . 28) (14 . 27) (14 . 28))
    (glide (13 . 27) (13 . 28) (14 . 27) (14 . 28))
    (sleep (18 . 22) (18 . 23)))
  "Pixels, as (ROW . COLUMN), where each state holds its trinket.
A sleeping raven keeps it on the branch.  A cawing raven has dropped it.")

(defconst raven--text
  '((perched . "_v>_") (flap-up . "^v>-") (flap-down . "vv>-")
    (glide . "-v>-") (sleep . "zZz-") (caw . "CAW!"))
  "Text shown in place of the raven on displays without images.
Each is `raven--size' characters, one per unit of the bar.")

(defconst raven--help
  '((perched . "The raven rests on its branch.")
    (flap-up . "The raven flies.")
    (flap-down . "The raven flies.")
    (glide . "The raven glides.")
    (sleep . "The raven sleeps.")
    (caw . "Caw!"))
  "Tooltip text for each state.")

(defun raven--sprite (name)
  "Return the pixel rows of the sprite called NAME."
  (or (alist-get name raven--sprites)
      (error "No raven sprite called %s" name)))

(defun raven--pixels (state trinket &optional heading)
  "Return the pixel rows for STATE, with a gold trinket if TRINKET.
HEADING is `right' (the default) or `left'.  The sprites face right;
a raven heading left is the same sprite, mirrored."
  (let ((rows (mapcar #'copy-sequence (raven--sprite state))))
    (when trinket
      (dolist (cell (alist-get state raven--trinket-cells))
        (aset (nth (car cell) rows) (cdr cell) ?Y)))
    (if (eq heading 'left)
        (mapcar #'reverse rows)
      rows)))

(defun raven--text-for (state heading)
  "Return the text stand-in for STATE, pointing the way of HEADING.
Only the texts with a beak (a `>') turn around."
  (let ((text (alist-get state raven--text)))
    (if (and (eq heading 'left) (string-search ">" text))
        (string-replace ">" "<" (reverse text))
      text)))

(defun raven--xpm (rows palette)
  "Return XPM image data for pixel ROWS, colored from PALETTE.
Only colors that appear in ROWS go into the image."
  (let* ((used (delete-dups (apply #'append (mapcar #'string-to-list rows))))
         (colors (seq-filter (lambda (entry) (memq (car entry) used)) palette)))
    (concat "/* XPM */\nstatic char *raven[] = {\n"
            (format "\"%d %d %d 1\",\n"
                    (length (car rows)) (length rows) (length colors))
            (mapconcat (lambda (entry)
                         (format "\"%c c %s\",\n" (car entry) (cdr entry)))
                       colors "")
            (mapconcat (lambda (row) (format "\"%s\"" row)) rows ",\n")
            "};\n")))

;;; Landscape

(defconst raven--scenery
  '(;; Sky, top to bottom.  Stars (upper case) only show at night.
    (?a "#3d4b7d" ?0 "#0b1026") (?b "#5b5a8e" ?1 "#0f1634")
    (?c "#82699a" ?2 "#141d42") (?d "#ae7896" ?3 "#19244d")
    (?e "#d68e8a" ?4 "#1f2b56") (?f "#f0ad84" ?5 "#26335e")
    (?A "#3d4b7d" ?6 "#c9d1ea") (?B "#5b5a8e" ?7 "#c9d1ea")
    (?C "#82699a" ?8 "#8d97b5") (?D "#ae7896" ?9 "#59627f")
    (?E "#d68e8a" ?! "#59627f") (?F "#f0ad84" ?@ "#59627f")
    (?S "#ffe3a3" ?$ "#e6e9f0")         ; sun by dusk, moon by night
    (?G "#f6c695" ?% "#2c3966")         ; glow around the sun
    (?m "#5f5288" ?& "#1d2549")         ; far mountains
    (?n "#e9c6cf" ?\( "#56658f")        ; snow
    (?p "#463a6c" ?\) "#161d3d")        ; near mountains
    (?h "#342b55" ?* "#10152f")         ; hills
    (?t "#221c38" ?+ "#0b0f22")         ; spruce
    (?w "#8f6f93" ?- "#1c2550")         ; lake, mirroring sky
    (?v "#5c4f7a" ?= "#141b3b")         ; lake, mirroring mountains
    (?u "#2f2a47" ?\; "#0b0f24")        ; lake, mirroring the shore
    (?s "#d9998a" ?: "#3a4675")         ; ripples
    (?q "#ffe3a3" ?? "#c9d1ea"))        ; sun or moon on the water
  "Landscape characters, as (CHAR DUSK-COLOR NIGHT-CHAR NIGHT-COLOR).
The generator draws in CHAR.  Columns ahead of the raven switch to
NIGHT-CHAR.")

(defconst raven--night-map
  (let ((map (make-vector 128 nil)))
    (dolist (entry raven--scenery)
      (aset map (nth 0 entry) (nth 2 entry)))
    map)
  "Vector from a dusk character to its night character.")

(defun raven--colors ()
  "Return the XPM palette for a whole bar: raven, dusk and night."
  (append raven--palette
          (mapcar (lambda (e) (cons (nth 0 e) (nth 1 e))) raven--scenery)
          (mapcar (lambda (e) (cons (nth 2 e) (nth 3 e))) raven--scenery)))

(defun raven--hash (x seed)
  "Return a fixed, random-looking number from 0 to 65535 for X and SEED."
  (let* ((v (logand (+ (* x 374761393) (* seed 668265263)) #xFFFFFFFF))
         (v (logand (* (logxor v (ash v -13)) 1274126177) #xFFFFFFFF)))
    (logand (logxor v (ash v -16)) #xFFFF)))

(defun raven--noise (x step seed)
  "Return smooth noise at X, from 0 to 65535.
Straight lines join hashed values STEP pixels apart.  SEED picks the
pattern."
  (let ((i (floor x step))
        (f (mod x step)))
    (/ (+ (* (raven--hash i seed) (- step f))
          (* (raven--hash (1+ i) seed) f))
       step)))

(defun raven--ridge (width seed gap low high)
  "Return a vector of mountain heights for WIDTH columns.
Peaks stand GAP to 2*GAP pixels apart and LOW to HIGH pixels tall.
The slopes fall one pixel per column.  SEED picks the range."
  (let ((peaks nil)
        (x (- gap)))
    (while (< x (+ width gap))
      (push (cons x (+ low (% (raven--hash x seed) (1+ (- high low))))) peaks)
      (setq x (+ x gap (% (raven--hash x (1+ seed)) gap))))
    (let ((heights (make-vector width 0)))
      (dotimes (col width)
        (dolist (peak peaks)
          (aset heights col (max (aref heights col)
                                 (- (cdr peak) (abs (- col (car peak))))))))
      heights)))

(defun raven--generate-landscape (width)
  "Return the landscape as `raven--height' rows of WIDTH characters."
  (let* ((height raven--height)
         (shore (- height 3))           ; first row of the lake
         (low 3)
         (high 13)
         (grid (make-vector height nil)))
    (dotimes (r height)
      (aset grid r (make-string width ?a)))
    ;; Sky in six bands, dithered where one band meets the next, with
    ;; stars in the upper part.
    (dotimes (r shore)
      (let ((band (/ (* r 6) shore))
            (dither (< (* 3 (% (* r 6) shore)) shore))
            (row (aref grid r)))
        (dotimes (x width)
          (let ((b (if (and (> band 0) dither (= (% (+ x r) 2) 0))
                       (1- band)
                     band))
                (star (and (< r (/ (* shore 6) 10))
                           (= (% (raven--hash (+ (* x 131) r) 7) 41) 0))))
            (aset row x (aref (if star "ABCDEF" "abcdef") b))))))
    ;; The sun, low over the mountains, with a ring of glow.
    (let* ((sx (/ (* width 62) 100))
           (radius 4)
           (sy (+ (- shore high) radius)))
      (dotimes (r shore)
        (let ((row (aref grid r)))
          (dotimes (x width)
            (let ((d2 (+ (* (- x sx) (- x sx)) (* (- r sy) (- r sy)))))
              (cond ((<= d2 (+ (* radius radius) radius))
                     (aset row x ?S))
                    ((and (<= d2 (* (+ radius 2) (+ radius 2)))
                          (seq-contains-p "abcdefABCDEF" (aref row x)))
                     (aset row x ?G))))))))
    ;; Far mountains, with snow on the tall peaks.
    (let ((far (raven--ridge width 1 22 (- high 4) high)))
      (dotimes (x width)
        (let ((top (- shore (aref far x))))
          (cl-loop for r from (max top 0) below shore
                   do (aset (aref grid r) x ?m))
          (when (>= (aref far x) (- high 3))
            (cl-loop for r from top
                     below (min (+ top 3 (% (raven--hash x 11) 2)) shore)
                     do (aset (aref grid r) x ?n))))))
    ;; Near mountains, darker.
    (let ((near (raven--ridge width 21 10 low (- high 6))))
      (dotimes (x width)
        (cl-loop for r from (max (- shore (aref near x)) 0) below shore
                 do (aset (aref grid r) x ?p))))
    ;; Hills along the shore, with patches of spruce forest.
    (let ((hills (make-vector width 0))
          (x 0))
      (dotimes (col width)
        (aset hills col (+ 1 (/ (* (raven--noise col 9 3) 2) 65536)))
        (cl-loop for r from (- shore (aref hills col)) below shore
                 do (aset (aref grid r) col ?h)))
      (while (< x width)
        (if (and (> (raven--noise x 24 6) 26000)
                 (/= (% (raven--hash x 4) 3) 0))
            (let ((tall (+ 2 (% (raven--hash x 5) 5)))
                  (base (- shore (aref hills x))))
              (dotimes (k tall)
                (let ((r (+ (- base tall) k))
                      (half (min (/ k 2) 2)))
                  (cl-loop for dx from (- half) to half
                           when (and (< -1 (+ x dx) width) (>= r 0))
                           do (aset (aref grid r) (+ x dx) ?t))))
              (setq x (+ x 3 (% (raven--hash x 9) 2))))
          (setq x (+ x 2)))))
    ;; The lake mirrors the rows above the shore, with a few ripples.
    (cl-loop for r from shore below height
             do (let ((row (aref grid r))
                      (above (aref grid (- (* 2 shore) r 1))))
                  (dotimes (x width)
                    (let* ((c (aref above x))
                           (water (cond ((memq c '(?S ?G)) ?q)
                                        ((seq-contains-p "abcdefABCDEF" c) ?w)
                                        ((memq c '(?m ?n ?p)) ?v)
                                        (t ?u))))
                      (when (and (/= water ?q)
                                 (= (% (raven--hash (+ (/ x 3) (* r 97)) 8) 11)
                                    0))
                        (setq water ?s))
                      (aset row x water)))))
    (append grid nil)))

(defvar raven--landscape-cache nil
  "Alist from a width to its landscape rows.")

(defun raven--landscape (width)
  "Return the landscape for a bar WIDTH pixels wide, building it once."
  (or (cdr (assq width raven--landscape-cache))
      (let ((land (raven--generate-landscape width)))
        (push (cons width land) raven--landscape-cache)
        land)))

(defconst raven--dither [[0 2] [3 1]]
  "Ordered dither that blends dusk into night over four columns.")

(defun raven--dusk-p (x row edge)
  "Return non-nil when pixel X of ROW is in the dusk part of the bar.
EDGE is the first column after the raven.  Everything before it is
dusk.  The next four columns fade into night."
  (let ((j (- x edge)))
    (or (< j 0)
        (and (< j 4)
             (< (aref (aref raven--dither (% row 2)) (% x 2)) (- 3 j))))))

(defun raven--scene (trail state trinket &optional heading)
  "Return the pixel rows of the whole bar.
TRAIL is the number of units behind the raven.  STATE picks the raven
sprite, TRINKET adds the gold trinket, and HEADING turns the raven
`left' or `right'.  The landscape is the same either way."
  (let* ((width (* 8 raven-bar-length))
         (start (* 8 trail))
         (sprite (raven--pixels state trinket heading))
         (edge (+ start (length (car sprite))))
         (r 0)
         (rows nil))
    (dolist (land (raven--landscape width))
      (let ((row (copy-sequence land))
            (bird (nth r sprite)))
        (dotimes (x width)
          (let ((pixel (and (<= start x) (< x edge) (aref bird (- x start)))))
            (cond ((and pixel (/= pixel ?.))
                   (aset row x pixel))
                  ((not (raven--dusk-p x r edge))
                   (aset row x (aref raven--night-map (aref row x)))))))
        (push row rows))
      (setq r (1+ r)))
    (nreverse rows)))

;;; Images

(defvar raven--image-cache (make-hash-table :test #'equal)
  "Table from (BAR-LENGTH TRAIL STATE TRINKET HEADING) to a bar image.")

(defun raven--images-p ()
  "Return non-nil when this frame can show XPM images."
  (and (display-graphic-p) (image-type-available-p 'xpm)))

(defun raven--bar-image (trail state trinket &optional heading)
  "Return the image of the whole bar, or nil when images cannot be shown.
TRAIL, STATE, TRINKET and HEADING are as for `raven--scene'.

The image has `:scale' 1.  Otherwise `image-scaling-factor' would
scale it up when the font is wider than 10 pixels: the pixel art
would blur and the click offsets would no longer match the bar."
  (when (raven--images-p)
    (let ((key (list raven-bar-length trail state (and trinket t) heading)))
      (or (gethash key raven--image-cache)
          (puthash key
                   (create-image (raven--xpm (raven--scene trail state trinket
                                                           heading)
                                             (raven--colors))
                                 'xpm t :ascent 'center :scale 1)
                   raven--image-cache)))))

;;; Position

(defun raven--fraction ()
  "Return how far point is through the buffer, from 0.0 to 1.0."
  (let ((size (- (point-max) (point-min))))
    (if (zerop size)
        0.0
      (/ (float (- (point) (point-min))) size))))

(defun raven--trail-count ()
  "Return how many units of the bar sit behind the raven."
  (round (* (raven--fraction) (- raven-bar-length raven--size))))

(defun raven--goto-fraction (fraction)
  "Move point FRACTION of the way through the buffer."
  (goto-char (+ (point-min)
                (floor (* fraction (- (point-max) (point-min)))))))

;;; State

(defvar raven--last-place nil
  "The (WINDOW . POINT) seen after the last command.")

(defvar raven--last-move-time 0.0
  "The `float-time' when point last moved.")

(defvar raven--flap-count 0
  "Number of moves so far.  Its parity picks the wing frame.")

(defvar raven--caw-buffer nil
  "The buffer saved most recently.")

(defvar raven--caw-until 0.0
  "The `float-time' when the current caw ends.")

(defun raven--choose-state (fraction moving idle cawing flaps)
  "Return the raven state.
FRACTION is how far point is through the buffer.  MOVING is non-nil
while point is moving.  IDLE is the idle time in seconds.  CAWING is
non-nil just after a save.  FLAPS is the move count."
  (cond (cawing 'caw)
        ((>= idle raven-sleep-delay) 'sleep)
        ((or (<= fraction 0.0) (>= fraction 1.0)) 'perched)
        (moving (if (cl-oddp flaps) 'flap-up 'flap-down))
        (t 'glide)))

(defun raven--idle-seconds ()
  "Return how long Emacs has been idle, in seconds."
  (let ((idle (current-idle-time)))
    (if idle (float-time idle) 0.0)))

(defun raven--current-state ()
  "Return the raven state for the window whose mode line is drawn."
  (raven--choose-state
   (raven--fraction)
   (and (mode-line-window-selected-p)
        (< (- (float-time) raven--last-move-time) raven-glide-delay))
   (raven--idle-seconds)
   (and (eq (current-buffer) raven--caw-buffer)
        (< (float-time) raven--caw-until))
   raven--flap-count))

(defun raven--heading-after (old new heading)
  "Return the raven's heading after a move of point from OLD to NEW.
Moving down the buffer heads `right', moving up heads `left'.
Without a move the raven keeps HEADING."
  (cond ((> new old) 'right)
        ((< new old) 'left)
        (t heading)))

(defun raven--heading ()
  "Return the heading of the raven in the window whose mode line is drawn."
  (or (window-parameter nil 'raven-heading) 'right))

(defun raven--trinket-p ()
  "Return non-nil when the raven should carry a trinket."
  (and buffer-file-name (buffer-modified-p)))

(defun raven--note-command ()
  "Count a wingbeat when the last command moved point.
A move within the same window also sets which way the raven heads."
  (let* ((window (selected-window))
         (place (cons window (point))))
    (unless (equal place raven--last-place)
      (when (eq window (car raven--last-place))
        (set-window-parameter window 'raven-heading
                              (raven--heading-after (cdr raven--last-place)
                                                    (point)
                                                    (raven--heading))))
      (setq raven--last-place place
            raven--last-move-time (float-time)
            raven--flap-count (1+ raven--flap-count)))))

(defun raven--note-save ()
  "Start a caw for the buffer just saved."
  (setq raven--caw-buffer (current-buffer)
        raven--caw-until (+ (float-time) raven-caw-duration))
  (run-at-time (+ raven-caw-duration 0.1) nil #'force-mode-line-update t))

;;; Mode line

(defun raven--x-fraction (x width)
  "Return X as a fraction of WIDTH, kept between 0.0 and 1.0.
The last of WIDTH positions counts as 1.0, so it reaches the end."
  (min 1.0 (max 0.0 (/ (float x) (max 1 (1- width))))))

(defun raven--click-fraction (posn)
  "Return the buffer fraction for a click at POSN on the bar."
  (if (posn-image posn)
      (raven--x-fraction (car (posn-object-x-y posn)) (* 8 raven-bar-length))
    (raven--x-fraction (or (cdr (posn-string posn)) 0) raven-bar-length)))

(defun raven--jump (event)
  "Jump to the part of the buffer under the mouse EVENT."
  (interactive "e")
  (let ((posn (event-start event)))
    (with-selected-window (posn-window posn)
      (raven--goto-fraction (raven--click-fraction posn)))))

(defvar raven--click-map
  (let ((map (make-sparse-keymap)))
    (define-key map [mode-line down-mouse-1] #'raven--jump)
    map)
  "Keymap for the bar: a click jumps to that part of the buffer.")

(defun raven-create ()
  "Return the raven bar for the current mode line.
The text has one character per unit.  On a graphic display one image
covers it all: characters that share an `eq' display value show it once."
  (if (< (window-width) raven-minimum-window-width)
      ""
    (let* ((trail (raven--trail-count))
           (state (raven--current-state))
           (heading (raven--heading))
           (night (max 0 (- raven-bar-length trail raven--size))))
      (propertize (concat (make-string trail ?~)
                          (raven--text-for state heading)
                          (make-string night ?-))
                  'display (raven--bar-image trail state (raven--trinket-p)
                                             heading)
                  'local-map raven--click-map
                  'help-echo (concat (alist-get state raven--help)
                                     "\nmouse-1: jump here")))))

;;; Mode

(defvar raven--saved-position nil
  "A list holding the old `mode-line-position', or nil.")

(defvar raven--timers nil
  "Idle timers that redraw the raven when it glides or sleeps.")

(defun raven--redraw ()
  "Redraw every mode line."
  (force-mode-line-update t))

(defun raven--start ()
  "Put the raven in the mode line and start watching."
  (unless raven--saved-position
    (setq raven--saved-position (list (default-value 'mode-line-position))))
  ;; Fresh images and landscape, in case the sprites changed.
  (setq raven--image-cache (make-hash-table :test #'equal)
        raven--landscape-cache nil)
  ;; Replace the first element, the scroll percentage.  Keep line and
  ;; column numbers.
  (setq-default mode-line-position
                (cons '(:eval (raven-create))
                      (cdr (car raven--saved-position))))
  (add-hook 'post-command-hook #'raven--note-command)
  (add-hook 'after-save-hook #'raven--note-save)
  (setq raven--timers
        (list (run-with-idle-timer raven-glide-delay t #'raven--redraw)
              (run-with-idle-timer raven-sleep-delay t #'raven--redraw))))

(defun raven--stop ()
  "Take the raven out of the mode line and stop watching."
  (when raven--saved-position
    (setq-default mode-line-position (car raven--saved-position))
    (setq raven--saved-position nil))
  (remove-hook 'post-command-hook #'raven--note-command)
  (remove-hook 'after-save-hook #'raven--note-save)
  (mapc #'cancel-timer raven--timers)
  (setq raven--timers nil))

;;;###autoload
(define-minor-mode raven-mode
  "Show a raven in the mode line that marks the position in the buffer."
  :global t
  :group 'raven
  (if raven-mode (raven--start) (raven--stop))
  (force-mode-line-update t))

(provide 'raven-mode)

;;; raven-mode.el ends here
