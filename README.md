# Kiln (prototipe horror first-person, Godot 4.3)

Prototipe awal: ruangan gelap, senter dengan baterai yang terkuras dan berkedip,
pickup baterai. Seluruh level dibangun lewat kode (`scripts/main.gd`), jadi bisa
diubah tanpa editor Godot.

## Kontrol
- **HP:** geser di sisi kiri layar = jalan (stick virtual), geser di sisi kanan = lihat,
  tombol bulat kanan bawah = senter.
- **PC:** WASD + mouse (klik untuk menangkap mouse, Esc untuk melepas), Shift = lari, F = senter.

## Cara mendapat APK di HP Android (tanpa laptop)
1. Push repositori ini ke GitHub (branch `main`).
2. Tab **Actions** → workflow **Build Android APK** jalan otomatis (atau jalankan manual lewat *Run workflow*).
3. Setelah hijau, buka tab **Releases** → rilis terbaru → unduh `kiln.apk` dari HP.
4. Buka file yang diunduh, izinkan "install dari sumber tidak dikenal" jika diminta, lalu install.

Build yang dihasilkan adalah build *debug* (cukup untuk tes di HP sendiri).
