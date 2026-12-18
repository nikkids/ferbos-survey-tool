// presurvey.dart (Versi Lengkap dengan AI Assistant & Dropdown)

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'project_list_page.dart';
import 'step_progress_bar.dart';
import 'presurvey2.dart';
import 'presurvey3.dart';

class PreSurveyPage extends StatefulWidget {
  final Project project;
  final Function(Project) onProjectChanged;

  const PreSurveyPage({
    Key? key,
    required this.project,
    required this.onProjectChanged,
  }) : super(key: key);

  @override
  State<PreSurveyPage> createState() => _PreSurveyPageState();
}

class _PreSurveyPageState extends State<PreSurveyPage> {
  final TextEditingController _aiInputController = TextEditingController();
  final SpeechToText _speechToText = SpeechToText();
  bool _isLoading = false;
  bool _speechEnabled = false;
  bool _isListening = false;
  Timer? _debounce;
  String? _currentProjectId;

  // === FORM SPESIFIK UNTUK PRE-SURVEY ===
  final TextEditingController _alasanEfisiensiController =
      TextEditingController();
  final TextEditingController _masalahListrikController =
      TextEditingController();
  final TextEditingController _rataRataTagihanController =
      TextEditingController();
  final TextEditingController _jumlahLantaiController = TextEditingController();
  final TextEditingController _luasAreaController = TextEditingController();
  final TextEditingController _jumlahPenghuniController =
      TextEditingController();

  String? _selectedDayaPln;
  bool _memilikiPlts = false;

  final List<String> _dayaPlnOptions = [
    '-',
    // Single Phase
    '1,300 VA - Single Phase',
    '2,200 VA - Single Phase',
    '3,500 VA - Single Phase',
    '4,400 VA - Single Phase',
    '5,500 VA - Single Phase',
    '7,700 VA - Single Phase',
    '11,000 VA - Single Phase',
    // Three Phase (sorted)
    '10,600 VA - Three Phase',
    '13,200 VA - Three Phase',
    '16,500 VA - Three Phase',
    '23,000 VA - Three Phase',
    '33,000 VA - Three Phase',
    '41,500 VA - Three Phase',
    '53,000 VA - Three Phase',
    '66,000 VA - Three Phase',
    '82,500 VA - Three Phase',
    '105,000 VA - Three Phase',
    '132,000 VA - Three Phase',
    '165,000 VA - Three Phase',
    '198,000 VA - Three Phase',
    '330,000 VA - Three Phase',
    '415,800 VA - Three Phase',
    '528,000 VA - Three Phase',
    '660,000 VA - Three Phase',
    '825,000 VA - Three Phase',
    '1,056,000 VA - Three Phase',
    '1,320,000 VA - Three Phase',
    '1,650,000 VA - Three Phase',
    '2,112,000 VA - Three Phase',
  ];

  bool _alasanEfisiensiFilled = false;
  bool _masalahListrikFilled = false;
  bool _rataRataTagihanFilled = false;
  bool _dayaPlnFilled = false;
  bool _pltsFilled = false;
  bool _jumlahLantaiFilled = false;
  bool _luasAreaFilled = false;
  bool _jumlahPenghuniFilled = false;

  @override
  void initState() {
    super.initState();
    _currentProjectId = widget.project.id;
    _initSpeech();

    final p = widget.project;
    _alasanEfisiensiController.text = p.alasanEfisiensi ?? '';
    _masalahListrikController.text = p.masalahListrik ?? '';
    _rataRataTagihanController.text = p.rataRataTagihan ?? '';

    if (p.dayaPln != null && _dayaPlnOptions.contains(p.dayaPln)) {
      _selectedDayaPln = p.dayaPln;
    } else {
      _selectedDayaPln = '-';
    }
    _memilikiPlts = p.memilikiPlts ?? false;
    _jumlahLantaiController.text = p.jumlahLantai?.toString() ?? '';
    _luasAreaController.text = p.luasAreaPerLantai?.toString() ?? '';
    _jumlahPenghuniController.text = p.jumlahPenghuni?.toString() ?? '';

    _listenToChanges();
  }

  void _listenToChanges() {
    final controllers = [
      _alasanEfisiensiController,
      _masalahListrikController,
      _rataRataTagihanController,
      _jumlahLantaiController,
      _luasAreaController,
      _jumlahPenghuniController,
      // _dayaPlnController, // Hapus dari sini
    ];
    for (var controller in controllers) {
      controller.addListener(_onFieldChanged);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _speechToText.cancel();
    final controllers = [
      _aiInputController,
      _alasanEfisiensiController,
      _masalahListrikController,
      _rataRataTagihanController,
      _jumlahLantaiController,
      _luasAreaController,
      _jumlahPenghuniController,
      // _dayaPlnController, // Hapus dari sini
    ];
    for (var controller in controllers) {
      controller.removeListener(_onFieldChanged);
      controller.dispose();
    }
    super.dispose();
  }

  void _onFieldChanged() {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(seconds: 1), _autoSave);
  }

  void _autoSave() {
    // --- PERUBAHAN 4: Update Auto-Save ---
    final updatedProject = widget.project.copyWith(
      alasanEfisiensi: _alasanEfisiensiController.text.trim(),
      masalahListrik: _masalahListrikController.text.trim(),
      rataRataTagihan: _rataRataTagihanController.text.trim(),
      // Ambil nilai dari state dropdown
      dayaPln: _selectedDayaPln,
      memilikiPlts: _memilikiPlts,
      jumlahLantai: int.tryParse(_jumlahLantaiController.text.trim()),
      luasAreaPerLantai: double.tryParse(_luasAreaController.text.trim()),
      jumlahPenghuni: int.tryParse(_jumlahPenghuniController.text.trim()),
    );
    widget.onProjectChanged(updatedProject);
    print('Auto-save from PreSurveyPage for project: ${updatedProject.name}');
  }

  // === DISAMAKAN DENGAN PIPELINE: Semua fungsi helper dan logika AI ===

  void _initSpeech() async {
    var status = await Permission.microphone.request();
    if (status.isGranted) {
      _speechEnabled = await _speechToText.initialize();
    } else {
      _showSnackBar('Izin mikrofon ditolak.');
    }
    if (mounted) {
      setState(() {});
    }
  }

  void _toggleListening() {
    _speechToText.isNotListening ? _startListening() : _stopListening();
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
      Ekstrak informasi dari teks berikut untuk form pre-survey dan format dalam JSON.
      Teks: "${_aiInputController.text}"
      Fokus pada field teknis berikut: 
      - alasan_efisiensi (Array of Strings)
      - masalah_listrik (String)
      - rata_rata_tagihan_bulanan (Number)
      - daya_pln (String)
      - memiliki_plts (Boolean)
      - jumlah_lantai (Number)
      - luas_area_per_lantai (Number, dalam meter persegi)
      - jumlah_penghuni (Number)
      Untuk daya_pln, coba cocokkan dengan salah satu dari daftar ini jika memungkinkan: ${_dayaPlnOptions.join(', ')}.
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
          var alasanList = jsonResponse['alasan_efisiensi'] as List<dynamic>?;
          _alasanEfisiensiController.text = alasanList?.join(', ') ?? '';
          _masalahListrikController.text =
              jsonResponse['masalah_listrik'] ?? '';
          _rataRataTagihanController.text =
              jsonResponse['rata_rata_tagihan_bulanan']?.toString() ?? '';

          String? aiDayaPln = jsonResponse['daya_pln'];
          // Cek apakah nilai dari AI ada di dalam list opsi kita
          if (aiDayaPln != null && _dayaPlnOptions.contains(aiDayaPln)) {
            _selectedDayaPln = aiDayaPln;
          } else {
            // Jika tidak ada, biarkan null agar user memilih manual
            // atau bisa diisi dengan nilai dari AI jika ingin tetap disimpan
            _selectedDayaPln =
                aiDayaPln; // Opsi: tetap simpan walau tak ada di list
          }

          _memilikiPlts = jsonResponse['memiliki_plts'] ?? false;

          _jumlahLantaiController.text =
              jsonResponse['jumlah_lantai']?.toString() ?? '';
          _luasAreaController.text =
              jsonResponse['luas_area_per_lantai']?.toString() ?? '';
          _jumlahPenghuniController.text =
              jsonResponse['jumlah_penghuni']?.toString() ?? '';

          // Update state visual
          _alasanEfisiensiFilled = _alasanEfisiensiController.text.isNotEmpty;
          _masalahListrikFilled = _masalahListrikController.text.isNotEmpty;
          _rataRataTagihanFilled = _rataRataTagihanController.text.isNotEmpty;
          _dayaPlnFilled =
              _selectedDayaPln != null && _selectedDayaPln!.isNotEmpty;
          _pltsFilled = true;
          _jumlahLantaiFilled = _jumlahLantaiController.text.isNotEmpty;
          _luasAreaFilled = _luasAreaController.text.isNotEmpty;
          _jumlahPenghuniFilled = _jumlahPenghuniController.text.isNotEmpty;
        });
        _showSnackBar('Form teknis berhasil terisi secara otomatis!');
        _onFieldChanged(); // Trigger auto-save
      } else {
        final error = jsonDecode(response.body);
        _showSnackBar('Error: ${error['error']['message']}');
      }
    } catch (e) {
      _showSnackBar('Terjadi kesalahan: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _submitAndGoBack() {
    _autoSave();
    Navigator.pop(context);
  }

  void _goToNextPage() {
    _autoSave(); // Save current data before leaving
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => PreSurveyPage2(
          project: widget.project,
          onProjectChanged: widget.onProjectChanged,
        ),
      ),
    );
  }

  void _resetForm() {
    // --- PERUBAHAN 6: Update Reset Form ---
    setState(() {
      _aiInputController.clear();
      _alasanEfisiensiController.clear();
      _masalahListrikController.clear();
      _rataRataTagihanController.clear();
      _selectedDayaPln = null; // Reset state dropdown
      _memilikiPlts = false;
      _jumlahLantaiController.clear();
      _luasAreaController.clear();
      _jumlahPenghuniController.clear();

      _alasanEfisiensiFilled = _masalahListrikFilled = _rataRataTagihanFilled =
          false;
      _dayaPlnFilled = _pltsFilled = false;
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
    final List<String> surveySteps = [
      '1. Data Listrik',
      '2. Data Ruangan',
      '3. Jadwal Survey',
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text('Pre-Survey: ${widget.project.name}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            tooltip: 'Simpan & Keluar',
            onPressed: _isLoading ? null : _submitAndGoBack,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StepProgressBar(
              steps: surveySteps,
              currentStep: 0,
              onStepTapped: (index) {
                _autoSave();
                if (index == 1) {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => PreSurveyPage2(
                        project: widget.project,
                        onProjectChanged: widget.onProjectChanged,
                      ),
                    ),
                  );
                } else if (index == 2) {
                  // Logic to go to the third page
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => PreSurveyPage3(
                        project: widget.project,
                        onProjectChanged: widget.onProjectChanged,
                      ),
                    ),
                  );
                }
              },
            ),
            // ... (KARTU AI ASSISTANT TETAP SAMA)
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
                        hintText:
                            'Contoh: Tagihan listriknya sekitar 5 juta per bulan, sering mati lampu, daya 1300 VA...',
                        border: const OutlineInputBorder(),
                        labelText: 'Tulis atau Ucapkan Info Teknis',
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
                      'Data Kelistrikan & Efisiensi',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const Divider(height: 24),
                    _buildFormField(
                      label: 'Alasan Efisiensi Energi',
                      controller: _alasanEfisiensiController,
                      isAiFilled: _alasanEfisiensiFilled,
                    ),
                    const SizedBox(height: 12),
                    _buildFormField(
                      label: 'Masalah Penggunaan Listrik',
                      controller: _masalahListrikController,
                      isAiFilled: _masalahListrikFilled,
                      maxLines: 4,
                    ),
                    const SizedBox(height: 12),
                    _buildFormField(
                      label: 'Rata-rata Tagihan Bulanan (Rp)',
                      controller: _rataRataTagihanController,
                      isAiFilled: _rataRataTagihanFilled,
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),

                    DropdownButtonFormField<String>(
                      value: _selectedDayaPln,
                      isExpanded: true, // Agar dropdown memenuhi lebar
                      hint: const Text('Pilih Daya PLN'),
                      decoration: InputDecoration(
                        labelText: 'Daya PLN',
                        border: const OutlineInputBorder(),
                        filled: true,
                        fillColor: _dayaPlnFilled
                            ? Colors.green.shade50
                            : Colors.grey.shade100,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: _dayaPlnFilled
                                ? Colors.green
                                : Colors.grey.shade300,
                            width: _dayaPlnFilled ? 1.5 : 1,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: _dayaPlnFilled
                                ? Colors.green.shade800
                                : Theme.of(context).primaryColor,
                            width: 2,
                          ),
                        ),
                        suffixIcon: _dayaPlnFilled
                            ? const Icon(
                                Icons.check_circle,
                                color: Colors.green,
                              )
                            : null,
                      ),
                      items: _dayaPlnOptions.map<DropdownMenuItem<String>>((
                        String value,
                      ) {
                        return DropdownMenuItem<String>(
                          value: value,
                          child: Text(value),
                        );
                      }).toList(),
                      onChanged: (String? newValue) {
                        setState(() {
                          _selectedDayaPln = newValue;
                          // Tandai bahwa field ini sudah diisi (walaupun oleh user)
                          _dayaPlnFilled =
                              newValue != null && newValue.isNotEmpty;
                        });
                        // Trigger auto-save setiap kali ada perubahan
                        _onFieldChanged();
                      },
                    ),

                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: _pltsFilled
                              ? Colors.green
                              : Colors.grey.shade300,
                          width: _pltsFilled ? 1.5 : 1,
                        ),
                        borderRadius: BorderRadius.circular(8),
                        color: _pltsFilled
                            ? Colors.green.shade50
                            : Colors.grey.shade100,
                      ),
                      child: CheckboxListTile(
                        title: const Text('Sudah Memiliki PLTS?'),
                        value: _memilikiPlts,
                        onChanged: (bool? value) {
                          setState(() {
                            _memilikiPlts = value ?? false;
                            _pltsFilled = true;
                          });
                          _onFieldChanged();
                        },
                        secondary: _pltsFilled
                            ? const Icon(
                                Icons.check_circle,
                                color: Colors.green,
                              )
                            : null,
                        controlAffinity: ListTileControlAffinity.leading,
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
                      'Data Bangunan',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const Divider(height: 24),
                    _buildFormField(
                      label: 'Jumlah Lantai',
                      controller: _jumlahLantaiController,
                      isAiFilled: _jumlahLantaiFilled,
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    _buildFormField(
                      label: 'Luas Area per Lantai (m²)',
                      controller: _luasAreaController,
                      isAiFilled: _luasAreaFilled,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildFormField(
                      label: 'Jumlah Penghuni',
                      controller: _jumlahPenghuniController,
                      isAiFilled: _jumlahPenghuniFilled,
                      keyboardType: TextInputType.number,
                    ),
                  ],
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
