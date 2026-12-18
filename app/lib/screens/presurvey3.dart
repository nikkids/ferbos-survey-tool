// presurvey3.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

// --- Import files from your project ---
import 'project_list_page.dart';
import 'step_progress_bar.dart';
import 'presurvey.dart';
import 'presurvey2.dart';

class PreSurveyPage3 extends StatefulWidget {
  final Project project;
  final Function(Project) onProjectChanged;

  const PreSurveyPage3({
    Key? key,
    required this.project,
    required this.onProjectChanged,
  }) : super(key: key);

  @override
  State<PreSurveyPage3> createState() => _PreSurveyPage3State();
}

class _PreSurveyPage3State extends State<PreSurveyPage3> {
  // --- MODIFIED: Added state for time ---
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;

  bool _isRepresentedByPIC = false;
  final TextEditingController _picNameController = TextEditingController();
  final TextEditingController _picPhoneController = TextEditingController();

  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    // --- MODIFIED: Initialize both date and time from project data ---
    if (widget.project.surveyDate != null) {
      try {
        final surveyDateTime = DateTime.parse(widget.project.surveyDate!);
        _selectedDate = surveyDateTime;
        _selectedTime = TimeOfDay.fromDateTime(surveyDateTime);
      } catch (e) {
        _selectedDate = null;
        _selectedTime = null;
      }
    }

    _isRepresentedByPIC = widget.project.isRepresentedByPIC ?? false;
    _picNameController.text = widget.project.picName ?? '';
    _picPhoneController.text = widget.project.picPhoneNumber ?? '';

    _picNameController.addListener(_autoSave);
    _picPhoneController.addListener(_autoSave);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _picNameController.removeListener(_autoSave);
    _picPhoneController.removeListener(_autoSave);
    _picNameController.dispose();
    _picPhoneController.dispose();
    super.dispose();
  }

  // --- MODIFIED: Combine date and time before saving ---
  Project _getUpdatedProject() {
    DateTime? finalSurveyDateTime;
    if (_selectedDate != null) {
      // Combine date with time, default to midnight if time is not set
      final time = _selectedTime ?? const TimeOfDay(hour: 0, minute: 0);
      finalSurveyDateTime = DateTime(
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
        time.hour,
        time.minute,
      );
    }

    return widget.project.copyWith(
      surveyDate: finalSurveyDateTime?.toIso8601String(),
      isRepresentedByPIC: _isRepresentedByPIC,
      picName: _isRepresentedByPIC ? _picNameController.text.trim() : null,
      picPhoneNumber: _isRepresentedByPIC
          ? _picPhoneController.text.trim()
          : null,
    );
  }

  void _submitAndGoBack() {
    _debounce?.cancel();
    widget.onProjectChanged(_getUpdatedProject());
    Navigator.pop(context);
  }

  void _autoSave() {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {});
  }

  Future<void> _pickDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
      // Save directly without debounce
      widget.onProjectChanged(_getUpdatedProject());
    }
  }

  // --- ADDED: Function to pick time ---
  Future<void> _pickTime(BuildContext context) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime ?? TimeOfDay.now(),
    );
    if (picked != null && picked != _selectedTime) {
      setState(() {
        _selectedTime = picked;
      });
      // Save directly without debounce
      widget.onProjectChanged(_getUpdatedProject());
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

    return Scaffold(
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            StepProgressBar(
              steps: surveySteps,
              currentStep: 2,
              onStepTapped: (index) {
                final updatedProject = _getUpdatedProject();
                widget.onProjectChanged(updatedProject);

                if (index == 0) {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => PreSurveyPage(
                        // Pastikan Anda meneruskan project yang sudah di-update
                        project: updatedProject,
                        onProjectChanged: widget.onProjectChanged,
                      ),
                    ),
                  );
                } else if (index == 1) {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => PreSurveyPage2(
                        // Pastikan Anda meneruskan project yang sudah di-update
                        project: updatedProject,
                        onProjectChanged: widget.onProjectChanged,
                      ),
                    ),
                  );
                }
              },
            ),
            const SizedBox(height: 24),
            Card(
              elevation: 2,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Jadwal Survey', style: theme.textTheme.titleLarge),
                    const Divider(height: 24),
                    const Text(
                      'Pilih tanggal dan waktu yang diusulkan untuk pelaksanaan survey.',
                      style: TextStyle(color: Colors.black54),
                    ),
                    const SizedBox(height: 16),

                    // --- MODIFIED: UI for Date and Time Pickers ---
                    Row(
                      children: [
                        // Date Picker
                        Expanded(
                          child: InkWell(
                            onTap: () => _pickDate(context),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 16,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade300),
                                borderRadius: BorderRadius.circular(8),
                                color: Colors.grey.shade50,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.calendar_today,
                                    color: theme.colorScheme.primary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _selectedDate == null
                                          ? 'Pilih Tanggal'
                                          : DateFormat(
                                              'd MMM yyyy',
                                              'id_ID',
                                            ).format(_selectedDate!),
                                      style: const TextStyle(fontSize: 16),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Time Picker
                        Expanded(
                          child: InkWell(
                            onTap: () => _pickTime(context),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 16,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade300),
                                borderRadius: BorderRadius.circular(8),
                                color: Colors.grey.shade50,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.access_time,
                                    color: theme.colorScheme.primary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _selectedTime == null
                                          ? 'Pilih Waktu'
                                          : _selectedTime!.format(context),
                                      style: const TextStyle(fontSize: 16),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),
                    CheckboxListTile(
                      title: const Text('Diwakili PIC Lapangan'),
                      value: _isRepresentedByPIC,
                      onChanged: (bool? value) {
                        setState(() {
                          _isRepresentedByPIC = value ?? false;
                        });
                        widget.onProjectChanged(_getUpdatedProject());
                      },
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                      activeColor: theme.colorScheme.primary,
                    ),
                    if (_isRepresentedByPIC)
                      Column(
                        children: [
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _picNameController,
                            decoration: const InputDecoration(
                              labelText: 'Nama PIC',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.person),
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _picPhoneController,
                            decoration: const InputDecoration(
                              labelText: 'No. Hp PIC',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.phone),
                            ),
                            keyboardType: TextInputType.phone,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
