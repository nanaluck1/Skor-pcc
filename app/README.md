# Skor PCC (aplikasi Android)

Penghitung skor domino resmi Pos Ceper Community (PCC Depok), dibangun dengan Flutter.
Dikembangkan dari aplikasi Flutter Skor Dominox, dengan identitas dan aturan PCC.
Versi web (PWA) tetap ada di akar repo ini dan tidak berubah.

## Mode
| Mode | Aturan | Pelanggaran |
|---|---|---|
| ORADO | Target 101, balak berjalan 0–6 | Daftar resmi ORADO, denda terisi otomatis |
| PORDI | Target 7, per gocokan | Daftar resmi PB PORDI, 2 kartu kuning = kartu merah |
| FKD | Balak 0–6 (7 putaran), poin terbanyak menang | Daftar umum, denda diketik |
| MANUAL | Target diketik sendiri | Daftar umum, denda diketik |

## Struktur
| Folder | Isi |
|---|---|
| `lib/rules/` | Mesin aturan tanpa tampilan: mode, balak/gocokan, pelanggaran, undo |
| `lib/app/` | Warna, logo, penyimpanan |
| `lib/features/` | Layar: beranda, pertandingan baru, papan skor, riwayat, statistik, pengaturan |
| `lib/turnamen/` | Menu Turnamen (hanya versi turnamen): data dari Supabase portal PCC, klasemen, jadwal, bagan, kirim hasil dengan PIN mandat, bagikan gambar/teks. Daftar Pemain bersama dipakai kedua versi |
| `test/` | Pengujian otomatis |
| `tool/screens_test.dart` | Membuat tangkapan layar ke `build/screens/` untuk cek tampilan |
| `assets/` | Logo PCC dan huruf (Barlow Condensed, Plus Jakarta Sans, lisensi OFL) |

## Perintah
```
flutter pub get
flutter test
flutter run --flavor skor                                        # Skor PCC biasa
flutter run --flavor turnamen --dart-define=TURNAMEN=true        # Skor PCC + Turnamen
flutter build apk --release --flavor skor --split-per-abi --target-platform android-arm,android-arm64
flutter build apk --release --flavor turnamen --dart-define=TURNAMEN=true --split-per-abi --target-platform android-arm,android-arm64
dart run flutter_launcher_icons   # buat ulang ikon dari assets/brand/
```

## APK
Setiap push yang mengubah folder `app/` menjalankan GitHub Actions ("Uji & buat APK Android").
Dua file APK terbaru selalu ada di halaman **Releases**, tag `apk-terbaru`:
- `skor-pcc-hp-modern.apk` untuk hampir semua HP (arm64)
- `skor-pcc-hp-lama.apk` untuk HP lama 32-bit (armv7)

Versi dengan menu Turnamen ada di tag `apk-turnamen` (`skor-pcc-turnamen-hp-modern.apk` dan
`skor-pcc-turnamen-hp-lama.apk`). Id aplikasinya `id.my.pccdepok.skor.turnamen`, jadi bisa
dipasang berdampingan dengan Skor PCC biasa.

APK ditandatangani dengan kunci dari GitHub Secrets `ANDROID_KEYSTORE_BASE64` dan
`ANDROID_KEYSTORE_PASSWORD` (alias `upload`). Simpan kunci itu baik-baik: tanpa kunci yang sama,
versi baru tidak bisa dipasang menimpa versi lama.
