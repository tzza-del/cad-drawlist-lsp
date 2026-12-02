# DRAWLIST v1.1
### Drawing List otomatis untuk AutoCAD & ZWCAD

**DRAWLIST v1-1 by @tezaghandur**

---

## 1. Apa ini?

DRAWLIST membaca title block (`DRAWING INFO`) di setiap sheet, baik di Model Space
maupun di Layout (bisa diatur), lalu menggambar tabel **Drawing List** secara otomatis: nomor urut, nomor gambar,
skala, judul, dan kolom tanggal pengiriman (diisi manual).

Gambar dikelompokkan per kategori berdasarkan awalan nomor gambar:

| Awalan nomor gambar | Seksi |
|---|---|
| `A...` | ARCHITECTURAL |
| `ID...` | INTERIOR |
| lainnya | OTHER |

---

## 2. Kompatibilitas

| Program | Status |
|---|---|
| AutoCAD (Windows) 2015 ke atas | Didukung |
| AutoCAD LT 2024 ke atas | Didukung |
| AutoCAD for Mac | Didukung (tanpa ActiveX) |
| ZWCAD 2020 ke atas | Didukung |
| AutoCAD LT 2023 ke bawah | **Tidak bisa**: tidak ada AutoLISP |

---

## 3. Syarat di file gambar

1. Ada blok bernama **`DRAWING INFO`** (blok biasa atau dynamic block) di **Model Space**
   dan/atau di **Layout**. Sumber yang dibaca dipilih lewat `DRAWLISTSET` → Source (bagian 6a).
2. Blok punya atribut berikut:

| Isi | Nama tag yang dikenali | Wajib? |
|---|---|---|
| Nomor gambar, mis. `A-101`, `ID-201` | `DN`, `DRAWING NUMBER`, `DRAWING_NUMBER`, `DRAWINGNUMBER` | Ya (kalau kosong, sheet dilewati) |
| Judul gambar | `TITLEA`, `DRAWING TITLE`, `DRAWING_TITLE` | Tidak |
| Skala gambar, mis. `1:100` | `SCALE`, `DRAWING SCALE`, `DRAWING_SCALE` | Tidak |

- Yang dicocokkan bisa **tag** atribut atau **prompt** atribut. Huruf besar/kecil tidak berpengaruh.
- Nama lain bisa ditambahkan di `*DL-TAG-NUMBER*`, `*DL-TAG-TITLE*`, `*DL-TAG-SCALE*` (bagian 7).
- Atribut lain (mis. `TITLEB`) diabaikan.

3. Satuan gambar **mm** (tabel diskalakan x52, tinggi baris = 260 mm).
   Untuk satuan lain, ubah `*DL-SCALE*` (lihat bagian 7).

---

## 4. Instalasi

> Panduan langkah demi langkah, dari download sampai tabel pertama jadi
> (termasuk menyiapkan template), ada di **`tutorial.html`** (versi bergambar,
> buka di browser) dan **`TUTORIAL_INSTALL.md`** (versi teks).

### AutoCAD (Windows / Mac)
1. Salin `DRAWLIST.lsp` ke folder tetap, mis. `C:\CAD\DRAWLIST\`.
   Jangan taruh di folder Downloads atau di folder yang sering dipindah.
2. Ketik **`APPLOAD`** → klik **Contents...** di bagian *Startup Suite* → **Add...** → pilih `DRAWLIST.lsp` → **Close**.
   Dengan begitu file otomatis ter-load setiap kali AutoCAD dibuka.
3. Supaya tidak muncul peringatan keamanan: **`OPTIONS`** → tab **Files** →
   **Trusted Locations** → **Add** → pilih folder tadi.
4. Tutup dan buka lagi AutoCAD. Di command line muncul:
   `DRAWLIST v1.1 loaded. Type DRAWLIST to create/update, DRAWLISTSET for layer and title block source settings.`

### ZWCAD
1. Salin `DRAWLIST.lsp` ke folder tetap, mis. `C:\CAD\DRAWLIST\`.
2. Ketik **`APPLOAD`** → di bagian *Startup Suite* klik **Contents/Add** → pilih `DRAWLIST.lsp`.
3. Tutup dan buka lagi ZWCAD.

### Hanya untuk sekali pakai
Ketik `APPLOAD` → pilih `DRAWLIST.lsp` → **Load**. Atau drag-and-drop file `.lsp` ke jendela gambar.

---

## 5. Cara pakai

1. Ketik **`DRAWLIST`**.
2. Jawab **`Split the Drawing List into how many tables? [1/2] <1>`**
   - `1` (atau Enter): satu tabel.
   - `2`: dua tabel berdampingan.
   - Kalau gambar lebih dari 40, otomatis jadi 2 tabel.
3. Pada **`Pick the top-left point of the DRAWLIST`**, klik titik kiri-atas tabel.
4. Selesai. Untuk membatalkan semuanya, cukup **Ctrl+Z** sekali.

Di command line muncul jumlah title block yang ditemukan, misalnya:

```
Title block source: Model Space + Layout (change with DRAWLISTSET).
Title blocks in Model Space: 12
Title blocks in Layouts: 30
Warning: 2 duplicate drawing number(s) skipped:
  - A-101 in Layout1 (using the one in Model)
  - A-205 in A-205 (2) (using the one in A-205)
Found 40 drawing(s).
```

Tabel selalu digambar di **Model Space**, dari mana pun title block dibaca.

### Update
Setelah mengubah title block (menambah sheet, ganti judul, dll.), jalankan
`DRAWLIST` lagi. Tabel lama otomatis dihapus dan diganti yang baru.

> Teks yang Anda tulis sendiri di kolom tanggal pengiriman **tidak dihapus**
> saat update, tapi juga tidak ikut bergeser. Kalau jumlah atau urutan baris
> berubah, cek lagi posisinya.

---

## 6. Hasil tabel

| Kolom | Isi |
|---|---|
| NO. | Nomor urut, bersambung dari tabel 1 ke tabel 2 |
| NUMBER OF SHEET | Atribut `DN` |
| DRAWING SCALE | Atribut `SCALE` |
| DRAWING TITLE | Atribut `TITLEA` (satu baris, rata kiri) |
| SHIPPING OF DATE | 5 kolom kosong untuk diisi manual |

- Urutan: per seksi, lalu nomor gambar secara natural (`A-2` sebelum `A-10`).
- Garis tabel: layer `0` (default), warna putih (7).
- Teks: layer `A-DIM` (default, dibuat otomatis kalau belum ada), memakai text style yang sedang aktif.
- Layer garis dan teks bisa diganti dengan command `DRAWLISTSET` (lihat bagian 6a).
- Maksimal **40 baris gambar per tabel** (baris judul seksi tidak dihitung).

### Aturan pembagian 2 tabel
- Architectural lebih dari 40: 40 pertama di tabel 1, sisanya + seksi lain di tabel 2.
- Architectural 40 atau kurang dan ada seksi lain: Architectural di tabel 1, seksi lain di tabel 2.
- Selain itu: tabel 1 diisi sampai 40, sisanya di tabel 2.

---

## 6a. Pengaturan: command `DRAWLISTSET`

Command `DRAWLIST` tidak menanyakan layer atau sumber title block. Untuk mengubahnya,
pakai command terpisah:

1. Ketik **`DRAWLISTSET`**.
2. Muncul pengaturan yang sedang dipakai:
   ```
   Text layer: A-DIM   |   Line layer: 0   |   Source: Model Space + Layout
   Change [Text/Line/Source/Reset/Exit] <Exit>:
   ```
3. Pilih:
   - **`T` (Text):** ketik nama layer untuk teks, atau `P` lalu klik objek yang ada di layer yang diinginkan.
   - **`L` (Line):** sama, untuk garis tabel.
   - **`S` (Source):** dari mana title block dibaca: `[Model/Layout/All]`.
   - **`R` (Reset):** kembali ke default (`A-DIM`, `0`, dan sumber sesuai `*DL-SOURCE*`).
   - **`E` atau Enter (Exit):** selesai.
4. Kalau di gambar sudah ada tabel DRAWLIST, muncul pertanyaan
   `Move existing table text/lines to layer ...? [Yes/No] <Yes>`.
   Pilih **Yes** supaya tabel yang sudah ada langsung pindah layer, tanpa perlu menjalankan DRAWLIST lagi.

Catatan:
- Pengaturan disimpan **per user** di komputer itu, jadi berlaku untuk semua gambar
  dan tetap tersimpan setelah CAD dibuka ulang.
- Layer yang belum ada akan dibuat otomatis (teks: warna cyan/4, garis: putih/7).
- Nama layer tidak boleh `P` atau `PICK` (dipakai untuk opsi pilih objek).
- Garis tabel selalu berwarna putih (7), apa pun warna layernya.
- Satu kali Ctrl+Z membatalkan perpindahan layer tabel (pengaturan yang tersimpan tidak ikut batal).

---

## 7. Pengaturan

Buka `DRAWLIST.lsp` dengan Notepad. Semua pengaturan ada di bagian atas, di bawah tulisan
**PENGATURAN - EDIT BAGIAN INI**.

| Variabel | Default | Fungsi |
|---|---|---|
| `*DL-BLOCK-NAME*` | `"DRAWING INFO"` | Nama blok title block |
| `*DL-SOURCE*` | `"ALL"` | Sumber title block default: `"MODEL"`, `"LAYOUT"`, atau `"ALL"`. Pilihan user di `DRAWLISTSET` didahulukan. |
| `*DL-TAG-NUMBER*` | `'("DN" "DRAWING NUMBER" ...)` | Nama tag/prompt nomor gambar (boleh lebih dari satu) |
| `*DL-TAG-TITLE*` | `'("TITLEA" "DRAWING TITLE" ...)` | Nama tag/prompt judul |
| `*DL-TAG-SCALE*` | `'("SCALE" "DRAWING SCALE" ...)` | Nama tag/prompt skala |
| `*DL-CATEGORIES*` | Architectural `A`, Interior `ID` | Seksi dan awalan nomor gambar |
| `*DL-DEFAULT-LINE-LAYER*` | `"0"` | Layer garis default (bisa diganti per user dengan `DRAWLISTSET`) |
| `*DL-DEFAULT-TEXT-LAYER*` | `"A-DIM"` | Layer teks default (bisa diganti per user dengan `DRAWLISTSET`) |
| `*DL-SCALE*` | `52.0` | Faktor skala tabel (mm). Untuk meter: `0.052` |
| `*DL-MAX-ROWS*` | `40` | Baris per tabel |
| `*DL-DRAW-FOOTER*` | `nil` | `T` = gambar footer "Made by @tezaghandur" di bawah tabel |
| `*DL-SIGN*` | `"DRAWLIST v1-1 by @tezaghandur"` | Tanda tangan di command line setelah DRAWLIST selesai |
| `*DL-NATURAL-SORT*` | `T` | `nil` = urutan teks biasa |

### Sumber title block (`*DL-SOURCE*`)

| Nilai | Yang dibaca | Cocok untuk |
|---|---|---|
| `"MODEL"` | Hanya Model Space | Semua sheet disusun di Model (cara lama) |
| `"LAYOUT"` | Hanya Layout | Satu layout = satu sheet |
| `"ALL"` | Model Space + semua Layout | Campuran, atau tidak yakin |

Kalau nomor gambar (DN) yang sama ditemukan lebih dari sekali, hanya **satu** yang
masuk tabel: yang di Model Space didahulukan, lalu Layout. Sisanya dilewati dan
dicatat di command line, jadi tidak ada baris dobel di tabel.

Contoh menambah seksi Struktur (`S...`) dan MEP (`M...`, `E...`):

```lisp
(setq *DL-CATEGORIES*
  '(("ARCHITECTURAL" "A")
    ("INTERIOR"      "ID")
    ("STRUCTURE"     "S")
    ("MEP"           "M" "E")))
```

Simpan file, lalu load ulang dengan `APPLOAD` (atau buka ulang CAD).

---

## 8. Masalah umum

| Pesan / gejala | Penyebab & solusi |
|---|---|
| `Unknown command "DRAWLIST"` | File belum ter-load. Cek Startup Suite di `APPLOAD`. |
| Pesan `...beratribut DN di Model Space.` | Yang ter-load masih **file versi lama**. Hapus file lama dari Startup Suite, lalu `APPLOAD` file `DRAWLIST.lsp` yang baru. Saat load harus muncul `DRAWLIST v1.1 loaded`. |
| `No DRAWING INFO block found ...` | Nama blok berbeda, atribut `DN` kosong, atau sumber tidak cocok (mis. `Model` padahal title block ada di Layout). Cek dengan `DRAWLISTSET` → Source. |
| `duplicate drawing number(s) skipped` | DN yang sama ada di lebih dari satu title block. Perbaiki DN-nya, atau hapus title block yang tidak dipakai. |
| Isi tabel tidak sesuai nama layout (memakai field) | Jalankan `REGEN` atau `UPDATEFIELD` dulu, lalu `DRAWLIST`. |
| `old table object(s) could not be deleted (locked layer?)` | Unlock layer garis/teks tabel (default `0` / `A-DIM`), lalu jalankan lagi. |
| Tabel muncul di layer yang tidak diharapkan | Cek layer aktif dengan `DRAWLISTSET`, atau pilih Reset. |
| Tabel sangat besar / sangat kecil | Satuan gambar bukan mm. Ubah `*DL-SCALE*`. |
| Muncul peringatan keamanan saat load (AutoCAD) | Tambahkan folder ke Trusted Locations (bagian 4). |
| AutoCAD LT tidak mengenali file | AutoCAD LT 2023 ke bawah tidak mendukung LISP. |

---

## 9. Batasan

- Title block di dalam **Xref** atau yang **nested** di dalam blok lain tidak terbaca.
- Judul gambar ditulis dalam satu baris. Judul yang sangat panjang bisa melewati kolom.
- Tabel selalu horizontal (sejajar sumbu X dunia), meskipun UCS diputar.
- Tabel 2 tidak dibatasi; kalau isinya lebih dari 40, muncul peringatan.

---

**DRAWLIST** - A drawing documentation utility developed for ArcTic Studio.

**DRAWLIST v1-1 by @tezaghandur**
