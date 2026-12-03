# Alam HD — versi Godot 4

Port dari `alam-hd.html` (Three.js) ke **Godot 4.3+**.

## Cara pakai
1. Buka Godot 4.3 atau lebih baru → **Import** → pilih `project.godot`.
2. Tekan **F5**.

## Kontrol
- Desktop: WASD / panah jalan, Shift lari, seret mouse untuk melihat, scroll untuk zoom.
- HP: joystick kiri bawah, seret layar untuk melihat, cubit untuk zoom.
- Tombol Pengaturan: map, mode (Explore/Diam), grafis, waktu, anti-aliasing, FOV, jarak render.

## Struktur
- `main.gd` — semua logika: terrain, pohon, rumput, rumah, jembatan, kamera, UI.
- `shaders/` — material noise, rumput, bunga, air.
- Screenshot disimpan di folder `user://` (lokasinya tampil di toast).

## Catatan perbedaan dari versi web
- Tekstur dibuat dari noise Godot (bukan canvas 2D), jadi tampilan detailnya sedikit berbeda.
- Langit memakai ProceduralSky (tanpa awan & bintang).
- Anti-aliasing memakai MSAA/FXAA bawaan Godot.
