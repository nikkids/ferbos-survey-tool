import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import 'project_list_page.dart';
import 'step_progress_bar.dart';
import 'presurvey.dart';
import 'presurvey3.dart';

class PreSurveyPage2 extends StatefulWidget {
  final Project project;
  final Function(Project) onProjectChanged;

  const PreSurveyPage2({
    Key? key,
    required this.project,
    required this.onProjectChanged,
  }) : super(key: key);

  @override
  State<PreSurveyPage2> createState() => _PreSurveyPage2State();
}

class _PreSurveyPage2State extends State<PreSurveyPage2>
    with TickerProviderStateMixin {
  List<Ruangan> _ruanganList = [];
  List<Komponen> _komponenList = [];
  final Uuid _uuid = const Uuid();

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  final Map<String, TextEditingController> _ruanganNameControllers = {};
  final Map<String, TextEditingController> _komponenNotesControllers = {};
  final Map<String, TextEditingController> _ruanganLantaiControllers = {};
  final Map<String, TextEditingController> _komponenDayaControllers = {};

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    );
    _fadeController.forward();

    // Initialize data from project
    if (widget.project.ruanganList != null) {
      _ruanganList = List.from(widget.project.ruanganList!);
      _komponenList = _ruanganList
          .where((r) => r.komponenList != null)
          .expand((r) => r.komponenList!)
          .toList();
    }

    if (_ruanganList.isEmpty) {
      _addRuangan();
    } else {
      // Initialize controllers for existing data
      _initializeAllControllers();
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    // Dispose all managed controllers to prevent memory leaks
    _ruanganNameControllers.values.forEach((c) => c.dispose());
    _komponenNotesControllers.values.forEach((c) => c.dispose());
    _ruanganLantaiControllers.values.forEach((c) => c.dispose());
    _komponenDayaControllers.values.forEach((c) => c.dispose());
    super.dispose();
  }

  void _initializeAllControllers() {
    for (final ruangan in _ruanganList) {
      _initRuanganController(ruangan);
      _initRuanganLantaiController(ruangan);
    }
    for (final komponen in _komponenList) {
      _initKomponenController(komponen);
      _initKomponenDayaController(komponen);
    }
  }

  void _initRuanganController(Ruangan ruangan) {
    if (_ruanganNameControllers[ruangan.id] == null) {
      final controller = TextEditingController(text: ruangan.nama);
      controller.addListener(() {
        final currentRuangan = _ruanganList.firstWhere(
          (r) => r.id == ruangan.id,
        );
        if (currentRuangan.nama != controller.text) {
          setState(() {
            currentRuangan.nama = controller.text;
          });
        }
      });
      _ruanganNameControllers[ruangan.id] = controller;
    }
  }

  void _initRuanganLantaiController(Ruangan ruangan) {
    if (_ruanganLantaiControllers[ruangan.id] == null) {
      final controller = TextEditingController(text: ruangan.lantai.toString());
      controller.addListener(() {
        final currentRuangan = _ruanganList.firstWhere(
          (r) => r.id == ruangan.id,
        );
        final newValue = int.tryParse(controller.text) ?? 1;
        if (currentRuangan.lantai != newValue && newValue > 0) {
          _updateRuangan(
            _ruanganList.indexWhere((r) => r.id == ruangan.id),
            lantai: newValue,
          );
        }
      });
      _ruanganLantaiControllers[ruangan.id] = controller;
    }
  }

  void _initKomponenController(Komponen komponen) {
    if (_komponenNotesControllers[komponen.id] == null) {
      final controller = TextEditingController(text: komponen.notes);
      controller.addListener(() {
        final currentKomponen = _komponenList.firstWhere(
          (k) => k.id == komponen.id,
        );
        if (currentKomponen.notes != controller.text) {
          currentKomponen.notes = controller.text;
        }
      });
      _komponenNotesControllers[komponen.id] = controller;
    }
  }

  void _initKomponenDayaController(Komponen komponen) {
    if (_komponenDayaControllers[komponen.id] == null) {
      final controller = TextEditingController(
        text: komponen.daya.round().toString(),
      );
      controller.addListener(() {
        final currentKomponen = _komponenList.firstWhere(
          (k) => k.id == komponen.id,
        );
        final newValue = int.tryParse(controller.text) ?? 0;
        if (currentKomponen.daya != newValue) {
          _updateKomponen(komponen.id, daya: newValue);
        }
      });
      _komponenDayaControllers[komponen.id] = controller;
    }
  }

  // --- Ruangan Management Functions ---

  void _addRuangan() {
    setState(() {
      final newRuangan = Ruangan(id: _uuid.v4(), nama: '', lantai: 1);
      _ruanganList.add(newRuangan);
      _initRuanganController(newRuangan);
      _initRuanganLantaiController(newRuangan);
    });
  }

  void _removeRuangan(int index) {
    if (_ruanganList.length > 1) {
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text('Hapus Ruangan?'),
            content: Text(
              'Apakah Anda yakin ingin menghapus "${_ruanganList[index].nama.isEmpty ? 'Ruangan ini' : _ruanganList[index].nama}"? Semua komponen di dalamnya akan ikut terhapus.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  setState(() {
                    final ruanganToRemove = _ruanganList[index];
                    final ruanganIdToRemove = ruanganToRemove.id;

                    final komponenToRemove = _komponenList
                        .where((k) => k.ruanganId == ruanganIdToRemove)
                        .toList();
                    for (var k in komponenToRemove) {
                      _komponenNotesControllers[k.id]?.dispose();
                      _komponenNotesControllers.remove(k.id);
                      _komponenDayaControllers[k.id]?.dispose();
                      _komponenDayaControllers.remove(k.id);
                    }

                    _komponenList.removeWhere(
                      (k) => k.ruanganId == ruanganIdToRemove,
                    );
                    _ruanganList.removeAt(index);

                    _ruanganNameControllers[ruanganIdToRemove]?.dispose();
                    _ruanganNameControllers.remove(ruanganIdToRemove);
                    _ruanganLantaiControllers[ruanganIdToRemove]?.dispose();
                    _ruanganLantaiControllers.remove(ruanganIdToRemove);
                  });
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Hapus'),
              ),
            ],
          );
        },
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Minimal harus ada 1 ruangan.'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  void _updateRuangan(int index, {int? lantai, int? lantaiIncrement}) {
    final ruangan = _ruanganList[index];
    setState(() {
      if (lantai != null) {
        ruangan.lantai = lantai >= 1 ? lantai : 1;
      } else if (lantaiIncrement != null &&
          (ruangan.lantai + lantaiIncrement >= 1)) {
        ruangan.lantai += lantaiIncrement;
      }

      // Sync controller
      final controller = _ruanganLantaiControllers[ruangan.id];
      if (controller != null && controller.text != ruangan.lantai.toString()) {
        controller.text = ruangan.lantai.toString();
        // Move cursor to the end
        controller.selection = TextSelection.fromPosition(
          TextPosition(offset: controller.text.length),
        );
      }
    });
  }

  // --- Komponen Management Functions ---

  void _addKomponen(String ruanganId) {
    setState(() {
      final newKomponen = Komponen(id: _uuid.v4(), ruanganId: ruanganId);
      _komponenList.add(newKomponen);
      _initKomponenController(newKomponen);
      _initKomponenDayaController(newKomponen);
    });
  }

  void _removeKomponen(String komponenId) {
    // Dispose and remove controller before removing the component
    _komponenNotesControllers[komponenId]?.dispose();
    _komponenNotesControllers.remove(komponenId);
    _komponenDayaControllers[komponenId]?.dispose();
    _komponenDayaControllers.remove(komponenId);
    setState(() {
      _komponenList.removeWhere((komponen) => komponen.id == komponenId);
    });
  }

  void _updateKomponen(String komponenId, {String? jenis, int? daya}) {
    setState(() {
      final index = _komponenList.indexWhere((k) => k.id == komponenId);
      if (index != -1) {
        final komponen = _komponenList[index];
        if (jenis != null) komponen.jenis = jenis;
        if (daya != null) {
          komponen.daya = daya >= 0 ? daya : 0;
        }

        // Sync controller for daya
        final controller = _komponenDayaControllers[komponenId];
        if (controller != null &&
            controller.text != komponen.daya.round().toString()) {
          final newText = komponen.daya.round().toString();
          controller.text = newText;
          // Move cursor to the end
          controller.selection = TextSelection.fromPosition(
            TextPosition(offset: newText.length),
          );
        }
      }
    });
  }

  // --- Data Saving and Navigation ---
  Project _prepareProjectForSave() {
    final validRuanganList = _ruanganList
        .where((r) => r.nama.trim().isNotEmpty)
        .toList();
    for (var ruangan in validRuanganList) {
      ruangan.komponenList = _komponenList
          .where((k) => k.ruanganId == ruangan.id)
          .toList();
    }
    return widget.project.copyWith(ruanganList: validRuanganList);
  }

  void _submitAndGoBack() {
    final updatedProject = _prepareProjectForSave();
    widget.onProjectChanged(updatedProject);
    if (mounted) {
      Navigator.pop(context);
    }
  }

  void _navigateToPage(int index) {
    final updatedProject = _prepareProjectForSave();
    widget.onProjectChanged(updatedProject);

    if (index == 0) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => PreSurveyPage(
            project: updatedProject,
            onProjectChanged: widget.onProjectChanged,
          ),
        ),
      );
    } else if (index == 2) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => PreSurveyPage3(
            project: updatedProject,
            onProjectChanged: widget.onProjectChanged,
          ),
        ),
      );
    }
  }

  // --- Helper Functions ---
  IconData _getIconForKomponen(String? jenis) {
    switch (jenis) {
      case 'AC':
        return Icons.ac_unit_outlined;
      case 'Kulkas':
      case 'Freezer':
      case 'Chiller':
        return Icons.kitchen_outlined;
      case 'Dispenser':
        return Icons.local_drink_outlined;
      case 'TV':
        return Icons.tv_outlined;
      case 'Water Heater':
        return Icons.whatshot_outlined;
      case 'Pompa':
        return Icons.water_drop_outlined;
      case 'Lampu':
        return Icons.lightbulb_outline;
      case 'Mesin Kopi':
      case 'Water Kettle':
        return Icons.coffee_maker_outlined;
      case 'Kompor':
        return Icons.outdoor_grill_outlined;
      case 'Air Fryer':
        return Icons.bakery_dining_outlined;
      case 'Microwave':
        return Icons.microwave_outlined;
      case 'Rice Cooker':
        return Icons.rice_bowl_outlined;
      default: // 'Lainnya' and null
        return Icons.electrical_services_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<String> surveySteps = [
      '1. Data Listrik',
      '2. Data Ruangan',
      '3. Jadwal Survey',
    ];
    final theme = Theme.of(context);

    return WillPopScope(
      onWillPop: () async {
        final updatedProject = _prepareProjectForSave();
        widget.onProjectChanged(updatedProject);
        return true;
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('Pre-Survey: ${widget.project.name}'),
          actions: [
            IconButton(
              icon: const Icon(Icons.save),
              tooltip: 'Simpan & Keluar',
              onPressed: _submitAndGoBack,
            ),
          ],
        ),
        body: FadeTransition(
          opacity: _fadeAnimation,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StepProgressBar(
                  steps: surveySteps,
                  currentStep: 1,
                  onStepTapped: _navigateToPage,
                ),
                const SizedBox(height: 24),
                Text(
                  'Data Ruangan & Komponen',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Klik pada setiap ruangan untuk melihat dan menambah komponen di dalamnya.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                if (_ruanganList.isEmpty)
                  const Center(child: Text('Belum ada ruangan ditambahkan.'))
                else
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _ruanganList.length,
                    itemBuilder: (context, index) {
                      return _buildRuanganExpansionTile(index, theme);
                    },
                  ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _addRuangan,
                  icon: const Icon(Icons.add_home_outlined),
                  label: const Text('Tambah Ruangan Baru'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    textStyle: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- UI Widget Builders ---

  Widget _buildRuanganExpansionTile(int index, ThemeData theme) {
    final ruangan = _ruanganList[index];
    final komponenDiRuangan = _komponenList
        .where((k) => k.ruanganId == ruangan.id)
        .toList();
    final komponenCount = komponenDiRuangan.length;

    return Card(
      key: ValueKey(ruangan.id),
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      elevation: 2.0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.0),
        side: BorderSide(color: theme.dividerColor.withOpacity(0.5)),
      ),
      child: ExpansionTile(
        shape: const Border(), // Remove default border
        collapsedShape: const Border(),
        leading: Icon(
          Icons.meeting_room_outlined,
          color: theme.colorScheme.primary,
        ),
        title: TextFormField(
          controller: _ruanganNameControllers[ruangan.id],
          decoration: const InputDecoration(
            labelText: 'Nama Ruangan',
            isDense: true,
            border: InputBorder.none,
            focusedBorder: InputBorder.none,
            enabledBorder: InputBorder.none,
            contentPadding: EdgeInsets.zero,
          ),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: Icon(Icons.delete_outline, color: theme.colorScheme.error),
              onPressed: () => _removeRuangan(index),
              tooltip: 'Hapus Ruangan',
            ),
            const Icon(Icons.keyboard_arrow_down), // Default expansion icon
          ],
        ),
        subtitle: Text(
          'Lantai ${ruangan.lantai} • $komponenCount Komponen',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Divider(height: 1, thickness: 1),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Lantai',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.remove),
                            onPressed: () =>
                                _updateRuangan(index, lantaiIncrement: -1),
                            splashRadius: 20,
                          ),
                          SizedBox(
                            width: 50,
                            child: TextFormField(
                              controller: _ruanganLantaiControllers[ruangan.id],
                              textAlign: TextAlign.center,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: const InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                              ),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.add),
                            onPressed: () =>
                                _updateRuangan(index, lantaiIncrement: 1),
                            splashRadius: 20,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(
                      'Komponen',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Divider(thickness: 1, height: 1)),
                  ],
                ),
                const SizedBox(height: 12),
                if (komponenDiRuangan.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24.0),
                    child: Center(
                      child: Text(
                        'Belum ada komponen ditambahkan.',
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: komponenDiRuangan.length,
                    itemBuilder: (context, komIdx) {
                      return _buildKomponenCard(
                        komponenDiRuangan[komIdx],
                        theme,
                      );
                    },
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                  ),
                const SizedBox(height: 16),
                FilledButton.tonalIcon(
                  onPressed: () => _addKomponen(ruangan.id),
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah Komponen'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKomponenCard(Komponen komponen, ThemeData theme) {
    final List<String> jenisKomponenOptions = [
      'AC',
      'Kulkas',
      'Dispenser',
      'TV',
      'Water Heater',
      'Pompa',
      'Lampu',
      'Freezer',
      'Chiller',
      'Mesin Kopi',
      'Kompor',
      'Air Fryer',
      'Microwave',
      'Rice Cooker',
      'Water Kettle',
      'Lainnya',
    ];

    return Card(
      key: ValueKey(komponen.id),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.0),
        side: BorderSide(color: theme.dividerColor),
      ),
      color: theme.colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: jenisKomponenOptions.contains(komponen.jenis)
                        ? komponen.jenis
                        : null,
                    items: jenisKomponenOptions
                        .map(
                          (jenis) => DropdownMenuItem(
                            value: jenis,
                            child: Text(jenis),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        _updateKomponen(komponen.id, jenis: value),
                    decoration: _inputDecoration(
                      label: 'Jenis Komponen',
                      icon: _getIconForKomponen(komponen.jenis),
                      theme: theme,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: Icon(
                    Icons.delete_outline,
                    color: theme.colorScheme.error,
                  ),
                  onPressed: () => _removeKomponen(komponen.id),
                  tooltip: 'Hapus Komponen',
                  padding: const EdgeInsets.all(12),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Daya (Watt) Input Section
            Text('Daya (Watt)', style: theme.textTheme.bodyMedium),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _komponenDayaControllers[komponen.id],
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(5),
                      ],
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  Text('Watt', style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
            Slider(
              value: komponen.daya.toDouble().clamp(0, 5000),
              min: 0,
              max: 5000,
              divisions: 100,
              label: komponen.daya.round().toString(),
              onChanged: (double value) {
                _updateKomponen(komponen.id, daya: value.round());
              },
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _komponenNotesControllers[komponen.id],
              decoration: _inputDecoration(
                label: 'Catatan (Opsional)',
                icon: Icons.notes_outlined,
                theme: theme,
              ),
              maxLines: 2,
              minLines: 1,
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    required ThemeData theme,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: theme.colorScheme.primary),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      filled: true,
      fillColor: theme.colorScheme.surfaceContainerHighest,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: theme.primaryColor, width: 2),
      ),
    );
  }
}
