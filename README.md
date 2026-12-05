# FaceSkin AI: Deteksi Penyakit Kulit Wajah (Offline TFLite)

Proyek UAS Mata Kuliah **Kecerdasan Buatan** - Program Studi D3 Manajemen Informatika, Politeknik Negeri Malang PSDKU Kota Kediri.

## Tim Pengembang
- Farhan & Ifan
- **Topik UAS**: Klasifikasi Citra Menggunakan CNN (Transfer Learning MobileNetV2 + TensorFlow Lite) pada Aplikasi Android

---

## 1. Permasalahan & Ringkasan Solusi
### Permasalahan Nyata
Banyak masyarakat mengalami keluhan kulit wajah (seperti jerawat, eksim, rosacea, herpes, atau hiperpigmentasi) yang secara visual sering tampak mirip. Kurangnya informasi awal kerap membuat pengguna salah memilih produk perawatan wajah (*skincare*) sebelum berkonsultasi dengan dokter spesialis kulit.

### Ringkasan Aplikasi
**FaceSkin AI** adalah aplikasi Android berbasis **Flutter** yang menjalankan model **CNN Transfer Learning (MobileNetV2)** secara lokal (*on-device* menggunakan **TensorFlow Lite / `.tflite`**) untuk melakukan skrining awal 6 kondisi kulit wajah tanpa membutuhkan koneksi server maupun internet:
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
1. **Deteksi Wajah Otomatis (*Auto Face-Cropping* + *Bounding Box*)**: menggunakan **Google ML Kit Face Detection** secara *on-device* untuk memfokuskan area wajah sebelum masuk ke MobileNetV2 TFLite, disertai *fallback* otomatis ke mode *close-up* jika kamera diarahkan sangat dekat ke lesi kulit.
2. **Berjalan 100% Offline via TensorFlow Lite (`.tflite`)**: model `skin_disease_mobilenetv2.tflite` (8,52 MB) tertanam langsung di dalam aplikasi Android sehingga pengguna cukup membuka aplikasi dan langsung memindai tanpa menyalakan server lokal.
3. **Saran Perawatan Awal & Peringatan *Low-Confidence***: menampilkan saran perawatan awal sesuai kondisi kulit yang terdeteksi, peringatan bila keyakinan model di bawah 55%, serta riwayat pemeriksaan terakhir secara lokal di perangkat.

### Keterbatasan
- Aplikasi bersifat **skrining awal** dan bukan pengganti diagnosis dokter spesialis kulit (Sp.DVE / Sp.KK).
- Akurasi sensitif terhadap pencahayaan redup, fokus kamera buram, atau riasan tebal; kelas `dark_spots or Hyperpigmentation` memiliki sampel asli paling sedikit (301 citra) dengan F1-Score 0,5882 sehingga kadang tertukar dengan `acne`.
- Pada foto jarak jauh atau wajah miring yang tidak terdeteksi sebagai wajah, sistem beralih ke mode *close-up* dan menyertakan latar belakang gambar.

### Rencana Pengembangan
- Menjalankan tahap *fine-tuning* MobileNetV2 pada data lokal Indonesia untuk variasi warna kulit dan pencahayaan.
- Mengintegrasikan *Grad-CAM* atau deteksi titik lesi (YOLO) untuk menandai lokasi kelainan kulit secara lebih spesifik.

---

## 4. Luaran & Cara Menjalankan Proyek
- **Aplikasi Android (Offline TFLite)**: dibangun dari `mobile_app/` dengan model tertanam di `mobile_app/assets/models/skin_disease_mobilenetv2.tflite` (rilis awal v1.0.0 berbasis server tersedia di [GitHub Releases](https://github.com/budhiiffan-cloud/uas-kb-faceskin-ai/releases/tag/v1.0.0)).
- **Notebook Pelatihan & Uji Citra Baru**: [`training_faceskin_mobilenetv2.ipynb`](training_faceskin_mobilenetv2.ipynb)
- **Dokumen Hasil Pengujian**: [`docs/HASIL_PENGUJIAN.md`](docs/HASIL_PENGUJIAN.md)

### A. Menjalankan / Build APK Aplikasi Flutter (Mode Offline TFLite)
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
Hasil APK akan tersimpan di `mobile_app/build/app/outputs/flutter-apk/app-release.apk`. Aplikasi dapat langsung digunakan di HP Android tanpa menyalakan backend server.

### B. Backend REST API Flask (Opsional / Referensi Pengujian Desktop)
Folder `backend/` tetap disediakan bila ingin menjalankan pengujian model Keras + GenderNet melalui REST API lokal:
```bash
cd backend
python -m venv .venv
# Windows PowerShell:
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
python app.py
```
Server berjalan di `http://0.0.0.0:5000` dengan endpoint `GET /health` dan `POST /predict` (`form-data`: `image`, `gender=auto|pria|wanita`).
