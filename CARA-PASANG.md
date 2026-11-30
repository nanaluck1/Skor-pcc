# Skor PCC — Versi Offline

Folder `skor/` ini berisi penghitung skor ORADO 101 & PORDI 7, diambil dari portal PCC.
Tampilan dan aturannya sama persis dengan aslinya, tapi bisa dipakai tanpa internet.

## 1. Upload ke GitHub
1. Buka repositori portal PCC di GitHub.
2. Klik **Add file → Upload files**.
3. Seret **folder `skor`** (isi: index.html, sw.js, manifest.webmanifest, 3 ikon PNG).
4. Klik **Commit changes**.
5. Tunggu 1–2 menit, lalu buka **https://pccdepok.my.id/skor/**

## 2. Pasang di HP (tanpa APK)
1. Buka https://pccdepok.my.id/skor/ di **Chrome** HP, sekali saja saat ada internet.
2. Ketuk tombol **Pasang** di pojok kanan atas.
   Kalau tombolnya tidak muncul: menu ⋮ → **Tambahkan ke layar utama / Instal aplikasi**.
3. Ikon **Skor PCC** muncul di layar HP. Setelah itu aplikasinya bisa dibuka walau internet mati.

## 3. Membuat file APK (opsional)
1. Buka **https://www.pwabuilder.com** di laptop/HP.
2. Masukkan `https://pccdepok.my.id/skor/`, lalu klik **Start**.
3. Pilih **Android → Generate Package** dan unduh file zip-nya.
4. Di dalam zip ada file **.apk**. Kirim ke anggota lewat WhatsApp untuk dipasang.
   (HP akan minta izin "Instal dari sumber tidak dikenal", izinkan saja.)
5. **Simpan juga file `signing.keystore` dan `signing-key-info.txt`** dari zip itu.
   Kedua file ini dibutuhkan kalau nanti APK-nya mau diperbarui.

## Catatan
- Skor tersimpan di HP masing-masing. Skor di aplikasi ini **terpisah** dari skor di portal utama.
- Kalau `index.html` di folder skor diubah, naikkan juga `VERSION` di `sw.js`
  (misalnya `skor-pcc-v1` jadi `skor-pcc-v2`) supaya HP mengambil versi baru.

## 4. Memperbarui aplikasi (setelah index.html diubah)
1. Naikkan `VERSION` di `sw.js` (contoh: `skor-pcc-v7` → `skor-pcc-v8`).
2. Upload/commit `index.html` dan `sw.js` ke branch `main`, tunggu GitHub Pages selesai (1–2 menit).
3. Aplikasi yang sudah terpasang (PWA maupun APK PWABuilder) otomatis memuat versi baru
   saat dibuka dengan internet. Tutup lalu buka lagi aplikasinya sekali bila tampilan belum berubah.
4. **APK/AAB hanya perlu dibuat ulang** bila nama aplikasi, ikon, warna, atau `manifest.webmanifest` berubah.
   Saat membuat ulang di PWABuilder, pakai **keystore lama** (`signing.keystore` + `signing-key-info.txt`)
   dan naikkan **Version code**, supaya bisa dipasang menimpa aplikasi lama.
