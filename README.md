# FaceSkin AI: Deteksi Penyakit Kulit Wajah (Pria & Wanita)

Proyek UAS Mata Kuliah **Kecerdasan Buatan** - Program Studi D3 Manajemen Informatika, Politeknik Negeri Malang PSDKU Kota Kediri.

## Identitas Kelompok
- **Anggota 1**: Farhan (`[NIM Mahasiswa 1]`)
- **Anggota 2**: Ifan (`[NIM Mahasiswa 2]`)
- **Kelas**: MI / `[3C / 3D]`
- **Topik UAS**: Klasifikasi Citra Menggunakan CNN (Transfer Learning MobileNetV2) pada Aplikasi Android

---

## 1. Permasalahan & Ringkasan Solusi
### Permasalahan Nyata
Banyak masyarakat mengalami keluhan kulit wajah (seperti jerawat, eksim, rosacea, herpes, atau hiperpigmentasi) yang secara visual sering tampak mirip. Kurangnya informasi awal kerap membuat pengguna salah memilih produk perawatan wajah (*skincare*) sebelum berkonsultasi dengan dokter spesialis kulit.

### Ringkasan Aplikasi
**FaceSkin AI** adalah aplikasi Android berbasis **Flutter** yang terhubung ke **REST API Flask** dan model **CNN Transfer Learning (MobileNetV2)** untuk melakukan skrining awal 6 kondisi kulit wajah:
1. **Eksim (*Eczema*)**
2. **Herpes**
3. **Rosacea**
4. **Jerawat (*Acne*)**
5. **Flek Hitam / Hiperpigmentasi (*Dark Spots*)**
6. **Kulit Wajah Normal (*Normal*)**

---

## 2. Sumber & Karakteristik Dataset
- **Sumber**: Kaggle - [Skin_Assessment_dataset](https://www.kaggle.com/datasets/jhirshaikh/skin-assessment-dataset) (`jhirshaikh/skin-assessment-dataset`).
- **Kurasi & Pencegahan *Data Leakage***: Dari 16 kelas total di dataset asli, dipilih 6 kelas yang relevan dengan area wajah dan disaring hanya **4.256 citra asli** (seluruh file berawalan `aug_` dipisahkan agar data *validation* dan *testing* 100% murni citra asli tanpa duplikasi augmentasi).
- **Rincian Jumlah Citra Asli per Kelas & Pembagian (*Stratified Split* 70% / 15% / 15%)**:

| Kelas | Train (70%) | Validation (15%) | Test (15%) | Total Asli |
|---|---:|---:|---:|---:|
| `Eczema` | 834 | 179 | 179 | 1.192 |
| `normal` | 676 | 145 | 145 | 966 |
| `Rosacea` | 549 | 117 | 118 | 784 |
| `acne` | 461 | 98 | 99 | 658 |
| `Herpes` | 248 | 54 | 53 | 355 |
| `dark_spots or Hyperpigmentation` | 211 | 45 | 45 | 301 |
| **Total** | **2.979** | **638** | **639** | **4.256** |

- **Evaluasi Model (Test Set - 639 Citra)**:
  - **Accuracy**: **80,59%**
  - **Macro Precision**: **0,7832** | **Macro Recall**: **0,7675** | **Macro F1-Score**: **0,7723**
  - **Weighted Precision**: **0,8086** | **Weighted Recall**: **0,8059** | **Weighted F1-Score**: **0,8047**

---

## 3. Inovasi, Perbedaan dengan Solusi Sejenis, Keterbatasan & Rencana Pengembangan
### Inovasi & Perbedaan dengan Aplikasi Sejenis
Aplikasi klasifikasi penyakit kulit sejenis umumnya langsung memasukkan seluruh gambar kamera ke CNN tanpa pemisahan objek dan hanya menampilkan nama kelas. **FaceSkin AI** menawarkan pendekatan berbeda:
1. **Deteksi Wajah Otomatis (*Auto Face-Cropping* + *Bounding Box*)**: menggunakan OpenCV Haar Cascade untuk memfokuskan area wajah sebelum masuk ke MobileNetV2, disertai *fallback* otomatis ke mode *close-up* jika kamera diarahkan sangat dekat ke lesi kulit.
2. **Rekomendasi Berbasis Profil Gender (Otomatis via GenderNet & Koreksi Manual)**: menggabungkan OpenCV DNN *GenderNet* (dengan opsi pilihan manual `Otomatis / Pria / Wanita` di aplikasi) sehingga saran perawatan awal lebih relevan terhadap kebiasaan perawatan kulit pria maupun wanita.
3. **Peringatan *Low-Confidence* & Riwayat Scan**: memberi peringatan jika keyakinan model di bawah 55% dan menyimpan riwayat pemeriksaan terakhir secara lokal pada perangkat.

### Keterbatasan
- Aplikasi bersifat **skrining awal** dan bukan pengganti diagnosis dokter spesialis kulit (Sp.DVE / Sp.KK).
- Akurasi sensitif terhadap pencahayaan redup, fokus kamera buram, atau riasan tebal; kelas `dark_spots or Hyperpigmentation` memiliki sampel asli paling sedikit (301 citra) dengan F1-Score 0,5882 sehingga kadang tertukar dengan `acne`.
- Pada foto jarak jauh atau wajah miring yang gagal dideteksi Haar Cascade, sistem beralih ke mode *close-up* dan menyertakan latar belakang gambar.

### Rencana Pengembangan
- Menjalankan tahap *fine-tuning* MobileNetV2 pada data lokal Indonesia untuk variasi warna kulit dan pencahayaan.
- Mengintegrasikan *Grad-CAM* atau deteksi titik lesi (YOLO) serta konversi model ke *on-device* TFLite agar dapat berjalan *offline* di HP.

---

## 4. Luaran & Cara Menjalankan Proyek
- **APK Rilis (v1.0.0)**: [Unduh di GitHub Releases](https://github.com/budhiiffan-cloud/uas-kb-faceskin-ai/releases/tag/v1.0.0) *(catatan: pembaruan UI pada branch pengembangan perlu di-build ulang via Flutter untuk menjadi APK baru)*.
- **Notebook Pelatihan & Uji Citra Baru**: [`training_faceskin_mobilenetv2.ipynb`](training_faceskin_mobilenetv2.ipynb)
- **Dokumen Hasil Pengujian**: [`docs/HASIL_PENGUJIAN.md`](docs/HASIL_PENGUJIAN.md)

### A. Menjalankan Backend REST API (Flask)
```bash
cd backend
python -m venv .venv
# Windows PowerShell:
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
python app.py
```
Server akan berjalan di `http://0.0.0.0:5000`.
- Cek status: `GET /health`
- Prediksi gambar: `POST /predict`
  - `form-data`: `image` (wajib, file gambar), `gender` (opsional: `auto` | `pria` | `wanita`, default `auto` menggunakan deteksi otomatis GenderNet).

### B. Menjalankan / Build APK Aplikasi Flutter
> **Catatan Windows**: Jika muncul pesan *"Building with plugins requires symlink support"*, aktifkan **Developer Mode** di Windows Settings (`start ms-settings:developers`) terlebih dahulu.

```bash
cd mobile_app
flutter pub get
flutter run
```
Untuk membuat file **APK Rilis**:
```bash
flutter build apk --release
```
Hasil APK akan tersimpan di `mobile_app/build/app/outputs/flutter-apk/app-release.apk`.

### C. Menghubungkan HP Android ke Server Flask
- **Emulator Android**: masukkan `http://10.0.2.2:5000` di menu **Pengaturan Server**.
- **HP Android Fisik**: pastikan HP dan laptop berada di **Wi-Fi yang sama**, cek IP laptop (`ipconfig`), lalu masukkan `http://<IP-LAPTOP>:5000` pada menu **Pengaturan Server** di aplikasi.
