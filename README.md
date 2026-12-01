# FaceSkin AI — Deteksi Penyakit Kulit Wajah (Pria & Wanita)

Proyek UAS Mata Kuliah **Kecerdasan Buatan** — Program Studi D3 Manajemen Informatika, Politeknik Negeri Malang PSDKU Kota Kediri.

## 1. Tujuan & Ringkasan
Aplikasi Android berbasis **Flutter** yang terhubung ke **REST API Flask** dan model **CNN Transfer Learning (MobileNetV2)** untuk mendeteksi 6 kondisi kulit wajah secara cepat:
- **Eksim (*Eczema*)**
- **Herpes**
- **Rosacea**
- **Jerawat (*Acne*)**
- **Flek Hitam / Hiperpigmentasi (*Dark Spots*)**
- **Kulit Wajah Normal (*Normal*)**

## 2. Sumber & Karakteristik Dataset
- **Sumber**: Kaggle — [Skin_Assessment_dataset](https://www.kaggle.com/datasets/jhirshaikh/skin-assessment-dataset) (`jhirshaikh/skin-assessment-dataset`).
- **Kurasi & Pencegahan *Data Leakage***: Dari 16 kelas total, dipilih 6 kelas yang relevan dengan wajah dan disaring hanya **4.256 citra asli** (file berawalan `aug_` dipisahkan agar *validation* dan *testing* 100% murni citra asli).
- **Pembagian Data (*Stratified Split*)**: 70% Train (2.979), 15% Validation (638), 15% Test (639).
- **Evaluasi Model (Test Set)**: Akurasi **80,59%** (`macro avg` Precision 0,7832 | Recall 0,7675 | F1-Score 0,7723).

## 3. Inovasi, Keterbatasan & Rencana Pengembangan
- **Inovasi**:
  1. **Deteksi Wajah Otomatis (*Auto Face-Cropping* + *Bounding Box*)** menggunakan OpenCV sebelum citra diprediksi oleh CNN, dengan *fallback* otomatis ke mode *close-up* jika foto diambil sangat dekat.
  2. **Rekomendasi Perawatan Berbasis Profil (Pria & Wanita)** yang disesuaikan dengan kebutuhan perawatan kulit harian masing-masing serta dilengkapi *disclaimer* medis.
- **Keterbatasan**:
  - Aplikasi bersifat *screening* awal dan bukan pengganti diagnosis dokter spesialis kulit.
  - Akurasi sensitif terhadap pencahayaan redup, kamera buram, atau riasan tebal; kelas *dark_spots* memiliki jumlah sampel asli paling sedikit (301 citra) sehingga terkadang tertukar dengan bekas jerawat.
- **Rencana Pengembangan**:
  - Menambah dataset lokal Indonesia untuk variasi warna kulit dan pencahayaan.
  - Mengintegrasikan *Grad-CAM* atau deteksi titik lesi spesifik (YOLO) serta mengonversi model ke *on-device* TFLite agar dapat berjalan *offline*.

---

## 4. Cara Menjalankan Proyek

### A. Menjalankan Backend REST API (Flask)
```bash
cd backend
pip install -r requirements.txt
python app.py
```
Server akan berjalan di `http://0.0.0.0:5000`.
- Cek status: `GET /health`
- Prediksi gambar: `POST /predict` (`form-data`: `image`, `gender=pria|wanita`)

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
Hasil APK akan tersimpan di:
`mobile_app/build/app/outputs/flutter-apk/app-release.apk`

### C. Menghubungkan HP Android ke Server Flask
- **Emulator Android**: gunakan alamat `http://10.0.2.2:5000`.
- **HP Android Fisik**: pastikan HP dan laptop berada di **Wi-Fi yang sama**, cek IP laptop (`ipconfig`), lalu masukkan `http://<IP-LAPTOP>:5000` di kolom *Alamat Server API* pada aplikasi.
