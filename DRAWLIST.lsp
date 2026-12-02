;;; ==========================================================================
;;; DRAWLIST.lsp  -  Drawing List generator
;;; Versi   : 1.1  (2026-11-29)
;;; Command : DRAWLIST
;;; Target  : AutoCAD (Windows) 2015+, AutoCAD LT 2024+, AutoCAD for Mac,
;;;           ZWCAD 2020+, dan CAD lain yang mendukung AutoLISP.
;;;
;;; Membaca atribut blok title block di Model Space dan/atau Layout (lihat
;;; *DL-SOURCE*), lalu menggambar tabel Drawing List di Model Space. Tidak memakai ActiveX (vla-/vlax-),
;;; jadi bisa jalan juga di Mac dan AutoCAD LT.
;;;
;;; Made by @tezaghandur
;;; ==========================================================================


;;; --------------------------------------------------------------------------
;;; PENGATURAN  -  EDIT BAGIAN INI SESUAI STANDAR KANTOR ANDA
;;; --------------------------------------------------------------------------

;; Nama blok title block (boleh blok statis atau dynamic block).
(setq *DL-BLOCK-NAME* "DRAWING INFO")

;; Dari mana title block dibaca (default; tiap user bisa mengganti lewat
;; DRAWLISTSET > Sumber, dan pilihan itu yang didahulukan):
;;   "MODEL"  = hanya Model Space
;;   "LAYOUT" = hanya Layout (paper space)
;;   "ALL"    = Model Space dan semua Layout
;; Kalau nomor gambar (DN) yang sama ditemukan lebih dari sekali, hanya satu yang
;; dipakai (Model Space didahulukan) dan muncul peringatan di command line.
(setq *DL-SOURCE* "ALL")

;; Tag atribut di dalam blok. Boleh lebih dari satu nama: yang pertama
;; ditemukan (dan terisi) yang dipakai. Nama bisa berupa TAG atribut atau
;; PROMPT atribut (teks pertanyaan saat insert blok). Huruf besar/kecil bebas.
(setq *DL-TAG-NUMBER* '("DN" "DRAWING NUMBER" "DRAWING_NUMBER" "DRAWINGNUMBER")) ; nomor gambar (wajib terisi)
(setq *DL-TAG-TITLE*  '("TITLEA" "DRAWING TITLE" "DRAWING_TITLE"))              ; judul gambar
(setq *DL-TAG-SCALE*  '("SCALE" "DRAWING SCALE" "DRAWING_SCALE"))               ; skala gambar

;; Kategori: ("JUDUL SEKSI" "prefix1" "prefix2" ...).
;; Urutan di daftar ini = urutan seksi di tabel.
;; Prefix terpanjang yang cocok yang dipakai.
;; Nomor gambar yang tidak cocok dengan prefix mana pun masuk ke seksi OTHER.
(setq *DL-CATEGORIES*
  '(("ARCHITECTURAL" "A")
    ("INTERIOR"      "ID")))
(setq *DL-OTHER-LABEL* "OTHER")

;; Layer default. Setiap user bisa menggantinya lewat command DRAWLISTSET
;; (tersimpan per user, berlaku untuk semua gambar). Nilai di sini dipakai
;; kalau user belum pernah mengatur, atau setelah Reset.
(setq *DL-DEFAULT-LINE-LAYER* "0")      ; garis tabel (warna putih/7)
(setq *DL-DEFAULT-TEXT-LAYER* "A-DIM")  ; semua teks
(setq *DL-TEXT-LAYER-COLOR* 4)          ; warna layer teks kalau layer belum ada

;; Faktor skala akhir tabel.
;; 52   = tinggi baris 5 x 52 = 260 (untuk gambar dalam mm).
;; 0.052 = tinggi baris 5 x 0.052 = 0.26 (untuk gambar dalam meter).
(setq *DL-SCALE* 52.0)

;; Maksimal baris gambar per tabel (baris judul seksi tidak dihitung).
(setq *DL-MAX-ROWS* 40)

;; Jarak antara tabel 1 dan tabel 2 (satuan tabel, sebelum dikali skala).
(setq *DL-TABLE-GAP* 12.0)

;; Footer di bawah tabel. T = digambar, nil = tidak digambar.
(setq *DL-DRAW-FOOTER* nil)
(setq *DL-FOOTER-TEXT* "Made by @tezaghandur")

;; Tanda tangan di command line setelah DRAWLIST selesai.
(setq *DL-SIGN* "DRAWLIST v1-1 by @tezaghandur")

;; Urutan natural: A-2 sebelum A-10. nil = urutan teks biasa (A-10 sebelum A-2).
(setq *DL-NATURAL-SORT* T)

;; Ukuran tabel (satuan tabel, sebelum dikali skala).
;; Kolom: NO | NUMBER OF SHEET | DRAWING SCALE | DRAWING TITLE | 5 x SHIPPING DATE
(setq *DL-WIDTHS* '(8.0 22.0 18.0 65.0 7.0 7.0 7.0 7.0 7.0))
(setq *DL-TEXT-HEIGHT*    1.8)
(setq *DL-ROW-HEIGHT*     5.0)
(setq *DL-HEADER-HEIGHT*  5.5)
(setq *DL-SECTION-HEIGHT* 5.0)


;;; --------------------------------------------------------------------------
;;; Jangan ubah di bawah ini kecuali Anda paham AutoLISP.
;;; --------------------------------------------------------------------------

(setq *DL-VERSION* "1.1")
(setq *DL-APP* "ARCTIC_DRAWLIST")   ; tag xdata untuk mengenali tabel buatan DRAWLIST
(setq *DL-BASE* '(0.0 0.0 0.0))     ; titik kiri-atas tabel (WCS), diisi saat command jalan
(setq *DL-UNDO-OPEN* nil)
(setq *DL-LINE-LAYER* *DL-DEFAULT-LINE-LAYER*)  ; layer aktif, diisi DL:LoadLayers
(setq *DL-TEXT-LAYER* *DL-DEFAULT-TEXT-LAYER*)


;;; ---------- Utilitas umum ----------

(defun DL:Trim (s)
  (if (= (type s) 'STR) (vl-string-trim " \t\r\n" s) "")
)

(defun DL:EnsureLayer (name color)
  (if (not (tblsearch "LAYER" name))
    (entmake
      (list '(0 . "LAYER")
            '(100 . "AcDbSymbolTableRecord")
            '(100 . "AcDbLayerTableRecord")
            (cons 2 name) '(70 . 0)
            (cons 62 color) '(6 . "Continuous"))))
)

(defun DL:EnsureApp ()
  (if (not (tblsearch "APPID" *DL-APP*))
    (regapp *DL-APP*))
)

;; Undo group, supaya satu kali Ctrl+Z menghapus seluruh hasil DRAWLIST.
(defun DL:StartUndo ()
  ;; UNDOCTL bit 1 = undo aktif, bit 2 = mode "One" (group tidak tersedia).
  (if (= 1 (logand 3 (getvar "UNDOCTL")))
    (progn
      (command "_.UNDO" "_BEGIN")
      (setq *DL-UNDO-OPEN* T)))
)

(defun DL:EndUndo ()
  (if *DL-UNDO-OPEN*
    (progn
      (setq *DL-UNDO-OPEN* nil)
      ;; command-s (AutoCAD 2015+) aman dipakai di dalam *error*.
      ;; CAD yang tidak punya command-s memakai command biasa.
      (if command-s
        (command-s "_.UNDO" "_END")
        (command "_.UNDO" "_END"))))
)

;; Pastikan berada di Model Space (tabel dibuat di Model Space).
(defun DL:GoModel ()
  (if (and (= (getvar "TILEMODE") 0) (= (getvar "CVPORT") 1))
    (progn
      (setvar "TILEMODE" 1)
      (princ "\nSwitched to Model Space.")))
)


;;; ---------- Pembuatan entitas ----------
;;; Semua fungsi gambar memakai "satuan tabel" relatif terhadap titik pilih.
;;; DL:Pt mengubahnya ke WCS dan langsung mengalikan dengan *DL-SCALE*,
;;; jadi tidak perlu command SCALE (bebas masalah osnap dan UCS).

(defun DL:Pt (x y)
  (list (+ (car *DL-BASE*) (* *DL-SCALE* x))
        (+ (cadr *DL-BASE*) (* *DL-SCALE* y))
        (caddr *DL-BASE*))
)

(defun DL:XData ()
  (list (list -3 (list *DL-APP* (cons 1000 "DRAWLIST_GENERATED"))))
)

(defun DL:MakeLine (x1 y1 x2 y2)
  (entmakex
    (append
      (list '(0 . "LINE")
            (cons 8 *DL-LINE-LAYER*)
            '(62 . 7)
            (cons 10 (DL:Pt x1 y1))
            (cons 11 (DL:Pt x2 y2)))
      (DL:XData)))
)

;; centered = T  -> rata tengah (horizontal dan vertikal) di titik x,y
;; centered = nil -> rata kiri, titik x,y = baseline kiri
(defun DL:MakeText (x y str height centered / p)
  (setq str (DL:Trim str))
  (if (/= str "")
    (progn
      (setq p (DL:Pt x y))
      (entmakex
        (append
          (list '(0 . "TEXT")
                (cons 8 *DL-TEXT-LAYER*)
                (cons 7 (getvar "TEXTSTYLE"))
                (cons 10 p)
                (cons 40 (* *DL-SCALE* height))
                (cons 1 str)
                '(50 . 0.0))
          (if centered
            (list (cons 11 p) '(72 . 1) '(73 . 2))
            (list '(72 . 0) '(73 . 0)))
          (DL:XData)))))
)

;; Hapus tabel DRAWLIST lama (dikenali dari xdata). Mengembalikan (jumlah-ditemukan jumlah-terhapus).
(defun DL:ClearGenerated (/ ss i found deleted)
  (setq found 0 deleted 0)
  (if (setq ss (ssget "_X" (list (list -3 (list *DL-APP*)))))
    (progn
      (setq i 0 found (sslength ss))
      (repeat found
        (if (entdel (ssname ss i)) (setq deleted (1+ deleted)))
        (setq i (1+ i)))))
  (list found deleted)
)


;;; ---------- Membaca title block ----------

;; Nama blok asli, termasuk untuk dynamic block (yang namanya jadi *U123).
(defun DL:EffectiveName (ename / name bdef brec xd h rep)
  (setq name (cdr (assoc 2 (entget ename))))
  (if (and name
           (wcmatch name "`**")
           (setq bdef (tblobjname "BLOCK" name))
           (setq brec (cdr (assoc 330 (entget bdef))))
           (setq xd (cdadr (assoc -3 (entget brec '("AcDbBlockRepresentation")))))
           (setq h (cdr (assoc 1005 xd)))
           (setq rep (handent h)))
    (setq name (cdr (assoc 2 (entget rep)))))
  (if name name "")
)

;; Prompt setiap ATTDEF di definisi blok: (("TAG" . "PROMPT") ...). Disimpan di cache.
(setq *DL-PROMPT-CACHE* nil)
(defun DL:BlockPrompts (bname / hit e d out)
  (if (setq hit (assoc (strcase bname) *DL-PROMPT-CACHE*))
    (cdr hit)
    (progn
      (if (setq e (tblobjname "BLOCK" bname))
        (while (and (setq e (entnext e))
                    (setq d (entget e))
                    (/= (cdr (assoc 0 d)) "ENDBLK"))
          (if (= (cdr (assoc 0 d)) "ATTDEF")
            (setq out (cons (cons (strcase (cdr (assoc 2 d)))
                                  (strcase (DL:Trim (cdr (assoc 3 d)))))
                            out)))))
      (setq *DL-PROMPT-CACHE* (cons (cons (strcase bname) out) *DL-PROMPT-CACHE*))
      out))
)

;; Semua atribut sebuah INSERT sebagai list (("TAG" . "isi") ...), diikuti
;; (("PROMPT" . "isi") ...) supaya atribut juga bisa dicari lewat prompt-nya.
;; Tag selalu didahulukan daripada prompt.
(defun DL:Attribs (ename / prompts e d tag p byTag byPrompt)
  (setq prompts (DL:BlockPrompts (cdr (assoc 2 (entget ename))))
        e (entnext ename))
  (while (and e
              (setq d (entget e))
              (= (cdr (assoc 0 d)) "ATTRIB"))
    (setq tag (strcase (cdr (assoc 2 d)))
          byTag (cons (cons tag (DL:Trim (cdr (assoc 1 d)))) byTag))
    (if (and (setq p (cdr (assoc tag prompts))) (/= p ""))
      (setq byPrompt (cons (cons p (DL:Trim (cdr (assoc 1 d)))) byPrompt)))
    (setq e (entnext e)))
  (append (reverse byTag) (reverse byPrompt))
)

;; names: satu nama (string) atau list nama. Mengembalikan isi pertama yang terisi.
(defun DL:Attr (attrs names / result a)
  (if (= (type names) 'STR) (setq names (list names)))
  (setq result "")
  (foreach n names
    (if (and (= result "")
             (setq a (assoc (strcase (DL:Trim n)) attrs)))
      (setq result (cdr a))))
  result
)

;; Teks nama tag untuk pesan, mis. "DN / DRAWING NUMBER".
(defun DL:TagText (names / s)
  (if (= (type names) 'STR)
    names
    (progn
      (setq s "")
      (foreach n names (setq s (if (= s "") n (strcat s " / " n))))
      s))
)

(defun DL:Category (dn / s best bestLen c p)
  (setq s (strcase dn) best *DL-OTHER-LABEL* bestLen 0)
  (foreach c *DL-CATEGORIES*
    (foreach p (cdr c)
      (setq p (strcase p))
      (if (and (> (strlen p) bestLen)
               (>= (strlen s) (strlen p))
               (= (substr s 1 (strlen p)) p))
        (setq best (car c) bestLen (strlen p)))))
  best
)

;; Mode sumber yang valid; nilai lain dianggap "ALL".
;; Pilihan user lewat DRAWLISTSET didahulukan, kalau belum ada pakai *DL-SOURCE*.
(defun DL:SourceMode (/ s)
  (setq s (strcase (DL:Trim (DL:GetSetting "Source" *DL-SOURCE*))))
  (if (member s '("MODEL" "LAYOUT")) s "ALL")
)

(defun DL:SourceText ()
  (cond ((= (DL:SourceMode) "MODEL") "Model Space")
        ((= (DL:SourceMode) "LAYOUT") "Layout")
        (T "Model Space + Layout"))
)

(defun DL:SourceFilter ()
  (cond
    ((= (DL:SourceMode) "MODEL")
     '((0 . "INSERT") (66 . 1) (410 . "Model")))
    ((= (DL:SourceMode) "LAYOUT")
     '((0 . "INSERT") (66 . 1) (-4 . "<NOT") (410 . "Model") (-4 . "NOT>")))
    (T
     '((0 . "INSERT") (66 . 1))))
)

;; Baris: (KATEGORI DN SCALE TITLE SPACE)   SPACE = "Model" atau nama layout.
;; DN dobel: hanya satu yang dipakai (Model Space didahulukan), sisanya diberi peringatan.
(defun DL:ReadRows (/ ss i e d attrs dn space modelRows layoutRows nModel nLayout
                      rows seen hit dups)
  (setq nModel 0 nLayout 0 *DL-PROMPT-CACHE* nil)
  (princ (strcat "\nTitle block source: " (DL:SourceText) " (change with DRAWLISTSET)."))
  (if (setq ss (ssget "_X" (DL:SourceFilter)))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (= (strcase (DL:EffectiveName e)) (strcase *DL-BLOCK-NAME*))
          (progn
            (setq d (entget e)
                  space (cdr (assoc 410 d))
                  attrs (DL:Attribs e)
                  dn (DL:Attr attrs *DL-TAG-NUMBER*))
            (if (not space) (setq space "Model"))
            (if (/= dn "")
              (progn
                (setq d (list (DL:Category dn)
                              dn
                              (DL:Attr attrs *DL-TAG-SCALE*)
                              (DL:Attr attrs *DL-TAG-TITLE*)
                              space))
                (if (= (strcase space) "MODEL")
                  (setq modelRows (cons d modelRows) nModel (1+ nModel))
                  (setq layoutRows (cons d layoutRows) nLayout (1+ nLayout))))))))))

  (if (/= (DL:SourceMode) "LAYOUT")
    (princ (strcat "\nTitle blocks in Model Space: " (itoa nModel))))
  (if (/= (DL:SourceMode) "MODEL")
    (princ (strcat "\nTitle blocks in Layouts: " (itoa nLayout))))

  ;; Buang DN dobel. seen = (("DN-HURUF-BESAR" . "space-yang-dipakai") ...)
  (foreach d (append (reverse modelRows) (reverse layoutRows))
    (if (setq hit (assoc (strcase (nth 1 d)) seen))
      (setq dups (cons (strcat (nth 1 d) " in " (nth 4 d)
                               " (using the one in " (cdr hit) ")")
                       dups))
      (setq seen (cons (cons (strcase (nth 1 d)) (nth 4 d)) seen)
            rows (cons d rows))))

  (if dups
    (progn
      (princ (strcat "\nWarning: " (itoa (length dups))
                     " duplicate drawing number(s) skipped:"))
      (foreach s (reverse dups) (princ (strcat "\n  - " s)))))

  (reverse rows)
)


;;; ---------- Pengurutan ----------

(defun DL:DigitP (ch) (wcmatch ch "#"))

;; Pisahkan potongan pertama (angka semua atau bukan-angka semua): ("potongan" . "sisa")
(defun DL:Chunk (s / d i)
  (setq d (DL:DigitP (substr s 1 1)) i 1)
  (while (and (< i (strlen s))
              (eq d (DL:DigitP (substr s (1+ i) 1))))
    (setq i (1+ i)))
  (cons (substr s 1 i) (substr s (1+ i)))
)

(defun DL:StripZeros (s)
  (while (and (> (strlen s) 1) (= (substr s 1 1) "0"))
    (setq s (substr s 2)))
  s
)

;; -1 / 0 / 1. Potongan angka dibandingkan sebagai angka (tanpa batas panjang).
(defun DL:CompareChunk (a b)
  (if (and (DL:DigitP (substr a 1 1)) (DL:DigitP (substr b 1 1)))
    (progn
      (setq a (DL:StripZeros a) b (DL:StripZeros b))
      (cond ((< (strlen a) (strlen b)) -1)
            ((> (strlen a) (strlen b)) 1)
            ((< a b) -1)
            ((> a b) 1)
            (T 0)))
    (cond ((< a b) -1)
          ((> a b) 1)
          (T 0)))
)

(defun DL:Less (a b / ca cb r)
  (setq a (strcase a) b (strcase b) r 0)
  (if (not *DL-NATURAL-SORT*)
    (< a b)
    (progn
      (while (and (= r 0) (/= a "") (/= b ""))
        (setq ca (DL:Chunk a)
              cb (DL:Chunk b)
              r (DL:CompareChunk (car ca) (car cb))
              a (cdr ca)
              b (cdr cb)))
      (if (/= r 0)
        (< r 0)
        (and (= a "") (/= b ""))))))

;; Insertion sort yang stabil, tanpa rekursi (aman untuk ratusan gambar).
(defun DL:InsertSorted (r lst / head)
  (while (and lst (not (DL:Less (cadr r) (cadr (car lst)))))
    (setq head (cons (car lst) head) lst (cdr lst)))
  (append (reverse head) (cons r lst))
)

(defun DL:SortRows (rows / out)
  (foreach r rows (setq out (DL:InsertSorted r out)))
  out
)

(defun DL:Labels ()
  (append (mapcar 'car *DL-CATEGORIES*) (list *DL-OTHER-LABEL*))
)

(defun DL:RowsOf (label rows / out)
  (foreach r rows (if (= (car r) label) (setq out (cons r out))))
  (reverse out)
)

;; Semua baris, dikelompokkan per kategori sesuai urutan *DL-CATEGORIES*.
(defun DL:OrderRows (rows / out)
  (foreach lbl (DL:Labels) (setq out (append out (DL:RowsOf lbl rows))))
  out
)

(defun DL:FirstN (lst n / out)
  (repeat (min n (length lst))
    (setq out (cons (car lst) out) lst (cdr lst)))
  (reverse out)
)

(defun DL:AfterN (lst n)
  (repeat (min n (length lst)) (setq lst (cdr lst)))
  lst
)


;;; ---------- Menggambar tabel ----------

(defun DL:TableWidth () (apply '+ *DL-WIDTHS*))

(defun DL:DrawTopHeader (x y / xs cx w dateStart dateEnd h2 step i)
  (setq xs (list x) cx x)
  (foreach w *DL-WIDTHS*
    (setq cx (+ cx w) xs (append xs (list cx))))
  (setq dateStart (nth 4 xs)
        dateEnd (+ x (DL:TableWidth))
        h2 (* 2.0 *DL-HEADER-HEIGHT*))
  ;; Garis horizontal: atas, bawah, dan pembagi baris di area shipping.
  (DL:MakeLine x y dateEnd y)
  (DL:MakeLine x (- y h2) dateEnd (- y h2))
  (DL:MakeLine dateStart (- y *DL-HEADER-HEIGHT*) dateEnd (- y *DL-HEADER-HEIGHT*))
  ;; Empat kolom pertama setinggi dua baris header.
  (setq i 0)
  (while (<= i 4)
    (DL:MakeLine (nth i xs) y (nth i xs) (- y h2))
    (setq i (1+ i)))
  (DL:MakeLine dateEnd y dateEnd (- y h2))
  ;; Lima sub-kolom shipping, hanya dibagi di baris bawah header.
  (setq step (/ (- dateEnd dateStart) 5.0) i 1)
  (while (< i 5)
    (DL:MakeLine (+ dateStart (* i step)) (- y *DL-HEADER-HEIGHT*)
                 (+ dateStart (* i step)) (- y h2))
    (setq i (1+ i)))
  ;; Teks header.
  (DL:MakeText (+ (nth 0 xs) (/ (nth 0 *DL-WIDTHS*) 2.0)) (- y *DL-HEADER-HEIGHT*) "NO." 1.5 T)
  (DL:MakeText (+ (nth 1 xs) (/ (nth 1 *DL-WIDTHS*) 2.0)) (- y 4.0) "NUMBER OF" 1.5 T)
  (DL:MakeText (+ (nth 1 xs) (/ (nth 1 *DL-WIDTHS*) 2.0)) (- y 7.0) "SHEET" 1.5 T)
  (DL:MakeText (+ (nth 2 xs) (/ (nth 2 *DL-WIDTHS*) 2.0)) (- y 4.0) "DRAWING" 1.5 T)
  (DL:MakeText (+ (nth 2 xs) (/ (nth 2 *DL-WIDTHS*) 2.0)) (- y 7.0) "SCALE" 1.5 T)
  (DL:MakeText (+ (nth 3 xs) (/ (nth 3 *DL-WIDTHS*) 2.0)) (- y *DL-HEADER-HEIGHT*) "DRAWING TITLE" 1.7 T)
  (DL:MakeText (/ (+ dateStart dateEnd) 2.0) (- y 2.0) "SHIPPING OF DATE" 1.7 T)
  (- y h2)
)

;; Garis atas setiap baris sudah dibuat oleh baris sebelumnya,
;; jadi di sini hanya garis bawah + garis vertikal (tanpa garis dobel).
(defun DL:DrawGridRow (x y values height / cx i w yb)
  (setq cx x i 0 yb (- y height))
  (DL:MakeLine x yb (+ x (DL:TableWidth)) yb)
  (DL:MakeLine x y x yb)
  (foreach w *DL-WIDTHS*
    (if (and (nth i values) (/= (nth i values) ""))
      (DL:MakeText (+ cx (/ w 2.0)) (- y (/ height 2.0)) (nth i values) *DL-TEXT-HEIGHT* T))
    (setq cx (+ cx w) i (1+ i))
    (DL:MakeLine cx y cx yb))
  yb
)

;; Baris judul seksi: selebar tabel, tanpa garis vertikal di ujung.
(defun DL:DrawSectionRow (x y label / yb)
  (setq yb (- y *DL-SECTION-HEIGHT*))
  (DL:MakeLine x yb (+ x (DL:TableWidth)) yb)
  (DL:MakeText (+ x 1.0) (- y 3.0) label *DL-TEXT-HEIGHT* nil)
  yb
)

;; Satu baris gambar. Judul satu baris, rata kiri, sejajar vertikal dengan kolom lain.
(defun DL:DrawDataRow (x y row number / titleX yb)
  (setq titleX (+ x (nth 0 *DL-WIDTHS*) (nth 1 *DL-WIDTHS*) (nth 2 *DL-WIDTHS*) 1.0))
  (setq yb (DL:DrawGridRow x y (list (itoa number) (nth 1 row) (nth 2 row)) *DL-ROW-HEIGHT*))
  (DL:MakeText titleX (- y (/ (+ *DL-ROW-HEIGHT* *DL-TEXT-HEIGHT*) 2.0))
               (nth 3 row) *DL-TEXT-HEIGHT* nil)
  yb
)

;; Header + baris-baris; judul seksi muncul setiap kategori berganti.
;; Mengembalikan (y-bawah nomor-berikutnya).
(defun DL:DrawTable (x y rows startNo / prevCat n)
  (setq y (DL:DrawTopHeader x y) n startNo prevCat nil)
  (foreach r rows
    (if (/= prevCat (car r))
      (setq y (DL:DrawSectionRow x y (car r))
            prevCat (car r)))
    (setq y (DL:DrawDataRow x y r n)
          n (1+ n)))
  (list y n)
)


;;; ---------- Command utama ----------

(defun c:DRAWLIST (/ *error* oldEcho rows ordered total choice tables pt
                     clear res res2 primary rows1 rows2 yBottom)

  (defun *error* (msg)
    (DL:EndUndo)
    (if oldEcho (setvar "CMDECHO" oldEcho))
    (if (and msg (not (wcmatch (strcase msg) "*CANCEL*,*QUIT*,*BREAK*")))
      (princ (strcat "\nDRAWLIST error: " msg)))
    (princ))

  (setq oldEcho (getvar "CMDECHO"))
  (setvar "CMDECHO" 0)
  (DL:LoadLayers)
  (setq rows (DL:ReadRows))

  (if (not rows)
    (princ (strcat "\nNo " *DL-BLOCK-NAME*
                   " block found with a filled " (DL:TagText *DL-TAG-NUMBER*) " attribute in " (DL:SourceText)
                   ". Check the block name, or the source in DRAWLISTSET."))
    (progn
      (setq ordered (DL:OrderRows (DL:SortRows rows))
            total (length ordered))
      (princ (strcat "\nFound " (itoa total) " drawing(s)."))

      (initget "1 2")
      (setq choice (getkword "\nSplit the Drawing List into how many tables? [1/2] <1>: "))
      (setq tables (if (= choice "2") 2 1))
      (if (and (= tables 1) (> total *DL-MAX-ROWS*))
        (progn
          (setq tables 2)
          (princ (strcat "\nMore than " (itoa *DL-MAX-ROWS*)
                         " drawings: automatically split into 2 tables."))))

      (DL:GoModel)
      (setq pt (getpoint "\nPick the top-left point of the DRAWLIST: "))

      (if (not pt)
        (princ "\nCancelled. Run DRAWLIST again and click a point in the drawing area.")
        (progn
          (DL:StartUndo)
          (setq *DL-BASE* (trans pt 1 0))
          (DL:EnsureLayer *DL-LINE-LAYER* 7)
          (DL:EnsureLayer *DL-TEXT-LAYER* *DL-TEXT-LAYER-COLOR*)
          (DL:EnsureApp)

          ;; Hapus tabel lama.
          (setq clear (DL:ClearGenerated))
          (if (> (car clear) (cadr clear))
            (princ (strcat "\nWarning: " (itoa (- (car clear) (cadr clear)))
                           " old table object(s) could not be deleted (locked layer?).")))

          (if (= tables 1)
            ;; Satu tabel: semua kategori berurutan.
            (setq res (DL:DrawTable 0.0 0.0 ordered 1)
                  yBottom (car res))
            ;; Dua tabel sejajar atas. Tabel 1 diisi maksimal *DL-MAX-ROWS* baris,
            ;; kategori pertama (Architectural) diprioritaskan.
            (progn
              (setq primary (DL:RowsOf (car (DL:Labels)) ordered))
              (cond
                ;; Kategori pertama lebih dari batas: lanjut ke tabel 2.
                ((> (length primary) *DL-MAX-ROWS*)
                 (setq rows1 (DL:FirstN ordered *DL-MAX-ROWS*)
                       rows2 (DL:AfterN ordered *DL-MAX-ROWS*)))
                ;; Kategori pertama muat: tabel 1 kategori pertama, sisanya di tabel 2.
                ((and primary (> total (length primary)))
                 (setq rows1 primary
                       rows2 (DL:AfterN ordered (length primary))))
                ;; Selain itu: isi tabel 1 sampai penuh.
                (T
                 (setq rows1 (DL:FirstN ordered *DL-MAX-ROWS*)
                       rows2 (DL:AfterN ordered *DL-MAX-ROWS*))))
              (setq res (DL:DrawTable 0.0 0.0 rows1 1)
                    res2 (DL:DrawTable (+ (DL:TableWidth) *DL-TABLE-GAP*) 0.0 rows2 (cadr res))
                    yBottom (min (car res) (car res2)))
              (if (> (length rows2) *DL-MAX-ROWS*)
                (princ (strcat "\nWarning: table 2 has " (itoa (length rows2))
                               " rows (more than " (itoa *DL-MAX-ROWS*) ").")))))

          (if *DL-DRAW-FOOTER*
            (DL:MakeText 0.0 (- yBottom 3.0) *DL-FOOTER-TEXT* 1.5 nil))

          (DL:EndUndo)
          (princ (strcat "\nDRAWLIST done: " (itoa total) " drawing(s), "
                         (itoa tables) " table(s)."
                         "\n" *DL-SIGN*))))))

  (setvar "CMDECHO" oldEcho)
  (princ)
)

;;; ---------- Pengaturan layer: command DRAWLISTSET ----------
;;; Disimpan per user lewat setenv (tetap berlaku untuk semua gambar dan
;;; setelah CAD dibuka ulang). Kalau CAD tidak mendukung setenv, pengaturan
;;; hanya berlaku selama sesi berjalan.

(defun DL:GetSetting (key default / v)
  (setq v (vl-catch-all-apply 'getenv (list (strcat "ArcticDrawlist" key))))
  (if (and (= (type v) 'STR) (/= (DL:Trim v) ""))
    (DL:Trim v)
    default)
)

(defun DL:PutSetting (key value)
  (vl-catch-all-apply 'setenv (list (strcat "ArcticDrawlist" key) value))
)

(defun DL:LoadLayers ()
  (setq *DL-LINE-LAYER* (DL:GetSetting "LineLayer" *DL-DEFAULT-LINE-LAYER*)
        *DL-TEXT-LAYER* (DL:GetSetting "TextLayer" *DL-DEFAULT-TEXT-LAYER*))
)

(defun DL:ValidLayerName (name)
  (and (/= name "")
       (if snvalid (snvalid name) T))
)

;; Tanya nama layer. Mengembalikan nama baru, atau nil kalau tidak berubah.
(defun DL:AskLayer (what current / s sel)
  (setq s (DL:Trim (getstring T (strcat "\nNew " what " layer, or P to pick from an object <"
                                        current ">: "))))
  (cond
    ((= s "") nil)
    ((member (strcase s) '("P" "PICK"))
     (if (setq sel (entsel (strcat "\nSelect an object on the desired " what " layer: ")))
       (cdr (assoc 8 (entget (car sel))))
       (progn (princ "\nNothing selected.") nil)))
    ((not (DL:ValidLayerName s))
     (princ (strcat "\nInvalid layer name: " s))
     nil)
    (T s))
)

;; Pindahkan objek DRAWLIST yang sudah ada (jenis etype) ke layer baru.
;; Mengembalikan (jumlah-ditemukan jumlah-dipindah).
(defun DL:MoveGenerated (etype layer / ss i d found moved)
  (setq found 0 moved 0)
  (if (setq ss (ssget "_X" (list (cons 0 etype) (list -3 (list *DL-APP*)))))
    (progn
      (setq i 0 found (sslength ss))
      (repeat found
        (setq d (entget (ssname ss i)) i (1+ i))
        (if (entmod (subst (cons 8 layer) (assoc 8 d) d))
          (setq moved (1+ moved))))))
  (list found moved)
)

;; Simpan layer baru, lalu tawarkan memindah tabel yang sudah ada.
(defun DL:ApplyLayer (key etype newName color / res ans)
  (DL:PutSetting key newName)
  (DL:LoadLayers)
  (if (ssget "_X" (list (cons 0 etype) (list -3 (list *DL-APP*))))
    (progn
      (initget "Yes No")
      (setq ans (getkword (strcat "\nMove existing table " (if (= etype "TEXT") "text" "lines")
                                  " to layer " newName "? [Yes/No] <Yes>: ")))
      (if (/= ans "No")
        (progn
          (DL:EnsureLayer newName color)
          (setq res (DL:MoveGenerated etype newName))
          (princ (strcat "\n" (itoa (cadr res)) " object(s) moved to layer " newName "."))
          (if (> (car res) (cadr res))
            (princ (strcat "\nWarning: " (itoa (- (car res) (cadr res)))
                           " object(s) could not be moved (locked layer?)."))))))))

(defun c:DRAWLISTSET (/ *error* oldEcho opt new)

  (defun *error* (msg)
    (DL:EndUndo)
    (if oldEcho (setvar "CMDECHO" oldEcho))
    (if (and msg (not (wcmatch (strcase msg) "*CANCEL*,*QUIT*,*BREAK*")))
      (princ (strcat "\nDRAWLISTSET error: " msg)))
    (princ))

  (setq oldEcho (getvar "CMDECHO"))
  (setvar "CMDECHO" 0)
  (DL:StartUndo)
  (DL:LoadLayers)

  (while (/= opt "Exit")
    (princ (strcat "\nText layer: " *DL-TEXT-LAYER*
                   "   |   Line layer: " *DL-LINE-LAYER*
                   "   |   Source: " (DL:SourceText)))
    (initget "Text Line Source Reset Exit")
    (setq opt (getkword "\nChange [Text/Line/Source/Reset/Exit] <Exit>: "))
    (if (not opt) (setq opt "Exit"))
    (cond
      ((= opt "Source")
       (initget "Model Layout All")
       (setq new (getkword (strcat "\nRead title blocks from [Model/Layout/All] <"
                                   (cond ((= (DL:SourceMode) "MODEL") "Model")
                                         ((= (DL:SourceMode) "LAYOUT") "Layout")
                                         (T "All"))
                                   ">: ")))
       (if new
         (progn
           (DL:PutSetting "Source" (cond ((= new "Model") "MODEL")
                                         ((= new "Layout") "LAYOUT")
                                         (T "ALL")))
           (princ (strcat "\nTitle block source: " (DL:SourceText) ".")))))
      ((= opt "Text")
       (if (setq new (DL:AskLayer "text" *DL-TEXT-LAYER*))
         (DL:ApplyLayer "TextLayer" "TEXT" new *DL-TEXT-LAYER-COLOR*)))
      ((= opt "Line")
       (if (setq new (DL:AskLayer "line" *DL-LINE-LAYER*))
         (DL:ApplyLayer "LineLayer" "LINE" new 7)))
      ((= opt "Reset")
       (DL:ApplyLayer "TextLayer" "TEXT" *DL-DEFAULT-TEXT-LAYER* *DL-TEXT-LAYER-COLOR*)
       (DL:ApplyLayer "LineLayer" "LINE" *DL-DEFAULT-LINE-LAYER* 7)
       ;; Kosongkan supaya selalu mengikuti default di file .lsp.
       (DL:PutSetting "TextLayer" "")
       (DL:PutSetting "LineLayer" "")
       (DL:PutSetting "Source" "")
       (DL:LoadLayers)
       (princ "\nLayers and source reset to defaults."))))

  (DL:EndUndo)
  (setvar "CMDECHO" oldEcho)
  (princ (strcat "\nSettings saved. Text layer: " *DL-TEXT-LAYER*
                 ", line layer: " *DL-LINE-LAYER*
                 ", source: " (DL:SourceText) "."))
  (princ)
)


(DL:LoadLayers)
(princ (strcat "\nDRAWLIST v" *DL-VERSION* " loaded. Type DRAWLIST to create/update,"
               " DRAWLISTSET for layer and title block source settings."))
(princ)
