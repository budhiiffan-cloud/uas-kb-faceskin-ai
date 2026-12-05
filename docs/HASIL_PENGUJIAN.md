# Dokumen Hasil Pengujian: FaceSkin AI

Proyek UAS Mata Kuliah **Kecerdasan Buatan** - Program Studi D3 Manajemen Informatika, Politeknik Negeri Malang PSDKU Kota Kediri.

- **Tim Pengembang**: Farhan, Ifan
- **Tanggal Pengujian**: 5 Desember 2026
- **Branch Pengembangan**: `farhanzzz`

---

## 1. Ringkasan Evaluasi Model CNN (MobileNetV2)

Evaluasi dilakukan pada **Test Set murni citra asli (639 gambar, 15% stratified split, bebas file `aug_`)** sesuai keluaran notebook [`training_faceskin_mobilenetv2.ipynb`](../training_faceskin_mobilenetv2.ipynb):

| Metrik Global | Nilai |
|---|---:|
| **Test Accuracy** | **0,8059 (80,59%)** |
| **Precision (Macro Avg)** | 0,7832 |
| **Recall (Macro Avg)** | 0,7675 |
| **F1-Score (Macro Avg)** | 0,7723 |
| **Precision (Weighted Avg)** | 0,8086 |
| **Recall (Weighted Avg)** | 0,8059 |
| **F1-Score (Weighted Avg)** | 0,8047 |

### Performa per Kelas pada Test Set
| Kelas | Precision | Recall | F1-Score | Support |
|---|---:|---:|---:|---:|
| `Eczema` | 0,8634 | 0,7765 | 0,8176 | 179 |
| `Herpes` | 0,8409 | 0,6981 | 0,7629 | 53 |
| `Rosacea` | 0,8291 | 0,8220 | 0,8255 | 118 |
| `acne` | 0,6897 | 0,8081 | 0,7442 | 99 |
| `dark_spots or Hyperpigmentation` | 0,6250 | 0,5556 | 0,5882 | 45 |
| `normal` | 0,8509 | 0,9448 | 0,8954 | 145 |

**Analisis Singkat:**
- Kelas `normal` memiliki performa tertinggi (F1 `0,8954`, Recall `94,48%`).
- Kelas `dark_spots or Hyperpigmentation` memiliki F1 terendah (`0,5882`) karena jumlah citra asli paling sedikit (301 citra total, 45 pada Test Set) dan karakteristik visualnya sering mirip bekas jerawat.

---

## 2. Pengujian REST API Flask & Inferensi Sampel Citra (`backend/app.py`)

Pengujian dilakukan langsung pada server Flask lokal (`http://127.0.0.1:5000`) menggunakan `tensorflow==2.22.0`, `opencv-python==4.14.0.94`, model `skin_disease_mobilenetv2.keras`, dan `GenderNet`.

### A. Uji Endpoint `GET /health`
- **Status HTTP**: `200 OK`
- **Respons**: `status: "ok"`, `model_loaded: true`, `gender_model_loaded: true`, 6 kelas terdaftar lengkap.

### B. Uji Endpoint `POST /predict` (Sampel 6 Kelas + Uji Wajah Frontal + Non-Wajah)
| Skenario / File Uji | Kelas Asli | Hasil Prediksi | Confidence | Deteksi Wajah | Gender (`gender_source`) | Low Confidence (<55%) |
|---|---|---|---:|---|---|---|
| `0_0_cengyongti_0042.jpeg` | `normal` | `normal` | **99,14%** | Aktif (`bbox: x=0, y=4, w=141, h=150`) | `pria` 74,97% (`auto`) | Tidak |
| `0183c6d6-8b71-4a85-a2c3-fe3f...` | `dark_spots` | `dark_spots or Hyperpigmentation` | **94,69%** | Mode Close-up (`false`) | `umum` (`fallback`) | Tidak |
| `157__Protect...jpeg` | `acne` | `acne` | **83,75%** | Mode Close-up (`false`) | `umum` (`fallback`) | Tidak |
| `11AnalWarts090801.jpg` | `Herpes` | `Herpes` | **55,99%** | Mode Close-up (`false`) | `umum` (`fallback`) | Tidak |
| `03Eczema0915.jpeg` | `Eczema` | `Rosacea` | 51,73% | Mode Close-up (`false`) | `umum` (`fallback`) | **Ya** (`confidence_warning` aktif) |
| `07RosaceaForehead.jpeg` | `Rosacea` | `Eczema` | 93,15% | Mode Close-up (`false`) | `umum` (`fallback`) | Tidak |
| `0_0_anhu_0216.jpeg` | `normal` | `dark_spots or Hyperpigmentation` | 51,75% | Mode Close-up (`false`) | `umum` (`fallback`) | **Ya** (`confidence_warning` aktif) |
| `blank.jpg` (300x300 abu-abu polos) | Non-kulit | `normal` | 62,09% | Mode Close-up (`false`) | `umum` (`fallback`) | Tidak |

**Catatan Pengamatan:**
1. Ketika wajah frontal terdeteksi (`0_0_cengyongti_0042.jpeg`), *auto face-cropping*, *bounding box* + label berlatar hijau, dan *GenderNet* berjalan dengan baik.
2. Pada citra lesi *close-up* tanpa bentuk wajah penuh, sistem otomatis masuk ke **Mode Close-up** dan tetap mengembalikan probabilitas lengkap serta *annotated image* JPEG base64 yang valid.
3. Pada dua kasus berkeyakinan rendah (`51,73%` dan `51,75%`), sistem mengaktifkan flag `low_confidence: true` beserta pesan peringatan untuk mengambil ulang foto dalam cahaya yang jelas.

### C. Uji Pilihan Gender Manual & Penanganan Error API
| Kasus Uji | Input | Status HTTP | Hasil yang Diamati |
|---|---|---:|---|
| Gender override Pria | `gender=pria` + `image` | `200 OK` | `gender: "pria"`, `gender_display: "Laki-laki"`, `gender_source: "manual"`, saran perawatan pria tampil. |
| Gender override Wanita | `gender=wanita` + `image` | `200 OK` | `gender: "wanita"`, `gender_display: "Perempuan"`, `gender_source: "manual"`, saran perawatan wanita tampil. |
| Request tanpa file gambar | `POST /predict` kosong | `400 Bad Request` | JSON error: `"File gambar dengan key 'image' wajib dikirim."` |

---

## 3. Pengujian Aplikasi Android (`mobile_app`)

### A. Pengujian APK v1.0.0 di Perangkat Fisik
- **Perangkat Uji**: Samsung Galaxy A24 (`SM_A245F`, serial `RR8WB00X13Y`) melalui `adb install -r app-release.apk`.
- **Koneksi Jaringan**: Terhubung via Wi-Fi lokal ke server Flask (`http://192.168.1.128:5000`).
- **Hasil**: Aplikasi terpasang, menu **Pengaturan Server** dan **Tes Koneksi** berhasil terhubung ke endpoint `/health`, dan analisis foto wajah berjalan.

### B. Status Pembaruan Aplikasi Offline TFLite pada Branch `farhanzzz`
Model Keras telah dikonversi menjadi TensorFlow Lite (`mobile_app/assets/models/skin_disease_mobilenetv2.tflite`, **8,52 MB**, input `[1, 224, 224, 3]` `float32`, output `[1, 6]` `float32`). Uji komparasi pada sampel 6 kelas menunjukkan hasil prediksi **100% identik** antara model Keras dan TFLite dengan selisih probabilitas maksimum **`7.21e-06`**.

Pada [`mobile_app/lib/main.dart`](../mobile_app/lib/main.dart), [`mobile_app/lib/services/skin_classifier.dart`](../mobile_app/lib/services/skin_classifier.dart), dan [`mobile_app/pubspec.yaml`](../mobile_app/pubspec.yaml) telah diimplementasikan:
- Inferensi *on-device* (100% *offline* tanpa server) menggunakan `tflite_flutter` (`^0.12.1`) + `image` (`^4.13.1`).
- *Auto face-cropping* dan *bounding box* langsung di perangkat menggunakan `google_mlkit_face_detection` (`^1.0.3`), dengan *fallback* ke mode *close-up*.
- Tombol **Reset** foto dan hasil analisis.
- Banner peringatan *low-confidence* (`< 55%`).
- Daftar **Riwayat Pemeriksaan Terakhir** (maksimal 10 entri, tersimpan lokal via `shared_preferences`).

> **Catatan Verifikasi:** Kode Flutter pada branch `farhanzzz` telah lulus `flutter test` (`All tests passed!`, 1 test widget), `flutter analyze` (0 error), dan berhasil di-compile menjadi APK rilis offline (`mobile_app/build/app/outputs/flutter-apk/app-release.apk`, **105,5 MB**) dengan Flutter `3.50.1` / Dart `3.14.0` menggunakan flag `--android-skip-build-dependency-validation`. Pengujian interaktif langsung pada perangkat fisik untuk mode offline TFLite siap dilakukan setelah APK ter-install di perangkat.
