import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

class DiseaseMetadata {
  const DiseaseMetadata({
    required this.className,
    required this.displayName,
    required this.severity,
    required this.description,
    required this.careRecommendation,
    required this.medicalNote,
  });

  final String className;
  final String displayName;
  final String severity;
  final String description;
  final String careRecommendation;
  final String medicalNote;
}

class ClassProbability {
  const ClassProbability({
    required this.className,
    required this.displayName,
    required this.confidence,
  });

  final String className;
  final String displayName;
  final double confidence;
}

class SkinAnalysisResult {
  const SkinAnalysisResult({
    required this.predictedClass,
    required this.displayName,
    required this.confidence,
    required this.lowConfidence,
    required this.confidenceWarning,
    required this.severity,
    required this.description,
    required this.careRecommendation,
    required this.medicalNote,
    required this.disclaimer,
    required this.faceDetected,
    required this.bbox,
    required this.uprightImageBytes,
    required this.imageWidth,
    required this.imageHeight,
    required this.probabilities,
  });

  final String predictedClass;
  final String displayName;
  final double confidence;
  final bool lowConfidence;
  final String? confidenceWarning;
  final String severity;
  final String description;
  final String careRecommendation;
  final String medicalNote;
  final String disclaimer;
  final bool faceDetected;
  final Rect? bbox;
  final Uint8List uprightImageBytes;
  final int imageWidth;
  final int imageHeight;
  final List<ClassProbability> probabilities;
}

class _PreparedImageData {
  const _PreparedImageData({
    required this.uprightJpegBytes,
    required this.width,
    required this.height,
  });

  final Uint8List uprightJpegBytes;
  final int width;
  final int height;
}

class SkinClassifierService {
  static const String modelAssetPath =
      'assets/models/skin_disease_mobilenetv2.tflite';
  static const int inputSize = 224;
  static const double lowConfidenceThreshold = 55.0;
  static const String medicalDisclaimer =
      'Hasil ini merupakan skrining awal berbasis AI dan bukan pengganti diagnosis dokter.';

  // Urutan kelas harus persis sama dengan urutan label saat training model.
  static const List<DiseaseMetadata> classMetadata = [
    DiseaseMetadata(
      className: 'Eczema',
      displayName: 'Eksim (Eczema)',
      severity: 'Perlu Perhatian',
      description:
          'Peradangan kulit yang ditandai kemerahan, kering, gatal, atau bersisik pada area wajah.',
      careRecommendation:
          'Gunakan pembersih wajah lembut bebas pewangi dan pelembap hypoallergenic, serta hindari menggaruk atau memakai produk eksfoliasi di area meradang.',
      medicalNote:
          'Jika terasa sangat gatal, melepuh, atau meluas, segera konsultasikan ke dokter spesialis kulit (Sp.DVE / Sp.KK).',
    ),
    DiseaseMetadata(
      className: 'Herpes',
      displayName: 'Herpes',
      severity: 'Segera Konsultasi',
      description:
          'Infeksi virus yang umumnya muncul sebagai bintil berkelompok berisi cairan, terutama di sekitar bibir atau wajah.',
      careRecommendation:
          'Jangan menyentuh atau memencet bintil, jaga kebersihan tangan, hentikan pemakaian kosmetik di area terinfeksi, dan hindari berbagi handuk.',
      medicalNote:
          'Sangat disarankan segera memeriksakan diri ke dokter untuk mendapatkan antivirus yang tepat.',
    ),
    DiseaseMetadata(
      className: 'Rosacea',
      displayName: 'Rosacea (Kemerahan Kronis)',
      severity: 'Perlu Perhatian',
      description:
          'Kondisi kulit kronis yang menyebabkan kemerahan persisten pada pipi, hidung, dagu, atau dahi, kadang disertai pembuluh darah halus.',
      careRecommendation:
          'Gunakan sunscreen SPF 30+ setiap pagi, pilih produk bebas alkohol atau pewangi, dan hindari paparan panas berlebih.',
      medicalNote:
          'Konsultasikan ke dokter kulit jika kemerahan disertai rasa terbakar atau benjolan yang menetap.',
    ),
    DiseaseMetadata(
      className: 'acne',
      displayName: 'Jerawat (Acne)',
      severity: 'Ringan - Sedang',
      description:
          'Peradangan folikel rambut dan kelenjar minyak yang menimbulkan komedo, papula, atau pustula pada wajah.',
      careRecommendation:
          'Cuci wajah 2x sehari dengan pembersih non-comedogenic, hindari memencet jerawat, dan jaga kebersihan sarung bantal.',
      medicalNote:
          'Jika jerawat meradang parah (nodul atau kistik) atau meninggalkan bekas, konsultasikan ke dokter kulit.',
    ),
    DiseaseMetadata(
      className: 'dark_spots or Hyperpigmentation',
      displayName: 'Flek Hitam / Hiperpigmentasi',
      severity: 'Ringan',
      description:
          'Penggelapan area kulit tertentu akibat produksi melanin berlebih, sering dipicu paparan sinar UV atau bekas jerawat.',
      careRecommendation:
          'Gunakan sunscreen minimal SPF 30 setiap hari agar flek tidak semakin gelap dan hindari produk pencerah tanpa izin BPOM.',
      medicalNote:
          'Jika bercak berubah bentuk, ukuran, atau warna dengan cepat, periksakan ke dokter kulit.',
    ),
    DiseaseMetadata(
      className: 'normal',
      displayName: 'Kulit Wajah Normal / Sehat',
      severity: 'Sehat',
      description:
          'Tidak terdeteksi tanda penyakit kulit wajah yang signifikan pada citra yang diperiksa.',
      careRecommendation:
          'Pertahankan kebersihan wajah, gunakan pelembap sesuai jenis kulit, dan aplikasikan sunscreen setiap pagi.',
      medicalNote:
          'Tetap perhatikan perubahan kondisi kulit jika muncul keluhan baru di kemudian hari.',
    ),
  ];

  Interpreter? _interpreter;
  FaceDetector? _faceDetector;

  Future<void> _ensureInitialized() async {
    _interpreter ??= await Interpreter.fromAsset(modelAssetPath);
    _faceDetector ??= FaceDetector(
      options: FaceDetectorOptions(
        performanceMode: FaceDetectorMode.accurate,
        minFaceSize: 0.15,
      ),
    );
  }

  Future<SkinAnalysisResult> analyze(File imageFile) async {
    await _ensureInitialized();

    final rawBytes = await imageFile.readAsBytes();
    final prepared = await Isolate.run(() => _bakeUprightImage(rawBytes));

    Rect? paddedBbox;
    bool faceDetected = false;

    final tempFile = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}'
      'faceskin_upright_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    try {
      await tempFile.writeAsBytes(prepared.uprightJpegBytes, flush: true);
      final inputImage = InputImage.fromFilePath(tempFile.path);
      final faces = await _faceDetector!.processImage(inputImage);

      if (faces.isNotEmpty) {
        faces.sort((a, b) {
          final areaA = a.boundingBox.width * a.boundingBox.height;
          final areaB = b.boundingBox.width * b.boundingBox.height;
          return areaB.compareTo(areaA);
        });

        final box = faces.first.boundingBox;
        final padW = box.width * 0.12;
        final padH = box.height * 0.12;

        final x1 = (box.left - padW).clamp(0.0, prepared.width.toDouble());
        final y1 = (box.top - padH).clamp(0.0, prepared.height.toDouble());
        final x2 = (box.right + padW).clamp(0.0, prepared.width.toDouble());
        final y2 = (box.bottom + padH).clamp(0.0, prepared.height.toDouble());

        if (x2 - x1 >= 20 && y2 - y1 >= 20) {
          paddedBbox = Rect.fromLTRB(x1, y1, x2, y2);
          faceDetected = true;
        }
      }
    } finally {
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
    }

    final cropLeft = paddedBbox?.left.round() ?? 0;
    final cropTop = paddedBbox?.top.round() ?? 0;
    final cropWidth =
        paddedBbox != null ? (paddedBbox.width).round() : prepared.width;
    final cropHeight =
        paddedBbox != null ? (paddedBbox.height).round() : prepared.height;

    final floatInput = await Isolate.run(
      () => _buildInputTensor(
        prepared.uprightJpegBytes,
        cropLeft,
        cropTop,
        cropWidth,
        cropHeight,
      ),
    );

    final output = List.generate(
      1,
      (_) => List<double>.filled(classMetadata.length, 0.0),
    );
    _interpreter!.run(floatInput.buffer.asUint8List(), output);

    final scores = output[0];
    int bestIdx = 0;
    for (int i = 1; i < scores.length; i++) {
      if (scores[i] > scores[bestIdx]) {
        bestIdx = i;
      }
    }

    final bestMeta = classMetadata[bestIdx];
    final confidence = scores[bestIdx] * 100.0;
    final lowConfidence = confidence < lowConfidenceThreshold;

    String? warning;
    if (lowConfidence) {
      warning = faceDetected
          ? 'Keyakinan model rendah (< 55%). Coba ambil ulang foto wajah dengan pencahayaan lebih terang dan fokus yang jelas.'
          : 'Wajah tidak terdeteksi dan keyakinan model rendah (< 55%). Pastikan foto menampilkan area kulit wajah secara jelas dalam cahaya cukup.';
    }

    final probabilities = <ClassProbability>[
      for (int i = 0; i < classMetadata.length; i++)
        ClassProbability(
          className: classMetadata[i].className,
          displayName: classMetadata[i].displayName,
          confidence: scores[i] * 100.0,
        ),
    ]..sort((a, b) => b.confidence.compareTo(a.confidence));

    return SkinAnalysisResult(
      predictedClass: bestMeta.className,
      displayName: bestMeta.displayName,
      confidence: confidence,
      lowConfidence: lowConfidence,
      confidenceWarning: warning,
      severity: bestMeta.severity,
      description: bestMeta.description,
      careRecommendation: bestMeta.careRecommendation,
      medicalNote: bestMeta.medicalNote,
      disclaimer: medicalDisclaimer,
      faceDetected: faceDetected,
      bbox: paddedBbox,
      uprightImageBytes: prepared.uprightJpegBytes,
      imageWidth: prepared.width,
      imageHeight: prepared.height,
      probabilities: probabilities,
    );
  }

  static _PreparedImageData _bakeUprightImage(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      throw const FormatException('Gagal membaca file gambar.');
    }
    final upright = img.bakeOrientation(decoded);
    final jpeg = Uint8List.fromList(img.encodeJpg(upright, quality: 92));
    return _PreparedImageData(
      uprightJpegBytes: jpeg,
      width: upright.width,
      height: upright.height,
    );
  }

  static Float32List _buildInputTensor(
    Uint8List uprightJpegBytes,
    int cropX,
    int cropY,
    int cropW,
    int cropH,
  ) {
    final full = img.decodeJpg(uprightJpegBytes)!;
    final cropped = (cropX == 0 &&
            cropY == 0 &&
            cropW == full.width &&
            cropH == full.height)
        ? full
        : img.copyCrop(full, x: cropX, y: cropY, width: cropW, height: cropH);

    final resized = img.copyResize(
      cropped,
      width: inputSize,
      height: inputSize,
      interpolation: img.Interpolation.linear,
    );

    // Layer Rescaling sudah tertanam di dalam model MobileNetV2, jadi rentang piksel tetap 0..255.
    final buffer = Float32List(1 * inputSize * inputSize * 3);
    int idx = 0;
    for (int y = 0; y < inputSize; y++) {
      for (int x = 0; x < inputSize; x++) {
        final pixel = resized.getPixel(x, y);
        buffer[idx++] = pixel.r.toDouble();
        buffer[idx++] = pixel.g.toDouble();
        buffer[idx++] = pixel.b.toDouble();
      }
    }
    return buffer;
  }

  void dispose() {
    _interpreter?.close();
    _faceDetector?.close();
  }
}
