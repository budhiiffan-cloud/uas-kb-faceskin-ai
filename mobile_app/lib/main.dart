import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  static const String _defaultServerUrl = 'http://192.168.1.41:5000';
  static const String _prefServerUrlKey = 'server_url';
  static const String _prefHistoryKey = 'scan_history';
  static const int _maxHistoryItems = 10;

  final ImagePicker _picker = ImagePicker();
  String _serverUrl = _defaultServerUrl;
  String _selectedGenderMode = 'auto';

  File? _selectedImage;
  bool _isLoading = false;
  String? _errorMessage;
  Map<String, dynamic>? _predictionResult;
  List<Map<String, dynamic>> _scanHistory = [];

  String get _baseUrl => _serverUrl.trim().replaceAll(RegExp(r'/+$'), '');

  @override
  void initState() {
    super.initState();
    _loadSavedPreferences();
  }

  Future<void> _loadSavedPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUrl = prefs.getString(_prefServerUrlKey);
      final savedHistoryRaw = prefs.getString(_prefHistoryKey);

      if (!mounted) return;
      setState(() {
        if (savedUrl != null && savedUrl.trim().isNotEmpty) {
          _serverUrl = savedUrl.trim();
        }
        if (savedHistoryRaw != null && savedHistoryRaw.isNotEmpty) {
          final decoded = jsonDecode(savedHistoryRaw) as List<dynamic>;
          _scanHistory = decoded
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList();
        }
      });
    } catch (_) {
      // Abaikan jika penyimpanan lokal belum siap pada environment pengujian.
    }
  }

  Future<void> _saveServerUrl(String url) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefServerUrlKey, url);
    } catch (_) {
      // Tetap simpan di memori sesi bila SharedPreferences gagal diakses.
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

  Future<void> _addHistoryEntry(Map<String, dynamic> result) async {
    final now = DateTime.now();
    final formattedTime =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final entry = <String, dynamic>{
      'timestamp': formattedTime,
      'display_name': result['display_name'] ?? '-',
      'confidence': (result['confidence'] as num?)?.toDouble() ?? 0.0,
      'severity': result['severity'] ?? '-',
      'gender_display': result['gender_display'] ?? 'Umum',
      'face_detected': result['face_detected'] == true,
      'low_confidence': result['low_confidence'] == true,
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
      _predictionResult = null;
      _errorMessage = null;
    });
  }

  Future<void> _openServerSettingsDialog() async {
    final controller = TextEditingController(text: _serverUrl);
    String? testStatus;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Pengaturan Server AI'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: controller,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Alamat Server Flask',
                      hintText: _defaultServerUrl,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (testStatus != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      testStatus!,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: testStatus!.startsWith('Terhubung')
                            ? const Color(0xFF059669)
                            : const Color(0xFFDC2626),
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () async {
                    final url =
                        controller.text.trim().replaceAll(RegExp(r'/+$'), '');
                    final uri = Uri.tryParse('$url/health');
                    if (url.isEmpty || uri == null || !uri.hasScheme) {
                      setDialogState(() {
                        testStatus =
                            'Masukkan alamat lengkap, contoh: http://192.168.1.10:5000';
                      });
                      return;
                    }

                    setDialogState(() {
                      testStatus = 'Memeriksa koneksi...';
                    });
                    try {
                      final res = await http
                          .get(uri)
                          .timeout(const Duration(seconds: 5));
                      setDialogState(() {
                        testStatus = res.statusCode == 200
                            ? 'Terhubung ke server AI'
                            : 'Server merespons (${res.statusCode})';
                      });
                    } catch (_) {
                      setDialogState(() {
                        testStatus = 'Gagal terhubung ke server.';
                      });
                    }
                  },
                  child: const Text('Tes Koneksi'),
                ),
                FilledButton(
                  onPressed: () async {
                    final cleaned = controller.text.trim();
                    if (cleaned.isEmpty) {
                      setDialogState(() {
                        testStatus = 'Alamat server tidak boleh kosong.';
                      });
                      return;
                    }
                    setState(() {
                      _serverUrl = cleaned;
                    });
                    await _saveServerUrl(cleaned);
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                    }
                  },
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );
    controller.dispose();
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
        _predictionResult = null;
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

    final uri = Uri.tryParse('$_baseUrl/predict');
    if (_baseUrl.isEmpty || uri == null || !uri.hasScheme) {
      setState(() {
        _errorMessage =
            'Alamat server belum valid. Periksa pengaturan server di pojok kanan atas.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _predictionResult = null;
    });

    try {
      final request = http.MultipartRequest('POST', uri)
        ..fields['gender'] = _selectedGenderMode
        ..files.add(
          await http.MultipartFile.fromPath('image', _selectedImage!.path),
        );

      final streamed = await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamed);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        setState(() {
          _predictionResult = decoded;
        });
        await _addHistoryEntry(decoded);
      } else {
        setState(() {
          _errorMessage =
              'Gagal memproses (${response.statusCode}): ${response.body}';
        });
      }
    } catch (_) {
      setState(() {
        _errorMessage =
            'Tidak dapat menghubungi server AI. Pastikan laptop dan HP terhubung di jaringan Wi-Fi yang sama.';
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
        actions: [
          IconButton(
            onPressed: _openServerSettingsDialog,
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Pengaturan Server',
          ),
        ],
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
                    ? 'Mendeteksi Wajah & Kondisi Kulit...'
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
            if (_predictionResult != null) ...[
              const SizedBox(height: 18),
              _buildResultCard(_predictionResult!),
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
        _selectedImage != null || _predictionResult != null;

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
              'Sistem mendeteksi wajah dan kondisi kulit. Profil perawatan dapat dipilih otomatis atau manual.',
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
            const Text(
              'Profil Perawatan (Gender)',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment<String>(
                  value: 'auto',
                  label: Text('Otomatis'),
                  icon: Icon(Icons.auto_fix_high, size: 16),
                ),
                ButtonSegment<String>(
                  value: 'pria',
                  label: Text('Pria'),
                  icon: Icon(Icons.male, size: 16),
                ),
                ButtonSegment<String>(
                  value: 'wanita',
                  label: Text('Wanita'),
                  icon: Icon(Icons.female, size: 16),
                ),
              ],
              selected: {_selectedGenderMode},
              onSelectionChanged: _isLoading
                  ? null
                  : (selection) {
                      setState(() {
                        _selectedGenderMode = selection.first;
                      });
                    },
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

  Widget _buildResultCard(Map<String, dynamic> result) {
    final String displayName = result['display_name'] ?? '-';
    final double confidence = (result['confidence'] as num?)?.toDouble() ?? 0.0;
    final bool lowConfidence = result['low_confidence'] == true;
    final String? confidenceWarning = result['confidence_warning'] as String?;
    final String severity = result['severity'] ?? '-';
    final String description = result['description'] ?? '-';
    final String care = result['care_recommendation'] ?? '-';
    final String medicalNote = result['medical_note'] ?? '-';
    final String disclaimer = result['disclaimer'] ?? '';
    final bool faceDetected = result['face_detected'] == true;
    final String genderDisplay = result['gender_display'] ?? 'Umum';
    final double genderConf =
        (result['gender_confidence'] as num?)?.toDouble() ?? 0.0;
    final String gender = result['gender'] ?? 'umum';
    final String genderSource = result['gender_source'] ?? 'auto';
    final String? annotatedB64 = result['annotated_image'] as String?;
    final List probs = (result['probabilities'] as List?) ?? [];

    final String genderChipLabel;
    if (genderSource == 'manual') {
      genderChipLabel = 'Profil Dipilih: $genderDisplay';
    } else if (faceDetected && genderConf > 0) {
      genderChipLabel =
          'Terdeteksi: $genderDisplay (${genderConf.toStringAsFixed(1)}%)';
    } else {
      genderChipLabel = 'Profil: $genderDisplay';
    }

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
                    displayName,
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
                    color: _severityColor(severity).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    severity,
                    style: TextStyle(
                      color: _severityColor(severity),
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Tingkat Keyakinan Model: ${confidence.toStringAsFixed(2)}%',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F766E),
              ),
            ),
            if (lowConfidence && confidenceWarning != null) ...[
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
                        confidenceWarning,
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
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Chip(
                  avatar: Icon(
                    gender == 'pria'
                        ? Icons.male
                        : gender == 'wanita'
                            ? Icons.female
                            : Icons.face,
                    size: 18,
                    color: const Color(0xFF0D9488),
                  ),
                  label: Text(
                    genderChipLabel,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                Chip(
                  avatar: Icon(
                    faceDetected
                        ? Icons.verified_user
                        : Icons.center_focus_strong,
                    size: 16,
                    color: faceDetected
                        ? const Color(0xFF059669)
                        : const Color(0xFF0284C7),
                  ),
                  label: Text(
                    faceDetected ? 'Bounding Box Aktif' : 'Mode Close-up',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            if (annotatedB64 != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(
                  base64Decode(annotatedB64),
                  fit: BoxFit.contain,
                ),
              ),
            ],
            const Divider(height: 24),
            const Text(
              'Penjelasan Singkat',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 4),
            Text(description, style: const TextStyle(fontSize: 13.5)),
            const SizedBox(height: 12),
            Text(
              'Saran Perawatan Awal ($genderDisplay)',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 4),
            Text(care, style: const TextStyle(fontSize: 13.5)),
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
                    medicalNote,
                    style: const TextStyle(
                        fontSize: 12.5, color: Color(0xFF92400E)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    disclaimer,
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
            ...probs.map((item) {
              final p = (item['confidence'] as num).toDouble();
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
                            item['display_name'] ?? '',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${p.toStringAsFixed(1)}%',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    LinearProgressIndicator(
                      value: (p / 100.0).clamp(0.0, 1.0),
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
                final String genderDisp = item['gender_display'] ?? 'Umum';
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
                                '$time | $genderDisp | $sev',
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
