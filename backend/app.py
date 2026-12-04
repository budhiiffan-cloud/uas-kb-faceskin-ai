import base64
import io
import json
import os
import tempfile
import zipfile

import cv2
import numpy as np
import tensorflow as tf
from flask import Flask, jsonify, request
from flask_cors import CORS
from PIL import Image, ImageOps

app = Flask(__name__)
CORS(app)

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
MODEL_PATH = os.path.join(BASE_DIR, "skin_disease_mobilenetv2.keras")
GENDER_PROTO = os.path.join(BASE_DIR, "models", "gender_deploy.prototxt")
GENDER_MODEL = os.path.join(BASE_DIR, "models", "gender_net.caffemodel")
IMG_SIZE = (224, 224)
LOW_CONFIDENCE_THRESHOLD = 55.0

# Mean RGB/BGR standar model GilLevi GenderNet
GENDER_MEAN_VALUES = (78.4263377603, 87.7689143744, 114.895847746)
GENDER_LABELS = ["pria", "wanita"]

# Urutan kelas harus persis sama dengan urutan label saat training di Colab
CLASS_NAMES = [
    "Eczema",
    "Herpes",
    "Rosacea",
    "acne",
    "dark_spots or Hyperpigmentation",
    "normal",
]

CLASS_INFO = {
    "Eczema": {
        "display_name": "Eksim (Eczema)",
        "severity": "Perlu Perhatian",
        "description": "Peradangan kulit yang ditandai kemerahan, kering, gatal, atau bersisik pada area wajah.",
        "care_pria": "Gunakan pembersih wajah lembut bebas pewangi, hindari mencukur langsung di area meradang, dan oleskan pelembap hypoallergenic.",
        "care_wanita": "Hentikan sementara pemakaian skincare eksfoliasi/makeup berat di area ruam, gunakan pelembap ceramide yang lembut.",
        "care_umum": "Gunakan pembersih wajah lembut bebas pewangi dan pelembap hypoallergenic, serta hindari menggaruk area meradang.",
        "medical_note": "Jika terasa sangat gatal, melepuh, atau meluas, segera konsultasikan ke dokter spesialis kulit (Sp.DVE / Sp.KK).",
    },
    "Herpes": {
        "display_name": "Herpes",
        "severity": "Segera Konsultasi",
        "description": "Infeksi virus yang umumnya muncul sebagai bintil berkelompok berisi cairan, terutama di sekitar bibir atau wajah.",
        "care_pria": "Jangan memencet atau menggaruk bintil, jaga kebersihan tangan, dan hindari berbagi handuk atau alat cukur.",
        "care_wanita": "Hindari menyentuh area bintil lalu menyentuh mata, hentikan penggunaan lipstik/kosmetik di area terinfeksi.",
        "care_umum": "Jangan menyentuh atau memencet bintil, jaga kebersihan tangan, dan hindari berbagi handuk dengan orang lain.",
        "medical_note": "Sangat disarankan segera memeriksakan diri ke dokter untuk mendapatkan antivirus yang tepat.",
    },
    "Rosacea": {
        "display_name": "Rosacea (Kemerahan Kronis)",
        "severity": "Perlu Perhatian",
        "description": "Kondisi kulit kronis yang menyebabkan kemerahan persisten pada pipi, hidung, dagu, atau dahi, kadang disertai pembuluh darah halus.",
        "care_pria": "Gunakan sunscreen SPF 30+ setiap pagi, hindari air panas saat mencuci muka, serta kurangi pemicu seperti makanan pedas.",
        "care_wanita": "Pilih skincare khusus kulit sensitif bebas alkohol/parfum, wajib gunakan sunscreen fisik (zinc/titanium) setiap hari.",
        "care_umum": "Gunakan sunscreen SPF 30+ setiap pagi, pilih produk bebas alkohol/pewangi, dan hindari paparan panas berlebih.",
        "medical_note": "Konsultasikan ke dokter kulit jika kemerahan disertai rasa terbakar atau benjolan yang menetap.",
    },
    "acne": {
        "display_name": "Jerawat (Acne)",
        "severity": "Ringan - Sedang",
        "description": "Peradangan folikel rambut dan kelenjar minyak yang menimbulkan komedo, papula, atau pustula pada wajah.",
        "care_pria": "Cuci wajah 2x sehari dengan facial wash lembut, jangan memencet jerawat, dan jaga kebersihan sarung bantal serta helm.",
        "care_wanita": "Gunakan produk non-comedogenic, bersihkan makeup secara tuntas (double cleansing), dan hindari memencet jerawat.",
        "care_umum": "Cuci wajah 2x sehari dengan pembersih non-comedogenic, hindari memencet jerawat, dan jaga kebersihan sarung bantal.",
        "medical_note": "Jika jerawat meradang parah (nodul/kistik) atau meninggalkan bekas, konsultasikan ke dokter kulit.",
    },
    "dark_spots or Hyperpigmentation": {
        "display_name": "Flek Hitam / Hiperpigmentasi",
        "severity": "Ringan",
        "description": "Penggelapan area kulit tertentu akibat produksi melanin berlebih, sering dipicu paparan sinar UV atau bekas jerawat.",
        "care_pria": "Wajib gunakan sunscreen minimal SPF 30 setiap beraktivitas di luar ruangan agar flek tidak semakin gelap.",
        "care_wanita": "Rutin gunakan sunscreen tiap pagi dan ulangi tiap 3–4 jam bila di luar ruangan; hindari produk pemutih tanpa izin BPOM.",
        "care_umum": "Gunakan sunscreen minimal SPF 30 setiap hari agar flek tidak semakin gelap dan hindari produk pencerah tanpa izin BPOM.",
        "medical_note": "Jika bercak berubah bentuk, ukuran, atau warna dengan cepat, periksakan ke dokter kulit.",
    },
    "normal": {
        "display_name": "Kulit Wajah Normal / Sehat",
        "severity": "Sehat",
        "description": "Tidak terdeteksi tanda penyakit kulit wajah yang signifikan pada citra yang diperiksa.",
        "care_pria": "Pertahankan kebersihan wajah dengan mencuci muka 2x sehari, gunakan pelembap ringan dan sunscreen saat beraktivitas.",
        "care_wanita": "Pertahankan rutinitas dasar: pembersih lembut, pelembap sesuai jenis kulit, dan sunscreen setiap pagi.",
        "care_umum": "Pertahankan kebersihan wajah, gunakan pelembap sesuai jenis kulit, dan aplikasikan sunscreen setiap pagi.",
        "medical_note": "Tetap perhatikan perubahan kondisi kulit jika muncul keluhan baru di kemudian hari.",
    },
}


def _strip_quantization_config(obj):
    if isinstance(obj, dict):
        obj.pop("quantization_config", None)
        for v in obj.values():
            _strip_quantization_config(v)
    elif isinstance(obj, list):
        for item in obj:
            _strip_quantization_config(item)


def load_keras_model(model_path: str):
    try:
        return tf.keras.models.load_model(model_path, compile=False)
    except Exception as exc:
        if "quantization_config" not in str(exc):
            raise
        with tempfile.TemporaryDirectory() as tmpdir:
            patched_path = os.path.join(tmpdir, "patched_model.keras")
            with zipfile.ZipFile(model_path, "r") as zin, zipfile.ZipFile(
                patched_path, "w", zipfile.ZIP_DEFLATED
            ) as zout:
                for item in zin.infolist():
                    data = zin.read(item.filename)
                    if item.filename == "config.json":
                        cfg = json.loads(data.decode("utf-8"))
                        _strip_quantization_config(cfg)
                        data = json.dumps(cfg).encode("utf-8")
                    zout.writestr(item, data)
            return tf.keras.models.load_model(patched_path, compile=False)


print(f"Memuat model penyakit kulit dari: {MODEL_PATH}")
model = load_keras_model(MODEL_PATH)
face_cascade = cv2.CascadeClassifier(
    cv2.data.haarcascades + "haarcascade_frontalface_default.xml"
)
gender_net = (
    cv2.dnn.readNetFromCaffe(GENDER_PROTO, GENDER_MODEL)
    if os.path.exists(GENDER_PROTO) and os.path.exists(GENDER_MODEL)
    else None
)
print(f"Model GenderNet aktif: {gender_net is not None}")


def detect_and_crop_face(rgb_image: np.ndarray):
    """Mendeteksi wajah terbesar dengan OpenCV dan mengembalikan crop wajah + bounding box."""
    gray = cv2.cvtColor(rgb_image, cv2.COLOR_RGB2GRAY)
    faces = face_cascade.detectMultiScale(
        gray,
        scaleFactor=1.1,
        minNeighbors=5,
        minSize=(60, 60),
    )

    if len(faces) == 0:
        return rgb_image, False, None

    x, y, w, h = max(faces, key=lambda b: b[2] * b[3])
    img_h, img_w = rgb_image.shape[:2]
    pad_w = int(w * 0.12)
    pad_h = int(h * 0.12)

    x1 = max(0, x - pad_w)
    y1 = max(0, y - pad_h)
    x2 = min(img_w, x + w + pad_w)
    y2 = min(img_h, y + h + pad_h)

    cropped = rgb_image[y1:y2, x1:x2]
    bbox = {"x": int(x1), "y": int(y1), "w": int(x2 - x1), "h": int(y2 - y1)}
    return cropped, True, bbox


def detect_gender(rgb_face: np.ndarray):
    """Mendeteksi jenis kelamin (pria/wanita) dari area wajah menggunakan OpenCV DNN."""
    if gender_net is None:
        return "umum", 0.0

    bgr_face = cv2.cvtColor(rgb_face, cv2.COLOR_RGB2BGR)
    blob = cv2.dnn.blobFromImage(
        bgr_face,
        scalefactor=1.0,
        size=(227, 227),
        mean=GENDER_MEAN_VALUES,
        swapRB=False,
    )
    gender_net.setInput(blob)
    preds = gender_net.forward()[0]
    idx = int(np.argmax(preds))
    return GENDER_LABELS[idx], round(float(preds[idx]) * 100.0, 2)


def encode_annotated_image(rgb_image: np.ndarray, bbox, label_text: str) -> str:
    """Menggambar bounding box (bila ada) dan mengembalikan base64 JPEG."""
    annotated = rgb_image.copy()
    if bbox is not None:
        img_h, img_w = annotated.shape[:2]
        x, y, w, h = bbox["x"], bbox["y"], bbox["w"], bbox["h"]
        thickness = max(2, min(img_h, img_w) // 180)
        cv2.rectangle(annotated, (x, y), (x + w, y + h), (16, 185, 129), thickness)

        font_scale = max(0.45, min(img_h, img_w) / 850.0)
        text_thickness = max(1, thickness - 1)
        (text_w, text_h), baseline = cv2.getTextSize(
            label_text, cv2.FONT_HERSHEY_SIMPLEX, font_scale, text_thickness
        )
        pad_x = 8
        pad_y = 6
        box_w = min(img_w, text_w + pad_x * 2)
        box_h = text_h + baseline + pad_y * 2

        box_x = max(0, min(x, img_w - box_w))
        box_y = y - box_h if y - box_h >= 0 else min(max(0, y), max(0, img_h - box_h))

        cv2.rectangle(
            annotated,
            (box_x, box_y),
            (box_x + box_w, box_y + box_h),
            (16, 185, 129),
            -1,
        )
        cv2.putText(
            annotated,
            label_text,
            (box_x + pad_x, box_y + pad_y + text_h),
            cv2.FONT_HERSHEY_SIMPLEX,
            font_scale,
            (255, 255, 255),
            text_thickness,
            cv2.LINE_AA,
        )

    pil_img = Image.fromarray(annotated)
    pil_img.thumbnail((720, 720))
    buf = io.BytesIO()
    pil_img.save(buf, format="JPEG", quality=85)
    return base64.b64encode(buf.getvalue()).decode("utf-8")


@app.route("/health", methods=["GET"])
def health():
    return jsonify(
        {
            "status": "ok",
            "model_loaded": model is not None,
            "gender_model_loaded": gender_net is not None,
            "classes": CLASS_NAMES,
        }
    )


@app.route("/predict", methods=["POST"])
def predict():
    if "image" not in request.files:
        return jsonify({"error": "File gambar dengan key 'image' wajib dikirim."}), 400

    file = request.files["image"]
    try:
        pil_img = Image.open(file.stream)
        pil_img = ImageOps.exif_transpose(pil_img).convert("RGB")
        rgb_img = np.array(pil_img)
    except Exception as exc:
        return jsonify({"error": f"Gagal membaca gambar: {exc}"}), 400

    target_crop, face_detected, bbox = detect_and_crop_face(rgb_img)

    gender_param = (request.form.get("gender") or "auto").strip().lower()
    if gender_param in ("pria", "wanita"):
        detected_gender = gender_param
        gender_confidence = 100.0
        gender_source = "manual"
    elif face_detected:
        detected_gender, gender_confidence = detect_gender(target_crop)
        gender_source = "auto"
    else:
        detected_gender, gender_confidence = "umum", 0.0
        gender_source = "fallback"

    resized = Image.fromarray(target_crop).resize(IMG_SIZE, Image.Resampling.BILINEAR)
    # Layer Rescaling sudah tertanam di dalam model MobileNetV2, jadi rentang piksel tetap 0..255
    input_tensor = np.expand_dims(np.array(resized, dtype=np.float32), axis=0)

    preds = model.predict(input_tensor, verbose=0)[0]
    pred_idx = int(np.argmax(preds))
    pred_class = CLASS_NAMES[pred_idx]
    confidence = float(preds[pred_idx]) * 100.0
    is_low_confidence = confidence < LOW_CONFIDENCE_THRESHOLD

    confidence_warning = None
    if is_low_confidence:
        if face_detected:
            confidence_warning = (
                "Keyakinan model rendah (< 55%). Coba ambil ulang foto wajah "
                "dengan pencahayaan lebih terang dan fokus yang jelas."
            )
        else:
            confidence_warning = (
                "Wajah tidak terdeteksi dan keyakinan model rendah (< 55%). "
                "Pastikan foto menampilkan area kulit wajah secara jelas dalam cahaya cukup."
            )

    info = CLASS_INFO[pred_class]
    if detected_gender == "pria":
        care_tip = info["care_pria"]
        gender_display = "Laki-laki"
    elif detected_gender == "wanita":
        care_tip = info["care_wanita"]
        gender_display = "Perempuan"
    else:
        care_tip = info["care_umum"]
        gender_display = "Umum (Close-up)"

    probabilities = [
        {
            "class": cls,
            "display_name": CLASS_INFO[cls]["display_name"],
            "confidence": round(float(preds[i]) * 100.0, 2),
        }
        for i, cls in enumerate(CLASS_NAMES)
    ]
    probabilities.sort(key=lambda item: item["confidence"], reverse=True)

    box_label = (
        f"{gender_display} | {info['display_name']} ({confidence:.1f}%)"
        if face_detected
        else f"{info['display_name']} ({confidence:.1f}%)"
    )
    annotated_b64 = encode_annotated_image(rgb_img, bbox, box_label)

    return jsonify(
        {
            "predicted_class": pred_class,
            "display_name": info["display_name"],
            "confidence": round(confidence, 2),
            "low_confidence": is_low_confidence,
            "confidence_warning": confidence_warning,
            "severity": info["severity"],
            "description": info["description"],
            "care_recommendation": care_tip,
            "medical_note": info["medical_note"],
            "disclaimer": "Hasil ini merupakan skrining awal berbasis AI dan bukan pengganti diagnosis dokter.",
            "gender": detected_gender,
            "gender_display": gender_display,
            "gender_confidence": gender_confidence,
            "gender_source": gender_source,
            "face_detected": face_detected,
            "bbox": bbox,
            "annotated_image": annotated_b64,
            "probabilities": probabilities,
        }
    )


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=False)
