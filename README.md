# ColekApp — Pager Berdua (Android → iPhone 13 Bypass)

Aplikasi khusus berdua biar kamu bisa **nyolek iPhone 13 cewe kamu** dari HP Android — langsung muncul notif, bunyi, dan getar **tanpa nunggu notif WA yang delay** di iPhone bypass WiFi.

---

## Isi Project Ini
1. **Aplikasi iPhone (`ColekApp/`)** — dipasang di iPhone 13 cewe kamu. Ada fitur **Mode Jaga Sinyal (Layar Mati)** biar aplikasi tetep dengerin colek walaupun layar HP dimatiin.
2. **Web Rasa Aplikasi (`web/`)** — dibuka di Chrome Android kamu (bisa dijadiin ikon di layar utama). Ada tombol **Colek Biasa**, **Colek Darurat**, preset pesan cepat, dan indikator apakah iPhone dia lagi standby atau mati.

---

## Cara Build & Pasang (Step-by-Step Gampang)

### Langkah 1: Upload ke Repo GitHub Baru
1. Bikin repository baru di GitHub (misal namanya `colek-app`).
2. Upload semua isi folder `ColekApp` ini ke branch `main`.

### Langkah 2: Ambil File iPhone (`.ipa`)
1. Buka tab **Actions** di GitHub repo kamu.
2. Tunggu workflow **Build Unsigned IPA** selesai (centang hijau).
3. Klik workflow-nya -> scroll ke bawah bagian **Artifacts** -> download **ColekApp-ipa**.
4. Ekstrak `.zip`-nya buat dapet file `ColekApp.ipa`, terus install ke iPhone 13 cewe kamu pakai **Sideloadly** / **AltStore** (sama persis kayak install app foto kamu kemarin).

### Langkah 3: Nyalain Halaman Web untuk HP Android Kamu
1. Di GitHub repo kamu, buka **Settings → Pages**.
2. Di bagian **Build and deployment → Source**, pilih **GitHub Actions**.
3. Tunggu sebentar di tab **Actions** sampai workflow **Deploy Android Web App to GitHub Pages** centang hijau.
4. Kamu bakal dapet link web kayak `https://username.github.io/colek-app/`.
5. Buka link itu di **Chrome Android** kamu -> pencet tombol titik 3 kanan atas -> pilih **Tambahkan ke layar utama (Add to Home screen)** biar muncul ikon aplikasi **Colek** di HP kamu!

---

## Cara Pakai Biar Langsung Nyambung
1. Buka Web **Colek** di Android kamu -> pencet **Acak** buat bikin **Kode Ruang Rahasia** (misal `colek-k8m3p9x2v7`) -> pencet **Simpan & Hubungkan**.
2. Pencet **Salin Kode** dan kirim kodenya ke cewe kamu.
3. Buka aplikasi **Colek** di iPhone 13 cewe kamu -> izinkan **Notifikasi** -> tempel **Kode Ruang** yang sama -> pencet **Simpan & Hubungkan**.
4. Pencet **Tes Bunyi** di kanan atas iPhone buat mastiin suaranya kedengeran.

---

## Tips Penting Biar iPhone Bypass Tetep Bunyi Pas Layar Mati
* Pastikan saklar **Mode Jaga Sinyal (Layar Mati)** di aplikasi Colek iPhone dalam keadaan **NYALA**.
* **Jangan di-swipe tutup paksa** dari layar aplikasi belakang — cukup keluar biasa (pencet Home / geser ke atas sekali).
* Kalau cewe kamu habis buka **TikTok / Spotify / YouTube**, suara penjaga sinyalnya biasanya kepause sama iPhone — tinggal suruh dia buka aplikasi **Colek** sekali lagi biar nyala lagi.
* Di Android kamu, kamu bisa lihat langsung status **iPhone Dia Siap Dicolek! (hijau)** atau **Standby Terjeda / Mati (kuning/merah)**, plus tanda **`✅ Masuk di iPhone dia!`** tiap kali colek kamu udah bunyi di HP-nya.
