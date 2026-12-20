# Lullaby of Ash
*The Holloway House, 1932*

Game horor first-person untuk Android, dibuat dengan Godot 4.3. Bisa dimainkan
dalam bahasa Inggris atau Indonesia (pilih di Pengaturan).

Ryan masuk ke Holloway House, rumah tua bertingkat dekat desa Wexcombe yang
kosong sejak 1932, untuk mencari adiknya, Laura. Laura hilang waktu merekam
acara uji nyalinya, *Night Dare*, di rumah itu. Pintu depan terkunci dari
luar. Di dalam ada Rose Marlow, pelayan muda yang dulu bekerja di rumah itu,
dan ia masih mencari bayinya.

## Isi game
- Rumah besar yang bisa dijelajahi bebas: halaman depan dan belakang, lantai 1,
  lantai 2 dengan balkon galeri, loteng, ruang bawah tanah, dan sayap pelayan
  yang tersambung lewat selasar beratap. Lebih dari 30 ruangan.
- Hantu yang berkeliaran sendiri. Ia mendengar langkah kaki dan lari, melihat
  sorot senter, mencari ke tempat yang mencurigakan, dan mengejar. Ia juga bisa
  muncul tiba-tiba, berdiri di belakangmu, atau mematikan lampu.
- Rumahnya sendiri ikut menghantui, makin parah sepanjang malam: langkah kaki
  yang masih terdengar sesudah kamu berhenti, namamu dibisikkan dari belakang,
  ketukan di dalam dinding, tangis bayi dari lantai atas, lilin yang padam satu
  per satu, dan dengung rendah yang makin tebal.
- Sembunyi di lemari atau kolong ranjang, lalu tahan napas saat ia dekat.
- Ruangan aman yang ada radionya: ia tidak pernah masuk ke situ.
- Senter dengan baterai terbatas, plus kamera Laura dengan mode malam.
- Kunci dan barang untuk membuka jalan, dan 12 catatan yang menceritakan apa
  yang sebenarnya terjadi.
- Dua akhir cerita. Akhir sebenarnya terbuka kalau semua catatan ditemukan.
- Simpan otomatis, menu utama, jeda, tas dan catatan, pengaturan (bahasa,
  suara, sensitivitas, kecerahan, kualitas grafis, batas FPS, subtitle,
  getar), dan petunjuk.
- Semua suara dibuat khusus: senandung dan tawa hantu, detak jantung, hujan dan
  petir, derit rumah, serta musik saat dikejar.

Semua grafis, model, tekstur, dan suara dibuat lewat kode, jadi tidak perlu
editor Godot untuk mengubahnya.

## Kontrol
**HP (layar sentuh)**
- Sisi kiri layar: stik untuk berjalan. Dorong sampai mentok untuk lari.
- Sisi kanan layar: geser untuk melihat sekeliling.
- Tombol kanan: RUN, CROUCH, LIGHT, CAMERA (mode malam), dan tombol aksi yang
  muncul saat melihat sesuatu (ambil, buka, sembunyi, baca).
- Saat bersembunyi: HOLD BREATH dan LEAVE.
- Pojok kanan atas: BAG (barang dan catatan) dan II (jeda).
- Kalau bahasanya Indonesia, semua tulisan tombol ikut berbahasa Indonesia.

**PC (keyboard dan mouse)**
- WASD: jalan. Shift: lari. C atau Ctrl: jongkok.
- E: aksi. F: senter. Q: kamera mode malam. Spasi: tahan napas saat sembunyi.
- Tab atau I: tas. Esc atau P: jeda.

Paling seram dimainkan dalam gelap, dengan headphone.

## Cara mendapat APK di HP Android (tanpa laptop)
1. Setiap ada perubahan di branch `main`, GitHub Actions otomatis membuat APK.
2. Buka tab **Releases** di repo ini, pilih rilis teratas, lalu unduh
   `lullaby-of-ash.apk` dari HP.
3. Buka file yang diunduh. Kalau diminta, izinkan "install dari sumber tidak
   dikenal", lalu install.

Catatan:
- Nama paketnya tetap `com.kilngame.tungku` (nama lama game ini), jadi versi
  baru terpasang di atas versi lama dan simpanan permainan tetap ada.
- Kalau suatu saat muncul pesan "Aplikasi tidak terpasang" waktu update,
  uninstall dulu versi lama, lalu install lagi. Ini terjadi kalau kunci tanda
  tangan build berganti (misalnya setelah lebih dari 7 hari tanpa build baru).
- APK yang dibuat adalah build *debug*, cukup untuk dimainkan di HP sendiri.

## Untuk pengembang
- `scenes/boot.tscn` adalah scene pertama. Rumah dibangun di
  `scripts/world/` (denah di `house_data.gd`), hantu di `scripts/gameplay/`,
  antarmuka di `scripts/ui/`.
- Teks game ditulis dalam bahasa Inggris dan ditampilkan lewat `tr()`.
  Terjemahan Indonesianya ada di `scripts/data/text_id.gd`, dimuat oleh
  autoload `Lang` (`scripts/autoload/lang.gd`).
- `tools/gen_textures.py` dan `tools/gen_audio.py` membuat ulang tekstur dan
  suara.
- Tes (butuh Godot 4.3):
  - `godot --headless res://tests/check_scripts.tscn` mengecek semua skrip.
  - `godot --headless res://tests/check_lang.tscn` mengecek bahwa setiap teks
    punya terjemahan Indonesia dengan format yang sama.
  - `godot --headless res://tests/run_game.tscn` memainkan seluruh cerita
    secara otomatis, dari awal sampai akhir.
  - `godot --headless res://tests/atmos_test.tscn` mengecek suasana rumah:
    langkah palsu, bisikan, ketukan, tangis bayi, lilin padam, dan dengung.
  - `tests/shots.tscn` mengambil screenshot untuk dicek (butuh renderer
    sungguhan, bukan `--headless`).
