import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'services/skin_classifier.dart';

void main() {
  runApp(const SkinFaceDetectorApp());
}

class SkinFaceDetectorApp extends StatelessWidget {
  const SkinFaceDetectorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FaceSkin AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0D9488),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const String _prefHistoryKey = 'scan_history';
  static const int _maxHistoryItems = 10;

  final ImagePicker _picker = ImagePicker();
  final SkinClassifierService _classifier = SkinClassifierService();

  File? _selectedImage;
  bool _isLoading = false;
  String? _errorMessage;
  SkinAnalysisResult? _analysisResult;
  List<Map<String, dynamic>> _scanHistory = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _classifier.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedHistoryRaw = prefs.getString(_prefHistoryKey);
      if (!mounted || savedHistoryRaw == null || savedHistoryRaw.isEmpty) {
        return;
      }

      final decoded = jsonDecode(savedHistoryRaw) as List<dynamic>;
      setState(() {
        _scanHistory = decoded
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      });
    } catch (_) {
      // Abaikan jika penyimpanan lokal belum siap pada environment pengujian.
    }
  }

  Future<void> _persistHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefHistoryKey, jsonEncode(_scanHistory));
    } catch (_) {
      // Tetap pertahankan riwayat di sesi aktif bila penyimpanan gagal.
    }
  }

  Future<void> _addHistoryEntry(SkinAnalysisResult result) async {
    final now = DateTime.now();
    final formattedTime =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final entry = <String, dynamic>{
      'timestamp': formattedTime,
      'display_name': result.displayName,
      'confidence': double.parse(result.confidence.toStringAsFixed(2)),
      'severity': result.severity,
      'face_detected': result.faceDetected,
      'low_confidence': result.lowConfidence,
    };

    setState(() {
      _scanHistory = [entry, ..._scanHistory].take(_maxHistoryItems).toList();
    });
    await _persistHistory();
  }

  Future<void> _clearHistory() async {
    setState(() {
      _scanHistory = [];
    });
    await _persistHistory();
  }

  void _resetSelection() {
    setState(() {
      _selectedImage = null;
      _analysisResult = null;
      _errorMessage = null;
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 90,
      );
      if (picked == null) return;

      setState(() {
        _selectedImage = File(picked.path);
        _analysisResult = null;
        _errorMessage = null;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Gagal mengambil gambar: $e';
      });
    }
  }

  Future<void> _analyzeImage() async {
    if (_selectedImage == null) {
      setState(() {
        _errorMessage = 'Silakan pilih atau ambil foto wajah terlebih dahulu.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _analysisResult = null;
    });

    try {
      final result = await _classifier.analyze(_selectedImage!);
      if (!mounted) return;
      setState(() {
        _analysisResult = result;
      });
      await _addHistoryEntry(result);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal menganalisis foto secara lokal: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Color _severityColor(String severity) {
    switch (severity) {
      case 'Sehat':
        return const Color(0xFF059669);
      case 'Segera Konsultasi':
        return const Color(0xFFDC2626);
      case 'Perlu Perhatian':
        return const Color(0xFFD97706);
      default:
        return const Color(0xFF0284C7);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'FaceSkin AI',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF0D9488),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildImageCard(),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _isLoading ? null : _analyzeImage,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0D9488),
                minimumSize: const Size.fromHeight(48),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.biotech_rounded),
              label: Text(
                _isLoading
                    ? 'Menganalisis Wajah & Kondisi Kulit...'
                    : 'Analisis Penyakit Kulit Wajah',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFCA5A5)),
                ),
                child: Text(
                  _errorMessage!,
                  style:
                      const TextStyle(color: Color(0xFF991B1B), fontSize: 13),
                ),
              ),
            ],
            if (_analysisResult != null) ...[
              const SizedBox(height: 18),
              _buildResultCard(_analysisResult!),
            ],
            const SizedBox(height: 18),
            _buildHistoryCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildImageCard() {
    final bool hasImageOrResult =
        _selectedImage != null || _analysisResult != null;

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Foto Wajah',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                ),
                if (hasImageOrResult)
                  TextButton.icon(
                    onPressed: _isLoading ? null : _resetSelection,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      foregroundColor: const Color(0xFFDC2626),
                    ),
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Reset'),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Deteksi wajah dan analisis kondisi kulit berjalan langsung di perangkat (offline TFLite).',
              style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
            ),
            const SizedBox(height: 12),
            Container(
              height: 240,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              clipBehavior: Clip.antiAlias,
              child: _selectedImage == null
                  ? const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.face_retouching_natural,
                          size: 56,
                          color: Color(0xFF64748B),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Belum ada foto wajah dipilih',
                          style: TextStyle(color: Color(0xFF475569)),
                        ),
                      ],
                    )
                  : Image.file(_selectedImage!, fit: BoxFit.contain),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed:
                        _isLoading ? null : () => _pickImage(ImageSource.camera),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                    ),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Kamera'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isLoading
                        ? null
                        : () => _pickImage(ImageSource.gallery),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                    ),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Galeri'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(SkinAnalysisResult result) {
    final String boxLabel =
        '${result.displayName} (${result.confidence.toStringAsFixed(1)}%)';

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.teal.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    result.displayName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _severityColor(result.severity)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    result.severity,
                    style: TextStyle(
                      color: _severityColor(result.severity),
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Tingkat Keyakinan Model: ${result.confidence.toStringAsFixed(2)}%',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F766E),
              ),
            ),
            if (result.lowConfidence && result.confidenceWarning != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFDBA74)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: Color(0xFFC2410C),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        result.confidenceWarning!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF9A3412),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            Chip(
              avatar: Icon(
                result.faceDetected
                    ? Icons.verified_user
                    : Icons.center_focus_strong,
                size: 16,
                color: result.faceDetected
                    ? const Color(0xFF059669)
                    : const Color(0xFF0284C7),
              ),
              label: Text(
                result.faceDetected ? 'Bounding Box Aktif' : 'Mode Close-up',
                style: const TextStyle(fontSize: 12.5),
              ),
              visualDensity: VisualDensity.compact,
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: AspectRatio(
                aspectRatio: result.imageWidth / result.imageHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(
                      result.uprightImageBytes,
                      fit: BoxFit.fill,
                    ),
                    if (result.bbox != null)
                      CustomPaint(
                        painter: _BoundingBoxPainter(
                          bbox: result.bbox!,
                          imageSize: Size(
                            result.imageWidth.toDouble(),
                            result.imageHeight.toDouble(),
                          ),
                          label: boxLabel,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const Divider(height: 24),
            const Text(
              'Penjelasan Singkat',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 4),
            Text(result.description, style: const TextStyle(fontSize: 13.5)),
            const SizedBox(height: 12),
            const Text(
              'Saran Perawatan Awal',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 4),
            Text(
              result.careRecommendation,
              style: const TextStyle(fontSize: 13.5),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.medicalNote,
                    style: const TextStyle(
                        fontSize: 12.5, color: Color(0xFF92400E)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    result.disclaimer,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontStyle: FontStyle.italic,
                      color: Color(0xFF78350F),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Probabilitas Semua Kelas',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 8),
            ...result.probabilities.map((item) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            item.displayName,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${item.confidence.toStringAsFixed(1)}%',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    LinearProgressIndicator(
                      value: (item.confidence / 100.0).clamp(0.0, 1.0),
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryCard() {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Riwayat Pemeriksaan Terakhir',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                ),
                if (_scanHistory.isNotEmpty)
                  TextButton(
                    onPressed: _clearHistory,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 44),
                    ),
                    child: const Text('Hapus'),
                  ),
              ],
            ),
            if (_scanHistory.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Belum ada riwayat pemeriksaan tersimpan.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF475569)),
                ),
              )
            else
              ..._scanHistory.map((item) {
                final String label = item['display_name'] ?? '-';
                final double conf =
                    (item['confidence'] as num?)?.toDouble() ?? 0.0;
                final String time = item['timestamp'] ?? '-';
                final String sev = item['severity'] ?? '-';

                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                label,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$time | $sev',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF475569),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${conf.toStringAsFixed(1)}%',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: Color(0xFF0F766E),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _BoundingBoxPainter extends CustomPainter {
  _BoundingBoxPainter({
    required this.bbox,
    required this.imageSize,
    required this.label,
  });

  final Rect bbox;
  final Size imageSize;
  final String label;

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / imageSize.width;
    final scaleY = size.height / imageSize.height;

    final scaledRect = Rect.fromLTRB(
      bbox.left * scaleX,
      bbox.top * scaleY,
      bbox.right * scaleX,
      bbox.bottom * scaleY,
    );

    final borderPaint = Paint()
      ..color = const Color(0xFF10B981)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    canvas.drawRect(scaledRect, borderPaint);

    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '...',
    )..layout(maxWidth: size.width - 8);

    const padX = 6.0;
    const padY = 4.0;
    final pillW = textPainter.width + padX * 2;
    final pillH = textPainter.height + padY * 2;

    final pillX = scaledRect.left.clamp(0.0, size.width - pillW);
    final pillY = scaledRect.top - pillH >= 0
        ? scaledRect.top - pillH
        : scaledRect.top.clamp(0.0, size.height - pillH);

    final pillRect = Rect.fromLTWH(pillX, pillY, pillW, pillH);
    final bgPaint = Paint()..color = const Color(0xFF10B981);
    canvas.drawRect(pillRect, bgPaint);

    textPainter.paint(canvas, Offset(pillX + padX, pillY + padY));
  }

  @override
  bool shouldRepaint(covariant _BoundingBoxPainter oldDelegate) {
    return oldDelegate.bbox != bbox ||
        oldDelegate.imageSize != imageSize ||
        oldDelegate.label != label;
  }
}
