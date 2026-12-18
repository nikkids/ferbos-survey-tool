import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';
import 'pipeline.dart';
import 'presurvey.dart';
import 'presurvey2.dart';
import 'presurvey3.dart';
import 'survey.dart';

const _uuid = Uuid();

// ==============================================================
// =============== AUTH & SERVER CONFIG =========================
// ==============================================================
class OdooAuth {
  static const String db = 'your_odoo_database_name';
  static const String login = 'user@example.com';
  static const String password = 'your_password';

  static Map<String, dynamic> get credentials => {
    'db': db,
    'login': login,
    'password': password,
  };
}

String getBaseUrl() {
  const odooPort = '8069';
  if (kIsWeb) return 'http://localhost:$odooPort/api';
  if (Platform.isAndroid) return 'http://10.0.2.2:$odooPort/api';
  return 'http://localhost:$odooPort/api';
}

final String _baseUrl = getBaseUrl();

// ==============================================================
// =============== DATA MODELS (No Changes) =====================
// ==============================================================
class Komponen {
  String id;
  String jenis;
  int daya;
  String notes;
  String ruanganId;

  Komponen({
    required this.id,
    this.jenis = 'AC',
    this.daya = 0,
    this.notes = '',
    required this.ruanganId,
  });

  factory Komponen.fromJson(Map<String, dynamic> json, String parentRuanganId) {
    return Komponen(
      id: json['id'] ?? _uuid.v4(),
      jenis: json['jenis'] ?? 'AC',
      daya: json['daya'] ?? 0,
      notes: json['notes'] ?? '',
      ruanganId: parentRuanganId,
    );
  }

  Map<String, dynamic> toJson() {
    return {'id': id, 'jenis': jenis, 'daya': daya, 'notes': notes};
  }
}

class Ruangan {
  String id;
  String nama;
  int lantai;
  List<Komponen>? komponenList;

  Ruangan({
    required this.id,
    this.nama = '',
    this.lantai = 1,
    this.komponenList,
  });

  factory Ruangan.fromJson(Map<String, dynamic> json) {
    final ruanganId = json['id'] ?? _uuid.v4();
    List<Komponen>? komponen;
    if (json['komponen_list'] != null) {
      final List<dynamic> komponenJson = json['komponen_list'];
      komponen = komponenJson
          .map((json) => Komponen.fromJson(json, ruanganId))
          .toList();
    }

    return Ruangan(
      id: ruanganId,
      nama: json['nama_ruangan'] ?? 'Tanpa Nama',
      lantai: json['lantai'] ?? 1,
      komponenList: komponen,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nama_ruangan': nama,
      'lantai': lantai,
      'komponen_list': komponenList?.map((k) => k.toJson()).toList(),
    };
  }
}

class DokumentasiFile {
  final String id;
  final String fileName;
  final String filePath;
  final String fileType;
  final DateTime uploadedAt;
  final String? ruanganId;
  final String? komponenId;

  DokumentasiFile({
    required this.id,
    required this.fileName,
    required this.filePath,
    required this.fileType,
    required this.uploadedAt,
    this.ruanganId,
    this.komponenId,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fileName': fileName,
      'filePath': filePath,
      'fileType': fileType,
      'uploadedAt': uploadedAt.toIso8601String(),
      'ruanganId': ruanganId,
      'komponenId': komponenId,
    };
  }
}

class Project {
  final String id;
  final String name;
  final String customer;
  final String salesperson;
  final String executionDate;

  final String? noHp;
  final String? alamat;
  final String? googleMapsUrl;
  final String? alasanEfisiensi;
  final String? masalahListrik;
  final String? rataRataTagihan;
  final String? dayaPln;
  final bool memilikiPlts;
  final int? jumlahLantai;
  final double? luasAreaPerLantai;
  final int? jumlahPenghuni;
  final List<Ruangan>? ruanganList;
  final String? surveyDate;
  final bool isRepresentedByPIC;
  final String? picName;
  final String? picPhoneNumber;
  final List<DokumentasiFile>? dokumentasiList;

  Project({
    required this.id,
    required this.name,
    required this.customer,
    required this.salesperson,
    required this.executionDate,
    this.noHp,
    this.alamat,
    this.googleMapsUrl,
    this.alasanEfisiensi,
    this.masalahListrik,
    this.rataRataTagihan,
    this.dayaPln,
    this.memilikiPlts = false,
    this.jumlahLantai,
    this.luasAreaPerLantai,
    this.jumlahPenghuni,
    this.ruanganList,
    this.surveyDate,
    this.isRepresentedByPIC = false,
    this.picName,
    this.picPhoneNumber,
    this.dokumentasiList,
  });

  Project copyWith({
    String? id,
    String? name,
    String? customer,
    String? salesperson,
    String? executionDate,
    String? noHp,
    String? alamat,
    String? googleMapsUrl,
    String? alasanEfisiensi,
    String? masalahListrik,
    String? rataRataTagihan,
    String? dayaPln,
    bool? memilikiPlts,
    int? jumlahLantai,
    double? luasAreaPerLantai,
    int? jumlahPenghuni,
    List<Ruangan>? ruanganList,
    String? surveyDate,
    bool? isRepresentedByPIC,
    String? picName,
    String? picPhoneNumber,
    List<DokumentasiFile>? dokumentasiList,
  }) {
    return Project(
      id: id ?? this.id,
      name: name ?? this.name,
      customer: customer ?? this.customer,
      salesperson: salesperson ?? this.salesperson,
      executionDate: executionDate ?? this.executionDate,
      noHp: noHp ?? this.noHp,
      alamat: alamat ?? this.alamat,
      googleMapsUrl: googleMapsUrl ?? this.googleMapsUrl,
      alasanEfisiensi: alasanEfisiensi ?? this.alasanEfisiensi,
      masalahListrik: masalahListrik ?? this.masalahListrik,
      rataRataTagihan: rataRataTagihan ?? this.rataRataTagihan,
      dayaPln: dayaPln ?? this.dayaPln,
      memilikiPlts: memilikiPlts ?? this.memilikiPlts,
      jumlahLantai: jumlahLantai ?? this.jumlahLantai,
      luasAreaPerLantai: luasAreaPerLantai ?? this.luasAreaPerLantai,
      jumlahPenghuni: jumlahPenghuni ?? this.jumlahPenghuni,
      ruanganList: ruanganList ?? this.ruanganList,
      surveyDate: surveyDate ?? this.surveyDate,
      isRepresentedByPIC: isRepresentedByPIC ?? this.isRepresentedByPIC,
      picName: picName ?? this.picName,
      picPhoneNumber: picPhoneNumber ?? this.picPhoneNumber,
      dokumentasiList: dokumentasiList ?? this.dokumentasiList,
    );
  }

  // --- Completion Logic ---
  bool get isPipelineComplete =>
      alamat != null && alamat!.isNotEmpty && noHp != null && noHp!.isNotEmpty;
  bool get isPreSurveyPart1Complete =>
      (rataRataTagihan != null && rataRataTagihan!.isNotEmpty) ||
      (dayaPln != null && dayaPln!.isNotEmpty && dayaPln != '-');
  bool get isPreSurveyPart2Complete =>
      ruanganList != null && ruanganList!.any((r) => r.nama.trim().isNotEmpty);
  bool get isPreSurveyPart3Complete =>
      surveyDate != null && surveyDate!.isNotEmpty;
  bool get isPreSurveyComplete =>
      isPreSurveyPart1Complete &&
      isPreSurveyPart2Complete &&
      isPreSurveyPart3Complete;

  // IMPROVED: Added a progress value for UI indicators
  double get progressValue {
    if (isPreSurveyComplete) return 1.0; // Survey is the final stage shown
    if (isPipelineComplete) return 0.5; // Halfway through
    return 0.1; // Just started
  }

  String get currentStageName {
    if (!isPipelineComplete) return 'Pipeline';
    if (!isPreSurveyComplete) return 'Pre-Survey';
    return 'Survey';
  }

  factory Project.fromJson(Map<String, dynamic> json) {
    List<Ruangan>? ruangan;
    if (json['ruangan_list'] != null && json['ruangan_list'] is List) {
      final List<dynamic> ruanganJson = json['ruangan_list'];
      ruangan = ruanganJson.map((json) => Ruangan.fromJson(json)).toList();
    }
    List<DokumentasiFile>? dokumentasi;

    String? safeParseString(dynamic value) {
      if (value is String) return value;
      if (value is bool) return null;
      if (value != null) return value.toString();
      return null;
    }

    return Project(
      id: json['id'],
      name: json['name'],
      customer: json['customer'],
      salesperson: json['salesperson'],
      executionDate:
          safeParseString(json['executionDate']) ??
          DateTime.now().toIso8601String(),
      noHp: safeParseString(json['noHp']),
      alamat: safeParseString(json['alamat']),
      googleMapsUrl: safeParseString(json['googleMapsUrl']),
      alasanEfisiensi: safeParseString(json['alasanEfisiensi']),
      masalahListrik: safeParseString(json['masalahListrik']),
      rataRataTagihan: safeParseString(json['rataRataTagihan']),
      dayaPln: safeParseString(json['dayaPln']),
      memilikiPlts: json['memilikiPlts'] ?? false,
      jumlahLantai: json['jumlahLantai'],
      luasAreaPerLantai: (json['luasAreaPerLantai'] as num?)?.toDouble(),
      jumlahPenghuni: json['jumlahPenghuni'],
      ruanganList: ruangan,
      surveyDate: safeParseString(json['surveyDate']),
      isRepresentedByPIC: json['isRepresentedByPIC'] ?? false,
      picName: safeParseString(json['picName']),
      picPhoneNumber: safeParseString(json['picPhoneNumber']),
      dokumentasiList: dokumentasi,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'customer': customer,
      'salesperson': salesperson,
      'executionDate': executionDate,
      'noHp': noHp,
      'alamat': alamat,
      'googleMapsUrl': googleMapsUrl,
      'alasanEfisiensi': alasanEfisiensi,
      'masalahListrik': masalahListrik,
      'rataRataTagihan': rataRataTagihan,
      'dayaPln': dayaPln,
      'memilikiPlts': memilikiPlts,
      'jumlahLantai': jumlahLantai,
      'luasAreaPerLantai': luasAreaPerLantai,
      'jumlahPenghuni': jumlahPenghuni,
      'ruangan_list': ruanganList?.map((r) => r.toJson()).toList() ?? [],
      'surveyDate': surveyDate,
      'isRepresentedByPIC': isRepresentedByPIC,
      'picName': picName,
      'picPhoneNumber': picPhoneNumber,
    };
  }
}

// ==============================================================
// =================== WRAPPER WIDGET ===========================
// ==============================================================
class Projectlistpage extends StatelessWidget {
  const Projectlistpage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return const ProjectListScreen();
  }
}

// ==============================================================
// ================ LAYAR UTAMA DENGAN STATE ====================
// ==============================================================
class ProjectListScreen extends StatefulWidget {
  const ProjectListScreen({Key? key}) : super(key: key);

  @override
  State<ProjectListScreen> createState() => _ProjectListScreenState();
}

class _ProjectListScreenState extends State<ProjectListScreen> {
  List<Project> _allProjects = [];
  bool _isLoading = true;
  String? _error;

  String selectedCustomerFilter = 'All Customers';
  String selectedSalespersonFilter = 'All Salespersons';
  bool isGridView = true;

  final TextEditingController _searchController = TextEditingController();

  // --- Lifecycle and Data Fetching (Largely Unchanged) ---
  @override
  void initState() {
    super.initState();
    _fetchProjects();
    _searchController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchProjects() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/projects'),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: json.encode(OdooAuth.credentials),
      );

      if (response.statusCode == 200) {
        final List<dynamic> projectJson = json.decode(
          utf8.decode(response.bodyBytes),
        );
        if (mounted) {
          setState(() {
            _allProjects = projectJson
                .map((json) => Project.fromJson(json))
                .toList();
          });
        }
      } else {
        final errorBody = json.decode(utf8.decode(response.bodyBytes));
        throw Exception(
          'Failed to load data: ${response.statusCode} - ${errorBody['error']}',
        );
      }
    } catch (e) {
      if (mounted)
        setState(() => _error = "An error occurred: ${e.toString()}");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _addProject(Project project) async {
    try {
      final requestBody = {
        ...OdooAuth.credentials,
        'payload': project.toJson(),
      };

      final response = await http.post(
        Uri.parse('$_baseUrl/projects'),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: json.encode(requestBody),
      );

      if (response.statusCode == 201) {
        _fetchProjects(); // Refresh to get the definitive state from server
      } else {
        final errorBody = json.decode(utf8.decode(response.bodyBytes));
        throw Exception(
          'Failed to create project: ${response.statusCode} - ${errorBody['error']}',
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _updateProject(Project project) async {
    try {
      final requestBody = {
        ...OdooAuth.credentials,
        'payload': project.toJson(),
      };

      final response = await http.put(
        Uri.parse('$_baseUrl/projects/${project.id}'),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: json.encode(requestBody),
      );

      if (response.statusCode == 200) {
        _fetchProjects();
      } else {
        final errorBody = json.decode(utf8.decode(response.bodyBytes));
        throw Exception(
          'Failed to update project: ${response.statusCode} - ${errorBody['error']}',
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update: ${e.toString()}')),
        );
      }
    }
  }

  void _handleSurveyResult(Project project) {
    final index = _allProjects.indexWhere((p) => p.id == project.id);
    if (index != -1) {
      _updateProject(project);
    } else {
      _addProject(project);
    }
  }

  // --- Navigation (Unchanged) ---
  void _navigateToNewProject() async {
    final newProject = Project(
      id: _uuid.v4(),
      name: '',
      customer: '',
      salesperson: 'Jibril Nikki',
      executionDate: DateTime.now().toIso8601String(),
    );
    _navigateToPipeline(newProject);
  }

  void _navigateToSurvey(Project project) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            SurveyPage(project: project, onProjectChanged: _handleSurveyResult),
      ),
    );
  }

  void _navigateToPipeline(Project project) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SurveyInputPage(
          project: project,
          onProjectChanged: _handleSurveyResult,
        ),
      ),
    );
  }

  void _navigateToPreSurvey(Project project) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PreSurveyPage(
          project: project,
          onProjectChanged: _handleSurveyResult,
        ),
      ),
    );
  }

  void _navigateToPreSurvey2(Project project) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PreSurveyPage2(
          project: project,
          onProjectChanged: _handleSurveyResult,
        ),
      ),
    );
  }

  void _navigateToPreSurvey3(Project project) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PreSurveyPage3(
          project: project,
          onProjectChanged: _handleSurveyResult,
        ),
      ),
    );
  }

  void _navigateToCorrectPreSurveyStep(Project project) {
    if (!project.isPreSurveyPart1Complete) {
      _navigateToPreSurvey(project);
    } else if (!project.isPreSurveyPart2Complete) {
      _navigateToPreSurvey2(project);
    } else {
      _navigateToPreSurvey3(project);
    }
  }

  // --- Getters for Filtering (Unchanged) ---
  List<String> get uniqueCustomers => [
    'All Customers',
    ..._allProjects.map((p) => p.customer).toSet(),
  ];
  List<String> get uniqueSalespersons => [
    'All Salespersons',
    ..._allProjects.map((p) => p.salesperson).toSet(),
  ];

  List<Project> get filteredProjects {
    final searchQuery = _searchController.text.toLowerCase();
    return _allProjects.where((project) {
      final bool matchesCustomer =
          selectedCustomerFilter == 'All Customers' ||
          project.customer == selectedCustomerFilter;
      final bool matchesSalesperson =
          selectedSalespersonFilter == 'All Salespersons' ||
          project.salesperson == selectedSalespersonFilter;
      final bool matchesSearch =
          searchQuery.isEmpty ||
          project.name.toLowerCase().contains(searchQuery);
      return matchesCustomer && matchesSalesperson && matchesSearch;
    }).toList();
  }

  // --- Dialogs ---
  void _showProjectOptionsDialog(Project project) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Project Stage', textAlign: TextAlign.center),
          contentPadding: const EdgeInsets.symmetric(vertical: 20.0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _buildStepTile(
                title: 'Pipeline',
                subtitle: project.isPipelineComplete
                    ? 'Data awal selesai'
                    : 'Lengkapi data awal',
                isCompleted: project.isPipelineComplete,
                isCurrentStep: !project.isPipelineComplete,
                isEnabled: true,
                onTap: () {
                  Navigator.of(context).pop();
                  _navigateToPipeline(project);
                },
              ),
              _buildStepTile(
                title: 'Pre-Survey',
                subtitle: project.isPreSurveyComplete
                    ? 'Data teknis selesai'
                    : 'Lengkapi data teknis',
                isCompleted: project.isPreSurveyComplete,
                isCurrentStep:
                    project.isPipelineComplete && !project.isPreSurveyComplete,
                isEnabled: project.isPipelineComplete,
                onTap: () {
                  Navigator.of(context).pop();
                  _navigateToCorrectPreSurveyStep(project);
                },
              ),
              _buildStepTile(
                title: 'Survey',
                subtitle: project.isPreSurveyComplete
                    ? 'Mulai survey lapangan'
                    : 'Terkunci',
                isCompleted:
                    false, // Assuming survey is never 'completed' in this view
                isCurrentStep:
                    project.isPipelineComplete && project.isPreSurveyComplete,
                isEnabled: project.isPreSurveyComplete,
                isLastStep: true,
                onTap: () {
                  Navigator.of(context).pop();
                  _navigateToSurvey(project);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _showFilterDialog(String filterType) {
    final List<String> options = filterType == 'Customer'
        ? uniqueCustomers
        : uniqueSalespersons;
    final String currentValue = filterType == 'Customer'
        ? selectedCustomerFilter
        : selectedSalespersonFilter;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Filter by $filterType'),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: options.length,
              itemBuilder: (context, index) {
                final option = options[index];
                return ListTile(
                  title: Text(option),
                  trailing: option == currentValue
                      ? Icon(
                          Icons.check,
                          color: Theme.of(context).colorScheme.primary,
                        )
                      : null,
                  onTap: () {
                    setState(() {
                      if (filterType == 'Customer') {
                        selectedCustomerFilter = option;
                      } else {
                        selectedSalespersonFilter = option;
                      }
                    });
                    Navigator.pop(context);
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }

  // ==============================================================
  // ===================== NEW: BUILD METHODS =====================
  // ==============================================================
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: Colors.grey[100], // IMPROVED: Background color
      appBar: AppBar(
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [theme.colorScheme.primary, theme.primaryColorDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        title: Text(
          'Projects',
          style: TextStyle(
            color: theme.colorScheme.onPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        elevation: 4,
      ),
      // IMPROVED: Added pull-to-refresh
      body: RefreshIndicator(
        onRefresh: _fetchProjects,
        child: Column(
          children: [
            _buildHeaderControls(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.red.shade700, fontSize: 16),
          ),
        ),
      );
    }
    if (filteredProjects.isEmpty) return _buildEmptyState();

    // IMPROVED: AnimatedSwitcher for smoother view changes
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: isGridView
          ? _buildProjectGrid(key: const ValueKey('grid'))
          : _buildProjectList(key: const ValueKey('list')),
    );
  }

  // REFACTORED: Combined Filter and Action bars into a single header
  Widget _buildHeaderControls() {
    final theme = Theme.of(context);
    return Material(
      elevation: 2,
      child: Container(
        padding: const EdgeInsets.all(16.0),
        color: theme.scaffoldBackgroundColor,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search project name...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 20),
                              onPressed: () => _searchController.clear(),
                            )
                          : null,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _buildViewToggleButton(),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildFilterChip(
                    'Customer',
                    selectedCustomerFilter,
                    () => _showFilterDialog('Customer'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildFilterChip(
                    'Salesperson',
                    selectedSalespersonFilter,
                    () => _showFilterDialog('Salesperson'),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: _navigateToNewProject,
                  icon: const Icon(Icons.add, size: 20),
                  label: const Text('New'),
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, String value, VoidCallback onTap) {
    final theme = Theme.of(context);
    bool isDefault = value.startsWith('All');
    return ActionChip(
      onPressed: onTap,
      avatar: Icon(
        isDefault ? Icons.filter_list_off : Icons.filter_list,
        size: 16,
        color: isDefault
            ? theme.colorScheme.onSurfaceVariant
            : theme.colorScheme.primary,
      ),
      label: Text(
        value,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: isDefault
              ? theme.colorScheme.onSurfaceVariant
              : theme.colorScheme.primary,
          fontWeight: isDefault ? FontWeight.normal : FontWeight.bold,
        ),
      ),
      backgroundColor: isDefault
          ? Colors.grey.shade200
          : theme.colorScheme.primaryContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isDefault ? Colors.grey.shade300 : theme.colorScheme.primary,
          width: 1,
        ),
      ),
    );
  }

  Widget _buildViewToggleButton() {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: () => setState(() => isGridView = true),
            icon: const Icon(Icons.grid_view_rounded),
            color: isGridView
                ? theme.colorScheme.onPrimary
                : theme.colorScheme.onSurfaceVariant,
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(
              backgroundColor: isGridView
                  ? theme.colorScheme.primary
                  : Colors.transparent,
            ),
          ),
          IconButton(
            onPressed: () => setState(() => isGridView = false),
            icon: const Icon(Icons.view_list_rounded),
            color: !isGridView
                ? theme.colorScheme.onPrimary
                : theme.colorScheme.onSurfaceVariant,
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(
              backgroundColor: !isGridView
                  ? theme.colorScheme.primary
                  : Colors.transparent,
            ),
          ),
        ],
      ),
    );
  }

  // IMPROVED: Upgraded Step Tile Dialog UI
  Widget _buildStepTile({
    required String title,
    required String subtitle,
    required bool isCompleted,
    required bool isCurrentStep,
    required bool isEnabled,
    bool isLastStep = false,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    IconData iconData;
    Color iconColor;
    Color circleColor;

    if (isCompleted) {
      iconData = Icons.check;
      iconColor = Colors.white;
      circleColor = Colors.green;
    } else if (isCurrentStep) {
      iconData = Icons.play_arrow;
      iconColor = Colors.white;
      circleColor = theme.colorScheme.primary;
    } else {
      iconData = Icons.lock;
      iconColor = Colors.grey.shade600;
      circleColor = Colors.grey.shade300;
    }

    return InkWell(
      onTap: isEnabled ? onTap : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
        child: Row(
          children: [
            Column(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: isEnabled
                      ? circleColor
                      : Colors.grey.shade300,
                  child: Icon(iconData, size: 18, color: iconColor),
                ),
                if (!isLastStep)
                  Container(
                    height: 25,
                    width: 2,
                    color: isCompleted ? Colors.green : Colors.grey.shade300,
                  ),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isEnabled
                          ? theme.colorScheme.onSurface
                          : Colors.grey.shade500,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            if (isEnabled) const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  Widget _buildProjectGrid({Key? key}) {
    final projects = filteredProjects;
    return GridView.builder(
      key: key,
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 0.85,
      ),
      itemCount: projects.length,
      itemBuilder: (context, index) => ProjectCard(
        project: projects[index],
        onTap: () => _showProjectOptionsDialog(projects[index]),
      ),
    );
  }

  Widget _buildProjectList({Key? key}) {
    final projects = filteredProjects;
    return ListView.builder(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: projects.length,
      itemBuilder: (context, index) => ProjectListTile(
        project: projects[index],
        onTap: () => _showProjectOptionsDialog(projects[index]),
      ),
    );
  }

  // IMPROVED: More engaging empty state
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.folder_off_outlined, size: 80, color: Colors.grey[400]),
          const SizedBox(height: 20),
          Text(
            'No Projects Found',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _allProjects.isEmpty
                ? 'Pull down to refresh or add a new project.'
                : 'Try adjusting your search or filter.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.grey[500]),
          ),
        ],
      ),
    );
  }
}

// ================================================================
// ========== NEW: REDESIGNED PROJECT CARD (GRID) =================
// ================================================================
class ProjectCard extends StatelessWidget {
  final Project project;
  final VoidCallback onTap;

  const ProjectCard({Key? key, required this.project, required this.onTap})
    : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 4,
      shadowColor: Colors.black.withOpacity(0.1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- Header with Gradient and Progress ---
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [theme.colorScheme.primary, theme.primaryColorDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    project.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),

                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: project.progressValue,
                      backgroundColor: Colors.white.withOpacity(0.3),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // --- Info Section ---
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildInfoRow(Icons.business_center, project.customer),
                        const SizedBox(height: 5),
                        _buildInfoRow(Icons.person, project.salesperson),
                      ],
                    ),
                    const Spacer(),
                    // MODIFIED: Show both creation and survey date
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (project.surveyDate != null &&
                            project.surveyDate!.isNotEmpty) ...[
                          _buildDateBadge(
                            date: project.surveyDate!,
                            label: "Jadwal Survey",
                            icon: Icons.event_available_rounded,
                            context: context,
                            isPrimary: true,
                          ),
                          const SizedBox(height: 3),
                        ],
                        _buildDateBadge(
                          date: project.executionDate,
                          label: "Tgl. Dibuat",
                          icon: Icons.calendar_today_rounded,
                          context: context,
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

  Widget _buildInfoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 14, color: Colors.grey[600]),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 13, color: Colors.grey[800]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  // MODIFIED: Updated _buildDateBadge to be more flexible
  Widget _buildDateBadge({
    required String date,
    required String label,
    required IconData icon,
    required BuildContext context,
    bool isPrimary = false,
  }) {
    final theme = Theme.of(context);
    final Color color = isPrimary
        ? theme.colorScheme.primary
        : Colors.grey.shade700;
    final Color bgColor = isPrimary
        ? theme.colorScheme.primary.withOpacity(0.1)
        : Colors.grey.shade200;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 6),
          // Added a label to distinguish dates
          Text(
            '$label: ${formatTanggal(date)}',
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ================================================================
// ========== NEW: REDESIGNED PROJECT TILE (LIST) =================
// ================================================================
class ProjectListTile extends StatelessWidget {
  final Project project;
  final VoidCallback onTap;

  const ProjectListTile({Key? key, required this.project, required this.onTap})
    : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shadowColor: Colors.black.withOpacity(0.05),
      shape: RoundedRectangleBorder(
        side: BorderSide(color: Colors.grey.shade200, width: 1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              // VISUAL IMPROVEMENT: Status icon
              CircleAvatar(
                radius: 24,
                backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
                child: Icon(
                  project.isPreSurveyComplete
                      ? Icons.check_circle
                      : project.isPipelineComplete
                      ? Icons.pending_actions
                      : Icons.add_business,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      project.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      project.customer,
                      style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    // VISUAL IMPROVEMENT: Stage Chip
                    Chip(
                      label: Text(project.currentStageName),
                      labelStyle: TextStyle(
                        color: theme.colorScheme.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                      backgroundColor: theme.colorScheme.primary.withOpacity(
                        0.1,
                      ),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      side: BorderSide.none,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // MODIFIED: Show both dates clearly
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (project.surveyDate != null &&
                      project.surveyDate!.isNotEmpty) ...[
                    _buildDateRow(
                      icon: Icons.event_available_rounded,
                      date: project.surveyDate!,
                      label: 'Jadwal Survey',
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 4),
                  ],
                  _buildDateRow(
                    icon: Icons.calendar_today_rounded,
                    date: project.executionDate,
                    label: 'Tgl. Dibuat',
                    color: Colors.grey.shade700,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    project.salesperson,
                    style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // NEW HELPER WIDGET for list view dates
  Widget _buildDateRow({
    required IconData icon,
    required String date,
    required String label,
    required Color color,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 14),
        const SizedBox(width: 5),
        Text(
          '$label: ${formatTanggal(date)}',
          style: TextStyle(
            fontSize: 12,
            color: color,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

// --- Helper Functions ---
String formatTanggal(String isoDate) {
  try {
    final dateTime = DateTime.parse(isoDate);
    // Using a more compact date format for better fit
    return DateFormat('dd MMM yyyy', 'id_ID').format(dateTime);
  } catch (e) {
    return isoDate;
  }
}
