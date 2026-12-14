;;; raven-mode-test.el --- Tests for raven-mode -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Erik Källman
;; SPDX-License-Identifier: Apache-2.0

;;; Commentary:

;; Run from the repository root with:
;;   make test

;;; Code:

(require 'ert)
(require 'raven-mode)

(defmacro raven-test-with-text (size point &rest body)
  "Run BODY in a buffer of SIZE characters with point at POINT."
  (declare (indent 2))
  `(with-temp-buffer
     (insert (make-string ,size ?x))
     (goto-char ,point)
     ,@body))

(defun raven-test-night-chars ()
  "Return the characters the landscape uses at night."
  (mapcar #'caddr raven--scenery))

(defun raven-test-has-any (rows chars)
  "Return non-nil when any of ROWS holds one of CHARS."
  (seq-some (lambda (row) (seq-some (lambda (c) (memq c chars)) row)) rows))

;;; Sprites

(ert-deftest raven-test-sprites-have-even-rows ()
  "Every row of every sprite has the same width as the first row."
  (dolist (entry raven--sprites)
    (let* ((sprite (cdr entry))
           (width (length (car sprite))))
      (dolist (row sprite)
        (should (= (length row) width))))))

(ert-deftest raven-test-sprites-fill-the-height ()
  "Every sprite is as high as the bar, so they line up."
  (dolist (entry raven--sprites)
    (should (= (length (cdr entry)) raven--height))))

(ert-deftest raven-test-raven-sprites-match-size ()
  "Every raven state covers `raven--size' units of 8 pixels."
  (dolist (state raven--states)
    (should (= (length (car (raven--sprite state))) (* 8 raven--size)))))

(ert-deftest raven-test-sprites-use-known-colors ()
  "Every pixel character has a color in `raven--palette'."
  (dolist (entry raven--sprites)
    (dolist (row (cdr entry))
      (dolist (char (string-to-list row))
        (should (assq char raven--palette))))))

(ert-deftest raven-test-text-fits-raven-size ()
  "Each state's text stand-in is as wide as the raven, in units."
  (dolist (state raven--states)
    (should (= (length (alist-get state raven--text)) raven--size))))

;;; Trinket

(ert-deftest raven-test-trinket-adds-gold ()
  "A raven with a trinket has gold pixels."
  (should (seq-some (lambda (row) (seq-contains-p row ?Y))
                    (raven--pixels 'glide t))))

(ert-deftest raven-test-no-trinket-no-gold ()
  "A raven without a trinket has no gold pixels."
  (should-not (seq-some (lambda (row) (seq-contains-p row ?Y))
                        (raven--pixels 'glide nil))))

(ert-deftest raven-test-trinket-leaves-sprite-alone ()
  "Adding a trinket does not change the stored sprite."
  (raven--pixels 'perched t)
  (should-not (seq-some (lambda (row) (seq-contains-p row ?Y))
                        (raven--sprite 'perched))))

(ert-deftest raven-test-trinket-cells-are-empty ()
  "Trinkets go on empty pixels, so they never cover the raven."
  (dolist (entry raven--trinket-cells)
    (let ((sprite (raven--sprite (car entry))))
      (dolist (cell (cdr entry))
        (should (eq (aref (nth (car cell) sprite) (cdr cell)) ?.))))))

;;; States

(ert-deftest raven-test-state-caw-wins ()
  "A fresh save makes the raven caw, even when idle and at the top."
  (should (eq (raven--choose-state 0.0 t 999 t 1) 'caw)))

(ert-deftest raven-test-state-sleep-when-idle ()
  "Long idle time puts the raven to sleep."
  (let ((raven-sleep-delay 60))
    (should (eq (raven--choose-state 0.5 nil 61 nil 1) 'sleep))))

(ert-deftest raven-test-state-perched-at-start ()
  "At the start of the buffer the raven sits on its branch."
  (should (eq (raven--choose-state 0.0 t 0 nil 1) 'perched)))

(ert-deftest raven-test-state-perched-at-end ()
  "At the end of the buffer the raven sits on its branch."
  (should (eq (raven--choose-state 1.0 t 0 nil 1) 'perched)))

(ert-deftest raven-test-state-flaps-when-moving ()
  "Moving point makes the raven flap, alternating wing frames."
  (should (eq (raven--choose-state 0.5 t 0 nil 1) 'flap-up))
  (should (eq (raven--choose-state 0.5 t 0 nil 2) 'flap-down)))

(ert-deftest raven-test-state-glides-when-still ()
  "When point is still, the raven glides."
  (should (eq (raven--choose-state 0.5 nil 2 nil 1) 'glide)))

;;; XPM

(ert-deftest raven-test-xpm-header ()
  "XPM data starts with columns, rows, colors and chars per pixel."
  (let ((xpm (raven--xpm '("ab" "ba" "aa") '((?a . "#000000") (?b . "None")))))
    (should (string-match-p "\"2 3 2 1\"" xpm))))

(ert-deftest raven-test-xpm-skips-unused-colors ()
  "Only colors that appear in the sprite go in the XPM palette."
  (let ((xpm (raven--xpm '("aa") '((?a . "#000000") (?b . "#ffffff")))))
    (should-not (string-match-p "#ffffff" xpm))))

;;; Landscape

(ert-deftest raven-test-landscape-size ()
  "The landscape is as wide as asked and as high as the bar."
  (let ((land (raven--landscape 64)))
    (should (= (length land) raven--height))
    (dolist (row land)
      (should (= (length row) 64)))))

(ert-deftest raven-test-landscape-is-stable ()
  "The same width always gives the same landscape."
  (should (equal (raven--generate-landscape 80)
                 (raven--generate-landscape 80))))

(ert-deftest raven-test-landscape-chars-have-colors ()
  "Every landscape character has a dusk and a night color."
  (dolist (row (raven--landscape 256))
    (dolist (char (string-to-list row))
      (should (assq char raven--scenery)))))

(ert-deftest raven-test-scenery-chars-are-unique ()
  "No character means two things in one image."
  (let ((chars (append (mapcar #'car raven--palette)
                       (mapcar #'car raven--scenery)
                       (raven-test-night-chars))))
    (should (= (length chars) (length (delete-dups (copy-sequence chars)))))))

;;; Scene

(ert-deftest raven-test-scene-width ()
  "The scene is as wide as the whole bar."
  (let ((raven-bar-length 20))
    (should (= (length (car (raven--scene 3 'glide nil))) 160))))

(ert-deftest raven-test-scene-raven-on-dusk ()
  "The raven's own columns are always dusk, so the black bird shows."
  (let* ((raven-bar-length 20)
         (trail 3)
         (start (* 8 trail))
         (rows (mapcar (lambda (row)
                         (substring row start (+ start (* 8 raven--size))))
                       (raven--scene trail 'glide nil))))
    (should-not (raven-test-has-any rows (raven-test-night-chars)))))

(ert-deftest raven-test-scene-night-ahead ()
  "Far ahead of the raven it is night."
  (let ((raven-bar-length 20))
    (dolist (row (raven--scene 0 'perched nil))
      (should (memq (aref row (1- (length row))) (raven-test-night-chars))))))

(ert-deftest raven-test-scene-all-dusk-at-end ()
  "With the raven at the end, the whole scene is dusk."
  (let ((raven-bar-length 20))
    (should-not (raven-test-has-any
                 (raven--scene (- raven-bar-length raven--size) 'perched nil)
                 (raven-test-night-chars)))))

(ert-deftest raven-test-scene-shows-trinket ()
  "The trinket comes through into the scene."
  (let ((raven-bar-length 20))
    (should (raven-test-has-any (raven--scene 3 'glide t) '(?Y)))))

(ert-deftest raven-test-scene-colors-known ()
  "Every character in a scene has a color in the image palette."
  (let ((raven-bar-length 20)
        (colors (raven--colors)))
    (dolist (row (raven--scene 5 'caw t))
      (dolist (char (string-to-list row))
        (should (assq char colors))))))

;;; Trail length

(ert-deftest raven-test-trail-empty-at-start ()
  "At the start of the buffer there is no trail."
  (raven-test-with-text 1000 (point-min)
    (should (= (raven--trail-count) 0))))

(ert-deftest raven-test-trail-full-at-end ()
  "At the end of the buffer the trail fills the bar."
  (raven-test-with-text 1000 (point-max)
    (should (= (raven--trail-count) (- raven-bar-length raven--size)))))

(ert-deftest raven-test-trail-half-in-middle ()
  "In the middle of the buffer the trail fills half the bar."
  (let ((raven-bar-length 24))
    (raven-test-with-text 1000 501
      (should (= (raven--trail-count) 10)))))

(ert-deftest raven-test-trail-empty-buffer ()
  "An empty buffer gives no trail and no error."
  (with-temp-buffer
    (should (= (raven--trail-count) 0))))

;;; Mode line

(ert-deftest raven-test-narrow-window-shows-nothing ()
  "A window narrower than `raven-minimum-window-width' gets an empty string."
  (let ((raven-minimum-window-width 100000))
    (should (equal (raven-create) ""))))

(ert-deftest raven-test-bar-has-bar-length-units ()
  "Trail, raven and night add up to `raven-bar-length' units."
  (let ((raven-minimum-window-width 0)
        (raven-bar-length 20))
    (raven-test-with-text 1000 400
      (should (= (length (raven-create)) 20)))))

;;; Heading

(ert-deftest raven-test-heading-right-when-moving-down ()
  "Moving point further into the buffer turns the raven right."
  (should (eq (raven--heading-after 10 20 'left) 'right)))

(ert-deftest raven-test-heading-left-when-moving-up ()
  "Moving point back toward the start turns the raven left."
  (should (eq (raven--heading-after 20 10 'right) 'left)))

(ert-deftest raven-test-heading-kept-when-still ()
  "Without a move the raven keeps its heading."
  (should (eq (raven--heading-after 10 10 'left) 'left)))

(ert-deftest raven-test-left-sprite-is-mirrored ()
  "A raven heading left is the right-facing sprite, mirrored."
  (should (equal (raven--pixels 'glide t 'left)
                 (mapcar #'reverse (raven--pixels 'glide t 'right)))))

(ert-deftest raven-test-heading-keeps-landscape ()
  "Turning the raven around changes only its own columns."
  (let* ((raven-bar-length 20)
         (start (* 8 3))
         (end (+ start (* 8 raven--size)))
         (outside (lambda (rows)
                    (mapcar (lambda (row)
                              (concat (substring row 0 start) (substring row end)))
                            rows))))
    (should (equal (funcall outside (raven--scene 3 'glide nil 'left))
                   (funcall outside (raven--scene 3 'glide nil 'right))))))

(ert-deftest raven-test-left-text-points-left ()
  "The text stand-in for a left-heading raven points left."
  (should (equal (raven--text-for 'glide 'left) "-<v-")))

(ert-deftest raven-test-note-command-turns-raven-left ()
  "A command that moves point up the buffer turns the raven left."
  (let ((window (selected-window))
        (raven--last-place nil))
    (unwind-protect
        (raven-test-with-text 100 5
          (setq raven--last-place (cons window 50))
          (raven--note-command)
          (should (eq (window-parameter window 'raven-heading) 'left)))
      (set-window-parameter window 'raven-heading nil))))

;;; Other displays

(ert-deftest raven-test-bar-image-not-scaled ()
  "The bar image keeps its own pixel size, whatever the font size.
By default Emacs scales images up when the font is wide.  That would
blur the pixel art and throw clicks off."
  (cl-letf (((symbol-function 'raven--images-p) #'always)
            ((symbol-function 'create-image)
             (lambda (_data _type _data-p &rest props) props)))
    (let ((raven--image-cache (make-hash-table :test #'equal)))
      (should (equal (plist-get (raven--bar-image 0 'glide nil) :scale) 1)))))

(ert-deftest raven-test-scene-is-opaque ()
  "No pixel of the bar is see-through, so it looks the same on any theme."
  (let ((raven-bar-length 20))
    (should-not (raven-test-has-any (raven--scene 5 'caw t) '(?.)))))

(ert-deftest raven-test-no-xpm-no-image ()
  "A graphic frame without XPM support gets no image."
  (cl-letf (((symbol-function 'display-graphic-p) #'always)
            ((symbol-function 'image-type-available-p) #'ignore))
    (should-not (raven--bar-image 0 'glide nil))))

(ert-deftest raven-test-terminal-bar-has-no-image ()
  "On a text terminal the bar carries no image."
  (cl-letf (((symbol-function 'display-graphic-p) #'ignore))
    (let ((raven-minimum-window-width 0))
      (raven-test-with-text 1000 400
        (should-not (get-text-property 0 'display (raven-create)))))))

(ert-deftest raven-test-terminal-bar-shows-raven-text ()
  "On a text terminal the bar holds the raven's text stand-in."
  (cl-letf (((symbol-function 'display-graphic-p) #'ignore))
    (let ((raven-minimum-window-width 0))
      (raven-test-with-text 1000 400
        (let ((bar (raven-create)))
          (should (seq-some (lambda (entry) (string-search (cdr entry) bar))
                            raven--text)))))))

(ert-deftest raven-test-mode-restores-mode-line ()
  "Turning the mode off puts back the old `mode-line-position'."
  (let ((before (default-value 'mode-line-position)))
    (unwind-protect
        (progn
          (raven-mode 1)
          (should-not (equal (default-value 'mode-line-position) before))
          (raven-mode -1)
          (should (equal (default-value 'mode-line-position) before)))
      (raven-mode -1))))

(ert-deftest raven-test-scroll-to-fraction ()
  "Scrolling to a fraction moves point that far into the buffer."
  (raven-test-with-text 1000 (point-min)
    (raven--goto-fraction 0.5)
    (should (= (point) 501))))

(ert-deftest raven-test-click-fraction-left-edge ()
  "A click on the first pixel jumps to the start."
  (should (= (raven--x-fraction 0 256) 0.0)))

(ert-deftest raven-test-click-fraction-right-edge ()
  "A click on the last pixel jumps to the end."
  (should (= (raven--x-fraction 255 256) 1.0)))

(ert-deftest raven-test-click-fraction-clamped ()
  "A click past either edge stays inside the buffer."
  (should (= (raven--x-fraction 900 256) 1.0))
  (should (= (raven--x-fraction -5 256) 0.0)))

(provide 'raven-mode-test)

;;; raven-mode-test.el ends here
