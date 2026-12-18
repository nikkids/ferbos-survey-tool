import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;

// NOTE: Importing the real models from project_list_page.dart
import 'project_list_page.dart';

//==============================================================================
// MEDIA SYNC SERVICE - Handles communication with the Odoo server
//==============================================================================

class MediaSyncService {
  final String baseUrl;
  final String database;
  final String login;
  final String password;

  MediaSyncService({
    required this.baseUrl,
    required this.database,
    required this.login,
    required this.password,
  });

  /// Fetch existing media files for a project from Odoo
  Future<List<SurveyDokumentasiFile>> fetchProjectMedia({
    required String projectClientId,
  }) async {
    try {
      final url = Uri.parse('$baseUrl/project/get_media');
      final payload = {
        'db': database,
        'login': login,
        'password': password,
        'project_client_id': projectClientId,
      };

      print('🔄 Fetching existing media for project $projectClientId...');
      print('   URL: $url');
      print('   Payload: ${json.encode(payload)}'); // Log payload for checking

      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode(payload),
      );

      print('--- ODOO SERVER RESPONSE ---');
      print('Status Code: ${response.statusCode}');
      print('Response Body: ${response.body}');
      print('----------------------------');

      if (response.statusCode != 200) {
        print(
          '❌ Fetch media failed: Server returned status code ${response.statusCode}',
        );
        return [];
      }

      final responseData = json.decode(response.body);

      if (responseData['success'] == true) {
        final List<dynamic> filesJson = responseData['files'];
        print(
          '✅ Fetched ${filesJson.length} existing files from JSON response.',
        );
        return filesJson
            .map((json) => SurveyDokumentasiFile.fromOdooJson(json))
            .toList();
      } else {
        print('❌ Fetch media failed: ${responseData['error']}');
        return []; // Return empty list on failure
      }
    } catch (e) {
      print('❌ Fetch media exception: $e');
      return [];
    }
  }

  /// Upload *new* media files for a project to Odoo
  Future<Map<String, dynamic>> uploadProjectMedia({
    required String projectClientId,
    required List<Map<String, dynamic>> filesToUpload,
  }) async {
    if (filesToUpload.isEmpty) {
      print('ℹ️ No new files to upload.');
      return {'success': true, 'uploaded_count': 0, 'ids': []};
    }

    try {
      final url = Uri.parse('$baseUrl/project/upload_media');
      final filesData = await _prepareFilesData(filesToUpload);

      if (filesData.isEmpty && filesToUpload.isNotEmpty) {
        return {
          'success': false,
          'error': 'Failed to read file data on the device.',
        };
      }

      final payload = {
        'db': database,
        'login': login,
        'password': password,
        'project_client_id': projectClientId,
        'files': filesData,
      };

      print(
        '🔼 Uploading ${filesData.length} new files for project $projectClientId...',
      );

      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode(payload),
      );

      final responseData = json.decode(response.body);

      if (response.statusCode == 200 && responseData['success'] == true) {
        print('✅ Upload successful: ${responseData['uploaded_count']} files.');
        return {
          'success': true,
          'uploaded_count': responseData['uploaded_count'],
          'ids': responseData['ids'],
        };
      } else {
        print('❌ Upload media failed: ${responseData['error']}');
        return {
          'success': false,
          'error': responseData['error'] ?? 'Unknown error',
        };
      }
    } catch (e) {
      print('❌ Upload media exception: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<List<Map<String, dynamic>>> _prepareFilesData(
    List<Map<String, dynamic>> files,
  ) async {
    final List<Map<String, dynamic>> preparedFiles = [];
    for (var file in files) {
      try {
        final fileName = file['fileName'] as String;
        final fileBytes = file['fileBytes'] as Uint8List;
        final fileType = file['fileType'] as String;
        final ruanganId = file['ruanganId'] as String?;
        final komponenId = file['komponenId'] as String?;

        String base64Content = base64Encode(fileBytes);
        String mimetype = _getMimeType(fileName, fileType);

        preparedFiles.add({
          'fileName': fileName,
          'fileContent': base64Content,
          'mimetype': mimetype,
          'ruanganId': ruanganId,
          'komponenId': komponenId,
        });
      } catch (e) {
        print('⚠️ Failed to prepare file ${file['fileName']}: $e');
      }
    }
    return preparedFiles;
  }

  String _getMimeType(String fileName, String fileType) {
    final extension = fileName.split('.').last.toLowerCase();

    if (fileType == 'image') {
      switch (extension) {
        case 'jpg':
        case 'jpeg':
          return 'image/jpeg';
        case 'png':
          return 'image/png';
        case 'gif':
          return 'image/gif';
        case 'webp':
          return 'image/webp';
        default:
          return 'image/jpeg';
      }
    } else if (fileType == 'video') {
      switch (extension) {
        case 'mp4':
          return 'video/mp4';
        case 'mov':
          return 'video/quicktime';
        case 'avi':
          return 'video/x-msvideo';
        default:
          return 'video/mp4';
      }
    } else if (fileType == 'document') {
      switch (extension) {
        case 'pdf':
          return 'application/pdf';
        case 'doc':
          return 'application/msword';
        case 'docx':
          return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
        case 'xls':
          return 'application/vnd.ms-excel';
        case 'xlsx':
          return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
        case 'txt':
          return 'text/plain';
        default:
          return 'application/octet-stream';
      }
    }

    return 'application/octet-stream';
  }
}

//==============================================================================
// MODELS
//==============================================================================

class SurveyDokumentasiFile {
  final String id;
  final int? odooId;
  final String fileName;
  final String? filePath;
  Uint8List? fileBytes;
  final String fileType;
  final DateTime uploadedAt;
  final String? ruanganId;
  final String? komponenId;
  final bool isUploaded;
  final String? fileUrl;

  SurveyDokumentasiFile({
    required this.id,
    required this.fileName,
    this.filePath,
    this.fileBytes,
    required this.fileType,
    required this.uploadedAt,
    this.ruanganId,
    this.komponenId,
    this.isUploaded = false,
    this.fileUrl,
    this.odooId,
  });

  factory SurveyDokumentasiFile.fromOdooJson(Map<String, dynamic> json) {
    Uint8List? decodedBytes;
    if (json['file_content'] != null &&
        (json['file_content'] as String).isNotEmpty) {
      try {
        decodedBytes = base64Decode(json['file_content']);
      } catch (e) {
        print('❌ Failed to decode base64 string for ${json['file_name']}: $e');
      }
    }

    return SurveyDokumentasiFile(
      id: json['id'].toString(),
      odooId: json['id'],
      fileName: json['file_name'],
      fileType: json['file_type'],
      fileUrl: json['file_url'],
      fileBytes: decodedBytes,
      ruanganId: json['ruangan_id']?.toString(),
      komponenId: json['komponen_id']?.toString(),
      uploadedAt: DateTime.now(),
      isUploaded: true,
    );
  }

  Map<String, dynamic> toUploadMap() {
    return {
      'fileName': fileName,
      'fileBytes': fileBytes,
      'fileType': fileType,
      'ruanganId': ruanganId,
      'komponenId': komponenId,
    };
  }
}

//==============================================================================
// SURVEY PAGE - The main UI
//==============================================================================

class SurveyPage extends StatefulWidget {
  final Project project;
  final Function(Project) onProjectChanged;

  const SurveyPage({
    Key? key,
    required this.project,
    required this.onProjectChanged,
  }) : super(key: key);

  @override
  State<SurveyPage> createState() => _SurveyPageState();
}

class _SurveyPageState extends State<SurveyPage> with TickerProviderStateMixin {
  final ImagePicker _imagePicker = ImagePicker();

  final Map<String, List<SurveyDokumentasiFile>> _dokumentasiPerRuangan = {};
  final Map<String, List<SurveyDokumentasiFile>> _dokumentasiPerKomponen = {};
  List<SurveyDokumentasiFile> _dokumentasiUmum = [];

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  bool _isUploading = false;
  bool _isLoading = true;
  late MediaSyncService _mediaSyncService;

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

    _initializeDokumentasiLists();

    final String baseUrl = getBaseUrl();
    _mediaSyncService = MediaSyncService(
      baseUrl: baseUrl,
      database: OdooAuth.db,
      login: OdooAuth.login,
      password: OdooAuth.password,
    );

    _loadInitialData();
  }

  void _initializeDokumentasiLists() {
    if (widget.project.ruanganList != null) {
      for (var ruangan in widget.project.ruanganList!) {
        _dokumentasiPerRuangan[ruangan.id] = [];
        if (ruangan.komponenList != null) {
          for (var komponen in ruangan.komponenList!) {
            _dokumentasiPerKomponen[komponen.id] = [];
          }
        }
      }
    }
  }

  Future<void> _loadInitialData() async {
    final serverFiles = await _mediaSyncService.fetchProjectMedia(
      projectClientId: widget.project.id,
    );

    print('Sorting ${serverFiles.length} files from server...');
    for (var file in serverFiles) {
      bool assigned = false;
      if (file.komponenId != null &&
          _dokumentasiPerKomponen.containsKey(file.komponenId)) {
        print(
          '  -> Assigning "${file.fileName}" to Komponen ID: ${file.komponenId}',
        );
        _dokumentasiPerKomponen[file.komponenId!]!.add(file);
        assigned = true;
      } else if (file.ruanganId != null &&
          _dokumentasiPerRuangan.containsKey(file.ruanganId)) {
        print(
          '  -> Assigning "${file.fileName}" to Ruangan ID: ${file.ruanganId}',
        );
        _dokumentasiPerRuangan[file.ruanganId!]!.add(file);
        assigned = true;
      } else {
        print('  -> Assigning "${file.fileName}" to General Documentation.');
        _dokumentasiUmum.add(file);
        assigned = true;
      }
      if (!assigned) {
        print(
          '  -> ⚠️ WARNING: Could not assign "${file.fileName}". RuanganID: ${file.ruanganId}, KomponenID: ${file.komponenId}',
        );
      }
    }

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
      _fadeController.forward();
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _pickImageFromCamera({
    String? ruanganId,
    String? komponenId,
  }) async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
      );
      if (image != null) {
        await _addSingleDokumentasi(
          file: image,
          fileType: 'image',
          ruanganId: ruanganId,
          komponenId: komponenId,
        );
      }
    } catch (e) {
      _showSnackBar('Failed to take photo: $e');
    }
  }

  Future<void> _pickMultiImageFromGallery({
    String? ruanganId,
    String? komponenId,
  }) async {
    try {
      final List<XFile> images = await _imagePicker.pickMultiImage(
        imageQuality: 80,
      );
      if (images.isNotEmpty) {
        await _addMultipleDokumentasi(
          files: images,
          fileType: 'image',
          ruanganId: ruanganId,
          komponenId: komponenId,
        );
      }
    } catch (e) {
      _showSnackBar('Failed to select photos: $e');
    }
  }

  Future<void> _pickVideo({String? ruanganId, String? komponenId}) async {
    try {
      final XFile? video = await _imagePicker.pickVideo(
        source: ImageSource.camera,
        maxDuration: const Duration(minutes: 5),
      );
      if (video != null) {
        await _addSingleDokumentasi(
          file: video,
          fileType: 'video',
          ruanganId: ruanganId,
          komponenId: komponenId,
        );
      }
    } catch (e) {
      _showSnackBar('Failed to record video: $e');
    }
  }

  Future<void> _pickMultiDocument({
    String? ruanganId,
    String? komponenId,
  }) async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'txt', 'xlsx', 'xls'],
        allowMultiple: true,
        withData: true,
      );
      if (result != null && result.files.isNotEmpty) {
        await _addMultipleDokumentasi(
          files: result.files,
          fileType: 'document',
          ruanganId: ruanganId,
          komponenId: komponenId,
        );
      }
    } catch (e) {
      _showSnackBar('Failed to select documents: $e');
    }
  }

  Future<void> _addSingleDokumentasi({
    required XFile file,
    required String fileType,
    String? ruanganId,
    String? komponenId,
  }) async {
    try {
      final fileBytes = await file.readAsBytes();
      final dokumen = SurveyDokumentasiFile(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        fileName: file.name,
        filePath: kIsWeb ? null : file.path,
        fileBytes: fileBytes,
        fileType: fileType,
        uploadedAt: DateTime.now(),
        ruanganId: ruanganId,
        komponenId: komponenId,
        isUploaded: false,
      );

      setState(() {
        if (komponenId != null) {
          _dokumentasiPerKomponen
              .putIfAbsent(komponenId, () => [])
              .add(dokumen);
        } else if (ruanganId != null) {
          _dokumentasiPerRuangan.putIfAbsent(ruanganId, () => []).add(dokumen);
        } else {
          _dokumentasiUmum.add(dokumen);
        }
      });
      _showSnackBar('File added successfully');
    } catch (e) {
      _showSnackBar('Failed to process file: $e');
    }
  }

  Future<void> _addMultipleDokumentasi({
    required List<dynamic> files,
    required String fileType,
    String? ruanganId,
    String? komponenId,
  }) async {
    List<SurveyDokumentasiFile> newDokumenList = [];
    for (var file in files) {
      String? filePath;
      String fileName;
      Uint8List fileBytes;

      try {
        if (file is XFile) {
          filePath = kIsWeb ? null : file.path;
          fileName = file.name;
          fileBytes = await file.readAsBytes();
        } else if (file is PlatformFile) {
          fileName = file.name;
          filePath = kIsWeb ? null : file.path;
          fileBytes = file.bytes ?? await File(file.path!).readAsBytes();
        } else {
          continue;
        }

        newDokumenList.add(
          SurveyDokumentasiFile(
            id: UniqueKey().toString(),
            fileName: fileName,
            filePath: filePath,
            fileBytes: fileBytes,
            fileType: fileType,
            uploadedAt: DateTime.now(),
            ruanganId: ruanganId,
            komponenId: komponenId,
            isUploaded: false,
          ),
        );
      } catch (e) {
        _showSnackBar('Failed to process file ${file.name}');
      }
    }

    setState(() {
      if (komponenId != null) {
        _dokumentasiPerKomponen
            .putIfAbsent(komponenId, () => [])
            .addAll(newDokumenList);
      } else if (ruanganId != null) {
        _dokumentasiPerRuangan
            .putIfAbsent(ruanganId, () => [])
            .addAll(newDokumenList);
      } else {
        _dokumentasiUmum.addAll(newDokumenList);
      }
    });
    if (newDokumenList.isNotEmpty) {
      _showSnackBar('${newDokumenList.length} files added successfully.');
    }
  }

  void _removeDokumentasi(SurveyDokumentasiFile dokumen) {
    if (dokumen.isUploaded && dokumen.odooId != null) {
      print(
        'ℹ️ Deleting file from server (ID: ${dokumen.odooId}) is not implemented.',
      );
    }

    setState(() {
      if (dokumen.komponenId != null) {
        _dokumentasiPerKomponen[dokumen.komponenId]?.remove(dokumen);
      } else if (dokumen.ruanganId != null) {
        _dokumentasiPerRuangan[dokumen.ruanganId]?.remove(dokumen);
      } else {
        _dokumentasiUmum.remove(dokumen);
      }
    });
    _showSnackBar('File "${dokumen.fileName}" removed.');
  }

  Future<void> _submitSurvey() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Complete Survey?'),
        content: const Text(
          'Are you sure? This will upload all new documentation.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes, Complete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    setState(() => _isUploading = true);

    try {
      final allFilesToUpload = <Map<String, dynamic>>[];
      _dokumentasiUmum
          .where((doc) => !doc.isUploaded)
          .forEach((doc) => allFilesToUpload.add(doc.toUploadMap()));
      _dokumentasiPerRuangan.values.forEach(
        (docs) => docs
            .where((doc) => !doc.isUploaded)
            .forEach((doc) => allFilesToUpload.add(doc.toUploadMap())),
      );
      _dokumentasiPerKomponen.values.forEach(
        (docs) => docs
            .where((doc) => !doc.isUploaded)
            .forEach((doc) => allFilesToUpload.add(doc.toUploadMap())),
      );

      if (allFilesToUpload.isEmpty) {
        _showSnackBar('✅ No new files to upload. Survey completed.');
        if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
        return;
      }

      final result = await _mediaSyncService.uploadProjectMedia(
        projectClientId: widget.project.id,
        filesToUpload: allFilesToUpload,
      );

      if (mounted) {
        if (result['success'] == true) {
          final updatedProject = widget.project.copyWith();
          widget.onProjectChanged(updatedProject);
          _showSnackBar(
            '✅ Survey successful! ${result['uploaded_count']} new files uploaded.',
          );
          Navigator.of(context).popUntil((route) => route.isFirst);
        } else {
          _showSnackBar('❌ Upload failed: ${result['error']}');
        }
      }
    } catch (e) {
      if (mounted) _showSnackBar('❌ Failed to complete survey: $e');
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  void _showSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Survey Documentation'),
        actions: [
          if (_isUploading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16.0),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.save),
              tooltip: 'Complete Survey',
              onPressed: _submitSurvey,
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : FadeTransition(
              opacity: _fadeAnimation,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Upload Documentation',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Add photos, videos, or documents for project "${widget.project.name}".',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 24),
                    _buildDokumentasiUmumSection(theme),
                    const SizedBox(height: 24),
                    if (widget.project.ruanganList != null &&
                        widget.project.ruanganList!.isNotEmpty)
                      ...widget.project.ruanganList!
                          .map(
                            (ruangan) => _buildRuanganSection(ruangan, theme),
                          )
                          .toList(),
                    const SizedBox(height: 24),
                    _buildSubmitButton(theme),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildDokumentasiThumbnail(
    SurveyDokumentasiFile dokumen,
    ThemeData theme,
  ) {
    return GestureDetector(
      onTap: () {
        // --- PERUBAHAN DI SINI ---
        // Buka full screen viewer hanya untuk gambar
        if (dokumen.fileType == 'image') {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => FullScreenImageViewer(file: dokumen),
            ),
          );
        } else {
          // Beri tahu user jika preview tidak tersedia
          _showSnackBar('Preview is only available for images.');
        }
      },
      onLongPress: () => _showDeleteDokumentasiDialog(dokumen),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: _buildThumbnailContent(dokumen, theme),
          ),
          if (dokumen.isUploaded)
            Positioned(
              top: 4,
              left: 4,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.cloud_done,
                  color: Colors.white,
                  size: 14,
                ),
              ),
            ),
          Positioned(
            top: 4,
            right: 4,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(12),
              ),
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 16),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                onPressed: () => _showDeleteDokumentasiDialog(dokumen),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThumbnailContent(
    SurveyDokumentasiFile dokumen,
    ThemeData theme,
  ) {
    if (dokumen.fileType == 'image') {
      if (dokumen.fileBytes != null) {
        return Image.memory(
          dokumen.fileBytes!,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) =>
              _buildErrorThumbnail(theme, "Image Data Error"),
        );
      } else if (dokumen.isUploaded && dokumen.fileUrl != null) {
        return Image.network(
          dokumen.fileUrl!,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) =>
              _buildErrorThumbnail(theme, "Network Error"),
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return const Center(
              child: CircularProgressIndicator(strokeWidth: 2),
            );
          },
        );
      }
    } else if (dokumen.fileType == 'video') {
      return Container(
        color: Colors.black87,
        child: const Center(
          child: Icon(Icons.play_circle_outline, size: 48, color: Colors.white),
        ),
      );
    } else {
      return Container(
        color: theme.colorScheme.surfaceContainerHighest,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.insert_drive_file,
                size: 32,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  path
                      .extension(dokumen.fileName)
                      .toUpperCase()
                      .replaceAll('.', ''),
                  style: TextStyle(
                    fontSize: 10,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return _buildErrorThumbnail(theme, "Load Error");
  }

  Widget _buildErrorThumbnail(ThemeData theme, String errorText) {
    return Container(
      color: theme.colorScheme.errorContainer,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.broken_image, color: theme.colorScheme.onErrorContainer),
            const SizedBox(height: 4),
            Text(
              errorText,
              style: TextStyle(
                fontSize: 10,
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDokumentasiUmumSection(ThemeData theme) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.photo_library, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'General Documentation',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Photos or videos of the general survey location condition.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            _buildUploadButtons(theme: theme),
            const SizedBox(height: 16),
            _buildDokumentasiGrid(_dokumentasiUmum, theme),
          ],
        ),
      ),
    );
  }

  Widget _buildRuanganSection(Ruangan ruangan, ThemeData theme) {
    final komponenList = ruangan.komponenList ?? [];
    final dokumentasiRuangan = _dokumentasiPerRuangan[ruangan.id] ?? [];
    final totalFilesInRuangan =
        dokumentasiRuangan.length +
        (komponenList.fold<int>(
          0,
          (prev, komponen) =>
              prev + (_dokumentasiPerKomponen[komponen.id]?.length ?? 0),
        ));

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.dividerColor.withOpacity(0.5)),
      ),
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Icon(
          Icons.meeting_room_outlined,
          color: theme.colorScheme.primary,
        ),
        title: Text(
          ruangan.nama,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        subtitle: Text(
          'Floor ${ruangan.lantai} • $totalFilesInRuangan files',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(height: 1, thickness: 1),
                const SizedBox(height: 16),
                Text(
                  'Room Documentation',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                _buildUploadButtons(theme: theme, ruanganId: ruangan.id),
                const SizedBox(height: 16),
                _buildDokumentasiGrid(dokumentasiRuangan, theme),
                if (komponenList.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Text(
                        'Components',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(child: Divider(thickness: 1, height: 1)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ...komponenList
                      .map((komponen) => _buildKomponenSection(komponen, theme))
                      .toList(),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKomponenSection(Komponen komponen, ThemeData theme) {
    final dokumentasiKomponen = _dokumentasiPerKomponen[komponen.id] ?? [];
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  _getIconForKomponen(komponen.jenis),
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        komponen.jenis,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${komponen.daya} Watt',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${dokumentasiKomponen.length} files',
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildUploadButtons(
              theme: theme,
              ruanganId: komponen.ruanganId,
              komponenId: komponen.id,
              compact: true,
            ),
            const SizedBox(height: 12),
            _buildDokumentasiGrid(dokumentasiKomponen, theme),
          ],
        ),
      ),
    );
  }

  Widget _buildUploadButtons({
    required ThemeData theme,
    String? ruanganId,
    String? komponenId,
    bool compact = false,
  }) {
    if (compact) {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _buildCompactUploadButton(
            icon: Icons.camera_alt,
            label: 'Photo',
            onPressed: () => _pickImageFromCamera(
              ruanganId: ruanganId,
              komponenId: komponenId,
            ),
            theme: theme,
          ),
          _buildCompactUploadButton(
            icon: Icons.image,
            label: 'Gallery',
            onPressed: () => _pickMultiImageFromGallery(
              ruanganId: ruanganId,
              komponenId: komponenId,
            ),
            theme: theme,
          ),
          _buildCompactUploadButton(
            icon: Icons.videocam,
            label: 'Video',
            onPressed: () =>
                _pickVideo(ruanganId: ruanganId, komponenId: komponenId),
            theme: theme,
          ),
          _buildCompactUploadButton(
            icon: Icons.upload_file,
            label: 'Document',
            onPressed: () => _pickMultiDocument(
              ruanganId: ruanganId,
              komponenId: komponenId,
            ),
            theme: theme,
          ),
        ],
      );
    }
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        ElevatedButton.icon(
          onPressed: () => _pickImageFromCamera(
            ruanganId: ruanganId,
            komponenId: komponenId,
          ),
          icon: const Icon(Icons.camera_alt),
          label: const Text('Take Photo'),
        ),
        ElevatedButton.icon(
          onPressed: () => _pickMultiImageFromGallery(
            ruanganId: ruanganId,
            komponenId: komponenId,
          ),
          icon: const Icon(Icons.photo_library),
          label: const Text('Select Photos'),
        ),
        ElevatedButton.icon(
          onPressed: () =>
              _pickVideo(ruanganId: ruanganId, komponenId: komponenId),
          icon: const Icon(Icons.videocam),
          label: const Text('Record Video'),
        ),
        ElevatedButton.icon(
          onPressed: () =>
              _pickMultiDocument(ruanganId: ruanganId, komponenId: komponenId),
          icon: const Icon(Icons.upload_file),
          label: const Text('Select Document'),
        ),
      ],
    );
  }

  Widget _buildCompactUploadButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    required ThemeData theme,
  }) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        textStyle: const TextStyle(fontSize: 12),
      ),
    );
  }

  Widget _buildDokumentasiGrid(
    List<SurveyDokumentasiFile> dokumentasiList,
    ThemeData theme,
  ) {
    if (dokumentasiList.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.dividerColor.withOpacity(0.5)),
        ),
        child: Center(
          child: Column(
            children: [
              Icon(
                Icons.photo_library_outlined,
                size: 48,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 8),
              Text(
                'No documentation yet',
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
              Text(
                'Add files using the buttons above.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 1,
      ),
      itemCount: dokumentasiList.length,
      itemBuilder: (context, index) =>
          _buildDokumentasiThumbnail(dokumentasiList[index], theme),
    );
  }

  void _showDeleteDokumentasiDialog(SurveyDokumentasiFile dokumen) {
    final theme = Theme.of(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Documentation?'),
        content: Text(
          'Are you sure you want to delete "${dokumen.fileName}"? ${dokumen.isUploaded ? '\n\nThis file is already on the server.' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _removeDokumentasi(dokumen);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
              foregroundColor: theme.colorScheme.onError,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitButton(ThemeData theme) {
    final List<SurveyDokumentasiFile> allFiles = [];
    allFiles.addAll(_dokumentasiUmum);
    _dokumentasiPerRuangan.values.forEach(allFiles.addAll);
    _dokumentasiPerKomponen.values.forEach(allFiles.addAll);
    allFiles.sort((a, b) => a.fileName.compareTo(b.fileName));

    final newFilesToUploadCount = allFiles.where((d) => !d.isUploaded).length;
    final totalFileCount = allFiles.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.summarize_outlined,
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Survey Summary',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.onSecondaryContainer,
                          ),
                        ),
                        Text(
                          '$totalFileCount Total Files ($newFilesToUploadCount new)',
                          style: TextStyle(
                            color: theme.colorScheme.onSecondaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (allFiles.isNotEmpty) ...[
                const Divider(height: 24, thickness: 0.5),
                Text(
                  'File List:',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  constraints: const BoxConstraints(maxHeight: 180),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: allFiles.length,
                    itemBuilder: (context, index) {
                      final file = allFiles[index];
                      IconData icon;
                      switch (file.fileType) {
                        case 'image':
                          icon = Icons.image_outlined;
                          break;
                        case 'video':
                          icon = Icons.videocam_outlined;
                          break;
                        case 'document':
                          icon = Icons.description_outlined;
                          break;
                        default:
                          icon = Icons.insert_drive_file_outlined;
                      }

                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 6.0,
                          horizontal: 10.0,
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 40,
                              height: 40,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4.0),
                                child: file.fileType == 'image'
                                    ? _buildThumbnailContent(file, theme)
                                    : Container(
                                        color: theme
                                            .colorScheme
                                            .surfaceContainerHighest
                                            .withOpacity(0.5),
                                        child: Center(
                                          child: Icon(
                                            icon,
                                            size: 20,
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                file.fileName,
                                style: TextStyle(
                                  color: theme.colorScheme.onSecondaryContainer,
                                  fontSize: 13,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              file.isUploaded
                                  ? Icons.cloud_done
                                  : Icons.cloud_upload_outlined,
                              size: 16,
                              color: file.isUploaded
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSecondaryContainer
                                        .withOpacity(0.7),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _isUploading ? null : _submitSurvey,
          icon: _isUploading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.cloud_upload),
          label: Text(
            _isUploading ? 'Uploading...' : 'Upload & Complete Survey',
          ),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            textStyle: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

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
      default:
        return Icons.electrical_services_outlined;
    }
  }
}

//==============================================================================
// FULL SCREEN IMAGE VIEWER - A dedicated page for viewing images
//==============================================================================
class FullScreenImageViewer extends StatelessWidget {
  final SurveyDokumentasiFile file;

  const FullScreenImageViewer({Key? key, required this.file}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(file.fileName, style: const TextStyle(fontSize: 16)),
      ),
      body: Center(
        child: InteractiveViewer(
          panEnabled: true,
          minScale: 0.5,
          maxScale: 4.0,
          child: _buildImageContent(theme), // Helper method to build image
        ),
      ),
    );
  }

  /// Renders the image content, prioritizing local bytes then network URL.
  Widget _buildImageContent(ThemeData theme) {
    if (file.fileBytes != null) {
      return Image.memory(
        file.fileBytes!,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) =>
            _buildErrorPlaceholder(theme, "Image Data Error"),
      );
    } else if (file.isUploaded && file.fileUrl != null) {
      return Image.network(
        file.fileUrl!,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) =>
            _buildErrorPlaceholder(theme, "Network Error"),
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Center(
            child: CircularProgressIndicator(
              value: loadingProgress.expectedTotalBytes != null
                  ? loadingProgress.cumulativeBytesLoaded /
                        loadingProgress.expectedTotalBytes!
                  : null,
            ),
          );
        },
      );
    }
    return _buildErrorPlaceholder(theme, "Image Not Available");
  }

  /// Shows a placeholder in case of an error.
  Widget _buildErrorPlaceholder(ThemeData theme, String errorText) {
    return Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.broken_image, color: Colors.white70, size: 64),
          const SizedBox(height: 16),
          Text(
            errorText,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 16),
          ),
        ],
      ),
    );
  }
}
