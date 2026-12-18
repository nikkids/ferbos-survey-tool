// SurveyInputPage (versi modifikasi)

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:uuid/uuid.dart';
import 'project_list_page.dart';
import 'presurvey.dart';

// NEW: Simple static class to hold Odoo authentication credentials.
// TODO: Set these values after your user logs in.
class OdooAuth {
  static String db = 'your_odoo_database_name';
  static String login = 'user@example.com';
  static String password = 'your_password';

  static Map<String, dynamic> get credentials => {
    'db': db,
    'login': login,
    'password': password,
  };
}

const _uuid = Uuid();

// CHANGED: Updated port to 8069 for Odoo and added /api path.
String getBaseUrl() {
  const odooPort = '8069';
  if (kIsWeb) return 'http://localhost:$odooPort/api';
  if (Platform.isAndroid) return 'http://10.0.2.2:$odooPort/api';
  return 'http://localhost:$odooPort/api';
}

class SurveyInputPage extends StatefulWidget {
  final Project? project;
  final Function(Project)? onProjectChanged;
  const SurveyInputPage({Key? key, this.project, this.onProjectChanged})
    : super(key: key);
  @override
  State<SurveyInputPage> createState() => _SurveyInputPageState();
}

class _SurveyInputPageState extends State<SurveyInputPage> {
  final TextEditingController _aiInputController = TextEditingController();
  final TextEditingController _namaController = TextEditingController();
  final TextEditingController _customerController = TextEditingController();
  final TextEditingController _noHpController = TextEditingController();
  final TextEditingController _alamatController = TextEditingController();
  final TextEditingController _googleMapsUrlController =
      TextEditingController();

  late Project _currentProject;

  bool _isLoading = false;
  bool _namaFilled = false;
  bool _customerFilled = false;
  bool _noHpFilled = false;
  bool _alamatFilled = false;
  bool _googleMapsUrlFilled = false;

  final SpeechToText _speechToText = SpeechToText();
  bool _speechEnabled = false;
  bool _isListening = false;
  Timer? _debounce;
  bool _isNewProject = false;
  bool _hasBeenSavedOnce = false;

  @override
  void initState() {
    super.initState();
    _initSpeech();

    _isNewProject =
        widget.project == null || widget.project!.name.trim().isEmpty;

    _currentProject =
        widget.project ??
        Project(
          id: _uuid.v4(),
          name: '',
          customer: '',
          salesperson: 'Jibril Nikki',
          // CHANGED: Ensure executionDate is in ISO 8601 format for consistency
          executionDate: DateTime.now().toIso8601String(),
        );

    // Isi controller dari _currentProject
    _namaController.text = _currentProject.name;
    _customerController.text = _currentProject.customer;
    _noHpController.text = _currentProject.noHp ?? '';
    _alamatController.text = _currentProject.alamat ?? '';
    _googleMapsUrlController.text = _currentProject.googleMapsUrl ?? '';

    _listenToChanges();
  }

  void _listenToChanges() {
    final controllers = [
      _namaController,
      _customerController,
      _noHpController,
      _alamatController,
      _googleMapsUrlController,
    ];
    for (var controller in controllers) {
      controller.addListener(_onFieldChanged);
    }
  }

  void _onFieldChanged() {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(seconds: 1), _autoSaveSurvey);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    final controllers = [
      _aiInputController,
      _namaController,
      _customerController,
      _noHpController,
      _alamatController,
      _googleMapsUrlController,
    ];
    for (var controller in controllers) {
      controller.removeListener(_onFieldChanged);
      controller.dispose();
    }
    _speechToText.cancel();
    super.dispose();
  }

  void _initSpeech() async {
    var status = await Permission.microphone.request();
    if (status.isGranted) {
      _speechEnabled = await _speechToText.initialize();
    } else {
      _showSnackBar('Izin mikrofon ditolak. Fitur suara tidak aktif.');
    }
    if (mounted) setState(() {});
  }

  void _toggleListening() {
    if (_speechToText.isNotListening) {
      _startListening();
    } else {
      _stopListening();
    }
  }

  void _startListening() async {
    if (!_speechEnabled) return;
    setState(() => _isListening = true);
    _speechToText.listen(
      onResult: (result) => setState(() {
        _aiInputController.text = result.recognizedWords;
      }),
      localeId: 'id_ID',
    );
  }

  void _stopListening() async {
    if (!_speechEnabled) return;
    setState(() => _isListening = false);
    _speechToText.stop();
  }

  Future<void> _fillFormWithAI() async {
    if (_aiInputController.text.trim().isEmpty) {
      _showSnackBar('Mohon isi form AI terlebih dahulu');
      return;
    }
    final apiKey = dotenv.env['API_KEY'];

    if (apiKey == null || apiKey.isEmpty) {
      _showSnackBar('API Key tidak ditemukan.');
      return;
    }
    setState(() => _isLoading = true);
    final prompt =
        '''
      Ekstrak informasi data customer dari teks berikut dan format dalam JSON.
      Teks: "${_aiInputController.text}"
      Gunakan field JSON: nama (String), nama_customer (String), no_hp (String), alamat (String), google_maps_url (String).
      Berikan hanya kode JSON tanpa penjelasan atau markdown.
    ''';
    try {
      final response = await http.post(
        Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-pro:generateContent?key=$apiKey',
        ),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt},
              ],
            },
          ],
        }),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final text = data['candidates'][0]['content']['parts'][0]['text'];
        final cleanedText = text
            .replaceAll("```json", "")
            .replaceAll("```", "")
            .trim();
        final jsonResponse = jsonDecode(cleanedText);

        setState(() {
          final customerName = jsonResponse['nama_customer'] ?? '';
          _namaController.text = customerName;
          _customerController.text = customerName;
          _noHpController.text = jsonResponse['no_hp'] ?? '';
          _alamatController.text = jsonResponse['alamat'] ?? '';
          _googleMapsUrlController.text = jsonResponse['google_maps_url'] ?? '';

          _namaFilled = _namaController.text.isNotEmpty;
          _customerFilled = _customerController.text.isNotEmpty;
          _noHpFilled = _noHpController.text.isNotEmpty;
          _alamatFilled = _alamatController.text.isNotEmpty;
          _googleMapsUrlFilled = _googleMapsUrlController.text.isNotEmpty;

          var alasanList = jsonResponse['alasan_efisiensi'] as List<dynamic>?;
          _currentProject = _currentProject.copyWith(
            masalahListrik: jsonResponse['masalah_listrik'] ?? '',
            rataRataTagihan:
                jsonResponse['rata_rata_tagihan_bulanan']?.toString() ?? '',
            dayaPln: jsonResponse['daya_pln'] ?? '',
            memilikiPlts: jsonResponse['memiliki_plts'] ?? false,
            alasanEfisiensi: alasanList?.join(', ') ?? '',
          );
        });

        _showSnackBar('Form berhasil terisi secara otomatis!');
        _onFieldChanged();
      } else {
        final error = jsonDecode(response.body);
        _showSnackBar('Error: ${error['error']['message']}');
      }
    } catch (e) {
      _showSnackBar('Terjadi kesalahan: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _autoSaveSurvey() {
    if (_namaController.text.trim().isEmpty) {
      print('Auto-save skipped: Nama Project masih kosong');
      return;
    }

    setState(() {
      _currentProject = _currentProject.copyWith(
        name: _namaController.text.trim(),
        customer: _customerController.text.trim(),
        noHp: _noHpController.text.trim(),
        alamat: _alamatController.text.trim(),
        googleMapsUrl: _googleMapsUrlController.text.trim(),
      );
    });

    // This is correct, it calls the function from project_list_page.dart
    widget.onProjectChanged?.call(_currentProject);

    if (_isNewProject && !_hasBeenSavedOnce) {
      _hasBeenSavedOnce = true;
      _isNewProject = false;
      print('First auto-save for NEW project: ${_currentProject.name}');
    } else {
      print('Auto-save (update) for project: ${_currentProject.name}');
    }
  }

  void _navigateToPreSurvey() {
    _autoSaveSurvey();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PreSurveyPage(
          project: _currentProject,
          onProjectChanged: (updatedProject) {
            setState(() {
              _currentProject = updatedProject;
            });
            widget.onProjectChanged?.call(_currentProject);
          },
        ),
      ),
    );
  }

  void _submitSurvey() {
    if (_namaController.text.trim().isEmpty) {
      _showSnackBar('Nama proyek tidak boleh kosong.');
      return;
    }
    _autoSaveSurvey();
    Navigator.pop(context);
  }

  Future<bool> _showDeleteConfirmationDialog() async {
    return await showDialog<bool>(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: const Text('Konfirmasi Hapus'),
              content: const Text(
                'Apakah Anda yakin ingin menghapus proyek ini? Tindakan ini tidak dapat diurungkan.',
              ),
              actions: <Widget>[
                TextButton(
                  child: const Text('Batal'),
                  onPressed: () => Navigator.of(context).pop(false),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                  child: const Text('Hapus'),
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  Future<void> _deleteProject() async {
    final confirmed = await _showDeleteConfirmationDialog();
    if (!confirmed) return;
    if (_currentProject.id.isEmpty) {
      _showSnackBar('Error: ID Proyek tidak ditemukan untuk dihapus.');
      return;
    }
    setState(() => _isLoading = true);
    try {
      final baseUrl = getBaseUrl();

      // CHANGED: Use http.delete with authentication in the body
      final response = await http.delete(
        Uri.parse('$baseUrl/projects/${_currentProject.id}'),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: json.encode(OdooAuth.credentials),
      );

      if (response.statusCode == 200) {
        _showSnackBar('Proyek berhasil dihapus.');
        if (mounted) Navigator.of(context).pop(true); // Pop and signal success
      } else {
        final errorBody = json.decode(utf8.decode(response.bodyBytes));
        _showSnackBar('Gagal menghapus proyek: ${errorBody['error']}');
      }
    } catch (e) {
      _showSnackBar('Terjadi kesalahan saat menghubungi server: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _resetForm() {
    setState(() {
      _aiInputController.clear();
      _namaController.clear();
      _customerController.clear();
      _noHpController.clear();
      _alamatController.clear();
      _googleMapsUrlController.clear();

      _namaFilled = _customerFilled = _noHpFilled = _alamatFilled =
          _googleMapsUrlFilled = false;

      _currentProject = Project(
        id: _currentProject.id,
        name: '',
        customer: '',
        salesperson: _currentProject.salesperson,
        executionDate: _currentProject.executionDate,
      );
    });
    _showSnackBar('Form berhasil direset');
  }

  void _showSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Widget _buildFormField({
    required String label,
    required TextEditingController controller,
    required bool isAiFilled,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        filled: true,
        fillColor: isAiFilled ? Colors.green.shade50 : Colors.grey.shade100,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(
            color: isAiFilled ? Colors.green : Colors.grey.shade300,
            width: isAiFilled ? 1.5 : 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(
            color: isAiFilled
                ? Colors.green.shade800
                : Theme.of(context).primaryColor,
            width: 2,
          ),
        ),
        suffixIcon: isAiFilled
            ? const Icon(Icons.check_circle, color: Colors.green)
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNewProject ? 'Input Survey Baru' : 'Edit Survey'),
        actions: [
          if (!_isNewProject)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              tooltip: 'Hapus Proyek',
              onPressed: _isLoading ? null : _deleteProject,
            ),
          IconButton(
            icon: const Icon(Icons.save),
            tooltip: 'Simpan & Keluar',
            onPressed: _isLoading ? null : _submitSurvey,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.psychology,
                          color: Theme.of(context).primaryColor,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'AI Assistant',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _aiInputController,
                      maxLines: 5,
                      decoration: InputDecoration(
                        hintText: 'Contoh: Survey di Hotel Mercure Gatsu...',
                        border: const OutlineInputBorder(),
                        labelText: 'Tulis atau Ucapkan Informasi Survey',
                        suffixIcon: IconButton(
                          icon: Icon(_isListening ? Icons.mic_off : Icons.mic),
                          color: _isListening
                              ? Colors.red
                              : Theme.of(context).primaryColor,
                          onPressed: _speechEnabled ? _toggleListening : null,
                        ),
                      ),
                    ),
                    if (_isListening)
                      const Padding(
                        padding: EdgeInsets.only(top: 8.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.hearing,
                              color: Colors.redAccent,
                              size: 16,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Mendengarkan...',
                              style: TextStyle(color: Colors.redAccent),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _isLoading ? null : _fillFormWithAI,
                        icon: _isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.auto_awesome),
                        label: Text(
                          _isLoading ? 'Memproses...' : 'Isi Form Otomatis',
                        ),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Data Customer & Proyek',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const Divider(height: 24),
                    _buildFormField(
                      label: 'Nama Project',
                      controller: _namaController,
                      isAiFilled: _namaFilled,
                    ),
                    const SizedBox(height: 12),
                    _buildFormField(
                      label: 'Nama Customer',
                      controller: _customerController,
                      isAiFilled: _customerFilled,
                    ),
                    const SizedBox(height: 12),
                    _buildFormField(
                      label: 'No. Hp',
                      controller: _noHpController,
                      isAiFilled: _noHpFilled,
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 12),
                    _buildFormField(
                      label: 'Alamat',
                      controller: _alamatController,
                      isAiFilled: _alamatFilled,
                      maxLines: 3,
                    ),
                    const SizedBox(height: 12),
                    _buildFormField(
                      label: 'Google Maps URL',
                      controller: _googleMapsUrlController,
                      isAiFilled: _googleMapsUrlFilled,
                      keyboardType: TextInputType.url,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Button to navigate to PreSurveyPage
            ElevatedButton.icon(
              onPressed: _navigateToPreSurvey,
              icon: const Icon(Icons.checklist_rtl),
              label: const Text('Lanjut ke Pre-Survey Teknis'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                backgroundColor: Colors.orange.shade700,
                foregroundColor: Colors.white,
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _submitSurvey,
              icon: const Icon(Icons.save_alt),
              label: const Text('Simpan & Keluar'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                backgroundColor: Theme.of(context).primaryColor,
                foregroundColor: Colors.white,
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _resetForm,
              icon: const Icon(Icons.refresh),
              label: const Text('Reset Form'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                foregroundColor: Colors.red,
                side: const BorderSide(color: Colors.red),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
