# Tungku

Game horor first-person untuk Android, dibuat dengan Godot 4.3.

Raka masuk ke rumah keluarga Wiryodiningrat, rumah tua bertingkat yang kosong
sejak 1932, untuk mencari adiknya, Laras. Laras hilang waktu merekam konten uji
nyali di rumah itu. Pintu depan terkunci dari luar. Di dalam ada Sumirah, dan ia
terus mencari anaknya.

## Isi game
- Rumah besar yang bisa dijelajahi bebas: halaman depan dan belakang, lantai 1,
  lantai 2 dengan balkon galeri, loteng, dan ruang bawah tanah. Lebih dari 30
  ruangan, dihubungkan tangga besar, tangga ruang bawah tanah, dan tangga loteng.
- Hantu yang berkeliaran sendiri. Ia mendengar langkah kaki dan lari, melihat
  sorot senter, mencari ke tempat yang mencurigakan, dan mengejar. Ia juga bisa
  muncul tiba-tiba.
- Sembunyi di lemari atau kolong ranjang, lalu tahan napas saat ia dekat.
- Ruangan aman yang ada radionya: ia tidak pernah masuk ke situ.
- Senter dengan baterai terbatas, plus kamera Laras dengan mode malam.
- Kunci dan barang untuk membuka jalan, teka-teki, dan 10 catatan yang
  menceritakan apa yang sebenarnya terjadi.
- Dua akhir cerita. Akhir sebenarnya terbuka kalau semua catatan ditemukan.
- Simpan otomatis, menu utama, jeda, tas dan catatan, pengaturan (suara,
  sensitivitas, kecerahan, kualitas grafis, subtitle, getar), dan petunjuk.
- Semua suara dibuat khusus: suara hantu, detak jantung, hujan dan petir, derit
  rumah, serta musik saat dikejar.

Semua grafis, model, tekstur, dan suara dibuat lewat kode, jadi tidak perlu
editor Godot untuk mengubahnya.

## Kontrol
**HP (layar sentuh)**
- Sisi kiri layar: stik untuk berjalan. Dorong sampai mentok untuk lari.
- Sisi kanan layar: geser untuk melihat sekeliling.
- Tombol kanan: LARI, JONGKOK, SENTER, KAMERA (mode malam), dan tombol aksi
  yang muncul saat melihat sesuatu (ambil, buka, sembunyi, baca).
- Saat bersembunyi: TAHAN NAPAS dan KELUAR.
- Pojok kanan atas: TAS (barang dan catatan) dan II (jeda).

**PC (keyboard dan mouse)**
- WASD: jalan. Shift: lari. C atau Ctrl: jongkok.
- E: aksi. F: senter. Q: kamera mode malam. Spasi: tahan napas saat sembunyi.
- Tab atau I: tas. Esc atau P: jeda.

Paling seram dimainkan dalam gelap, dengan headphone.

## Cara mendapat APK di HP Android (tanpa laptop)
1. Setiap ada perubahan di branch `main`, GitHub Actions otomatis membuat APK.
2. Buka tab **Releases** di repo ini, pilih rilis teratas, lalu unduh
   `tungku.apk` dari HP.
3. Buka file yang diunduh. Kalau diminta, izinkan "install dari sumber tidak
   dikenal", lalu install.

Catatan:
- Versi ini punya nama paket baru (`com.kilngame.tungku`), jadi terpasang
  terpisah dari prototipe lama "Kiln". Prototipe lama boleh dihapus.
- Kalau suatu saat muncul pesan "Aplikasi tidak terpasang" waktu update,
  uninstall dulu versi lama, lalu install lagi. Ini terjadi kalau kunci tanda
  tangan build berganti (misalnya setelah lebih dari 7 hari tanpa build baru).
- APK yang dibuat adalah build *debug*, cukup untuk dimainkan di HP sendiri.

## Untuk pengembang
- `scenes/boot.tscn` adalah scene pertama. Rumah dibangun di
  `scripts/world/` (denah di `house_data.gd`), hantu di `scripts/gameplay/`,
  antarmuka di `scripts/ui/`.
- `tools/gen_textures.py` dan `tools/gen_audio.py` membuat ulang tekstur dan
  suara.
- Tes (butuh Godot 4.3):
  - `godot --headless res://tests/check_scripts.tscn` mengecek semua skrip.
  - `godot --headless res://tests/run_game.tscn` memainkan seluruh cerita
    secara otomatis, dari awal sampai akhir.
  - `tests/shots.tscn` mengambil screenshot untuk dicek (butuh renderer
    sungguhan, bukan `--headless`).
