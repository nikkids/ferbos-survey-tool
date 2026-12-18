import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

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

const _uuid = Uuid();

// Models like Komponen, Ruangan, ChecklistItem, TextSegment remain unchanged.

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

  Map<String, dynamic> toJson() => {
    'id': id,
    'jenis': jenis,
    'daya': daya,
    'notes': notes,
  };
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
    var komponen = (json['komponen_list'] as List?)
        ?.map((kJson) => Komponen.fromJson(kJson, ruanganId))
        .toList();

    return Ruangan(
      id: ruanganId,
      nama: json['nama_ruangan'],
      lantai: json['lantai'],
      komponenList: komponen,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'nama_ruangan': nama,
    'lantai': lantai,
    'komponen_list': komponenList?.map((k) => k.toJson()).toList(),
  };
}

class Project {
  final String id;
  final String name;
  final String customer;
  final String salesperson;

  Project({
    required this.id,
    required this.name,
    required this.customer,
    required this.salesperson,
  });

  factory Project.fromJson(Map<String, dynamic> json) {
    return Project(
      id: json['id'],
      name: json['name'],
      customer: json['customer'],
      salesperson: json['salesperson'],
    );
  }
}

class ChecklistItem {
  String id;
  String text;
  bool isChecked;

  ChecklistItem({required this.id, required this.text, this.isChecked = false});

  factory ChecklistItem.fromJson(Map<String, dynamic> json) {
    return ChecklistItem(
      id: json['id'],
      text: json['text'],
      isChecked: json['isChecked'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {'id': id, 'text': text, 'isChecked': isChecked};
  }
}

class Note {
  String id;
  String title;
  List<TextSegment> content;
  List<ChecklistItem> checklist;
  String? projectTag;
  DateTime lastModified;

  Note({
    required this.id,
    required this.title,
    required this.content,
    required this.checklist,
    this.projectTag,
    required this.lastModified,
  });

  factory Note.fromJson(Map<String, dynamic> json) {
    var checklistFromJson = json['checklist'] as List?;
    List<ChecklistItem> checklistList = checklistFromJson != null
        ? checklistFromJson.map((item) => ChecklistItem.fromJson(item)).toList()
        : [];

    final dynamic projectTagValue = json['projectTag'];

    List<TextSegment> contentList;
    if (json['content'] is List) {
      contentList = (json['content'] as List)
          .map((segmentJson) => TextSegment.fromJson(segmentJson))
          .toList();
    } else if (json['content'] is Map) {
      contentList = [TextSegment.fromJson(json['content'])];
    } else {
      contentList = [TextSegment(text: '')];
    }

    return Note(
      id: json['id'],
      title: json['title'],
      content: contentList,
      checklist: checklistList,
      projectTag: projectTagValue is String ? projectTagValue : null,
      lastModified: DateTime.parse(json['lastModified']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'content': content.map((segment) => segment.toJson()).toList(),
      'checklist': checklist.map((item) => item.toJson()).toList(),
      'projectTag': projectTag,
      'lastModified': lastModified.toIso8601String(),
    };
  }
}

class TextSegment {
  String text;
  bool isBold;
  bool isItalic;
  bool isUnderline;
  double fontSize;
  Color color;

  TextSegment({
    required this.text,
    this.isBold = false,
    this.isItalic = false,
    this.isUnderline = false,
    this.fontSize = 16.0,
    this.color = Colors.black,
  });

  TextSegment copyWith({
    String? text,
    bool? isBold,
    bool? isItalic,
    bool? isUnderline,
    double? fontSize,
    Color? color,
  }) {
    return TextSegment(
      text: text ?? this.text,
      isBold: isBold ?? this.isBold,
      isItalic: isItalic ?? this.isItalic,
      isUnderline: isUnderline ?? this.isUnderline,
      fontSize: fontSize ?? this.fontSize,
      color: color ?? this.color,
    );
  }

  factory TextSegment.fromJson(Map<String, dynamic> json) {
    return TextSegment(
      text: json['text'] ?? '',
      isBold: json['isBold'] ?? false,
      isItalic: json['isItalic'] ?? false,
      isUnderline: json['isUnderline'] ?? false,
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 16.0,
      color: Color(json['color'] ?? Colors.black.value),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'text': text,
      'isBold': isBold,
      'isItalic': isItalic,
      'isUnderline': isUnderline,
      'fontSize': fontSize,
      'color': color.value,
    };
  }
}

// =========================================================================
// LAYAR DAFTAR NOTES (NotesListScreen)
// =========================================================================

class NotesListScreen extends StatefulWidget {
  const NotesListScreen({Key? key}) : super(key: key);

  @override
  State<NotesListScreen> createState() => _NotesListScreenState();
}

class _NotesListScreenState extends State<NotesListScreen> {
  final String _baseUrl = kIsWeb
      ? 'http://localhost:8069/api'
      : (Platform.isAndroid
            ? 'http://10.0.2.2:8069/api'
            : 'http://localhost:8069/api');

  late Future<List<Note>> _notesFuture;

  @override
  void initState() {
    super.initState();
    _notesFuture = _fetchNotes();
  }

  Future<List<Note>> _fetchNotes() async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/notes'),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: json.encode(OdooAuth.credentials),
      );
      if (response.statusCode == 200) {
        final List<dynamic> jsonData = json.decode(
          utf8.decode(response.bodyBytes),
        );
        return jsonData.map((json) => Note.fromJson(json)).toList();
      } else {
        final errorBody = json.decode(utf8.decode(response.bodyBytes));
        throw Exception(
          'Failed to load notes: ${response.statusCode} - ${errorBody['error']}',
        );
      }
    } catch (e) {
      throw Exception('Failed to connect to the server: $e');
    }
  }

  Future<void> _saveOrUpdateNote(Note note) async {
    final isUpdating = (await _notesFuture).any((n) => n.id == note.id);
    final url = isUpdating ? '$_baseUrl/notes/${note.id}' : '$_baseUrl/notes';
    final method = isUpdating ? http.put : http.post;

    final requestBody = {...OdooAuth.credentials, 'payload': note.toJson()};

    try {
      final response = await method(
        Uri.parse(url),
        body: jsonEncode(requestBody),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        _refreshNotes();
      } else {
        final errorBody = json.decode(utf8.decode(response.bodyBytes));
        throw Exception(
          'Failed to save note: ${response.statusCode} - ${errorBody['error']}',
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: ${e.toString()}')));
      }
    }
  }

  Future<void> _apiDeleteNote(String id) async {
    final response = await http.delete(
      Uri.parse('$_baseUrl/notes/$id'),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
      body: json.encode(OdooAuth.credentials),
    );

    if (response.statusCode == 200) {
      _refreshNotes();
    } else {
      if (mounted) {
        final errorBody = json.decode(utf8.decode(response.bodyBytes));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete note: ${errorBody['error']}'),
          ),
        );
      }
    }
  }

  void _refreshNotes() {
    setState(() {
      _notesFuture = _fetchNotes();
    });
  }

  void _createNewNote() {
    final note = Note(
      id: _uuid.v4(),
      title: '',
      content: [TextSegment(text: '')],
      checklist: [],
      lastModified: DateTime.now(),
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NoteEditorScreen(
          note: note,
          onSave: (updatedNote) => _saveOrUpdateNote(updatedNote),
        ),
      ),
    ).then((_) => _refreshNotes());
  }

  void _editNote(Note note) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NoteEditorScreen(
          note: note,
          onSave: (updatedNote) => _saveOrUpdateNote(updatedNote),
        ),
      ),
    ).then((_) => _refreshNotes());
  }

  // ✅ --- UI REVAMP ---
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: Colors.grey[100],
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
          'Notes',
          style: TextStyle(
            color: theme.colorScheme.onPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        elevation: 4,
      ),
      body: FutureBuilder<List<Note>>(
        future: _notesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.note_add_outlined,
                    size: 80,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'No Notes Yet',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[700],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tap the + button to create a new note.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, color: Colors.grey[500]),
                  ),
                ],
              ),
            );
          }

          final notes = snapshot.data!;
          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: notes.length,
            itemBuilder: (context, index) {
              return _NoteCard(
                note: notes[index],
                onTap: () => _editNote(notes[index]),
                onDelete: () => _apiDeleteNote(notes[index].id),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _createNewNote,
        child: const Icon(Icons.add),
      ),
    );
  }
}

// ✅ --- NEW WIDGET: NoteCard for better UI ---
class _NoteCard extends StatelessWidget {
  final Note note;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _NoteCard({
    Key? key,
    required this.note,
    required this.onTap,
    required this.onDelete,
  }) : super(key: key);

  String _formatDateTime(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totalItems = note.checklist.length;
    final completedItems = note.checklist
        .where((item) => item.isChecked)
        .length;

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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
                child: Icon(
                  Icons.description_outlined,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      note.title.isEmpty ? 'Untitled Note' : note.title,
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
                      'Modified: ${_formatDateTime(note.lastModified)}',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        if (note.projectTag != null &&
                            note.projectTag!.isNotEmpty)
                          Chip(
                            avatar: Icon(
                              Icons.label_outline,
                              size: 14,
                              color: theme.colorScheme.primary,
                            ),
                            label: Text(note.projectTag!),
                            labelStyle: TextStyle(
                              color: theme.colorScheme.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                            backgroundColor: theme.colorScheme.primary
                                .withOpacity(0.1),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            visualDensity: VisualDensity.compact,
                            side: BorderSide.none,
                          ),
                        if (totalItems > 0)
                          Chip(
                            avatar: Icon(
                              Icons.checklist_rtl_outlined,
                              size: 14,
                              color: Colors.blueGrey[700],
                            ),
                            label: Text('$completedItems/$totalItems'),
                            labelStyle: TextStyle(
                              color: Colors.blueGrey[700],
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                            backgroundColor: Colors.blueGrey.withOpacity(0.1),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            visualDensity: VisualDensity.compact,
                            side: BorderSide.none,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.delete_outline, color: Colors.red.shade400),
                onPressed: onDelete,
                visualDensity: VisualDensity.compact,
                splashRadius: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =========================================================================
// LAYAR EDITOR NOTE (NoteEditorScreen)
// =========================================================================

class NoteEditorScreen extends StatefulWidget {
  final Note note;
  final Function(Note) onSave;

  const NoteEditorScreen({Key? key, required this.note, required this.onSave})
    : super(key: key);

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  late TextEditingController _titleController;
  late TextEditingController _contentController;
  late List<TextSegment> _segments;
  late String _previousText;
  late List<ChecklistItem> _checklistItems;
  final Map<String, TextEditingController> _checklistControllers = {};

  late String? _selectedProjectTag;
  late Future<List<Project>> _projectsFuture;

  bool _isBold = false;
  bool _isItalic = false;
  bool _isUnderline = false;
  double _fontSize = 16.0;
  Color _textColor = Colors.black;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.note.title);
    _segments = List.from(widget.note.content);
    _contentController = TextEditingController(
      text: _segments.map((s) => s.text).join(),
    );
    _previousText = _contentController.text;
    _checklistItems = List.from(widget.note.checklist);
    for (var item in _checklistItems) {
      _checklistControllers[item.id] = TextEditingController(text: item.text);
    }

    _selectedProjectTag = widget.note.projectTag;
    _projectsFuture = _fetchProjectsForTagging();
  }

  Future<List<Project>> _fetchProjectsForTagging() async {
    final String baseUrl = kIsWeb
        ? 'http://localhost:8069/api'
        : (Platform.isAndroid
              ? 'http://10.0.2.2:8069/api'
              : 'http://localhost:8069/api');
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/projects'),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: json.encode(OdooAuth.credentials),
      );

      if (response.statusCode == 200) {
        final List<dynamic> jsonData = json.decode(
          utf8.decode(response.bodyBytes),
        );
        return jsonData.map((json) => Project.fromJson(json)).toList();
      } else {
        throw Exception('Failed to load projects');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load project tags: $e')),
        );
      }
      return [];
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    _checklistControllers.forEach((_, controller) => controller.dispose());
    super.dispose();
  }

  void _saveNote() {
    _updateSegments(_contentController.text);
    _checklistItems.forEach((item) {
      item.text = _checklistControllers[item.id]?.text ?? '';
    });

    final updatedNote = Note(
      id: widget.note.id,
      title: _titleController.text.isEmpty
          ? 'Untitled Note'
          : _titleController.text,
      content: _segments,
      checklist: _checklistItems,
      projectTag: _selectedProjectTag,
      lastModified: DateTime.now(),
    );
    widget.onSave(updatedNote);
    Navigator.pop(context);
  }

  void _addChecklistItem() {
    setState(() {
      final newItem = ChecklistItem(id: _uuid.v4(), text: '');
      _checklistItems.add(newItem);
      _checklistControllers[newItem.id] = TextEditingController();
    });
  }

  void _removeChecklistItem(String id) {
    setState(() {
      _checklistItems.removeWhere((item) => item.id == id);
      _checklistControllers[id]?.dispose();
      _checklistControllers.remove(id);
    });
  }

  void _updateSegments(String text) {
    if (_segments.isEmpty || _segments.last.text.isEmpty) {
      _segments = [
        TextSegment(
          text: text,
          isBold: _isBold,
          isItalic: _isItalic,
          isUnderline: _isUnderline,
          fontSize: _fontSize,
          color: _textColor,
        ),
      ];
    } else {
      _segments.last = _segments.last.copyWith(
        text: text,
        isBold: _isBold,
        isItalic: _isItalic,
        isUnderline: _isUnderline,
        fontSize: _fontSize,
        color: _textColor,
      );
    }
  }

  void _toggleBulletPoint() {
    final controller = _contentController;
    final text = controller.text;
    final selection = controller.selection;
    const bullet = '• ';

    int lineStart = selection.baseOffset;
    while (lineStart > 0 && text[lineStart - 1] != '\n') {
      lineStart--;
    }

    int lineEnd = selection.baseOffset;
    while (lineEnd < text.length && text[lineEnd] != '\n') {
      lineEnd++;
    }

    final currentLine = text.substring(lineStart, lineEnd);
    final String newText;
    final int newOffset;

    if (currentLine.startsWith(bullet)) {
      newText =
          text.substring(0, lineStart) +
          currentLine.substring(bullet.length) +
          text.substring(lineEnd);
      newOffset = selection.baseOffset - bullet.length;
    } else {
      newText =
          text.substring(0, lineStart) +
          bullet +
          currentLine +
          text.substring(lineEnd);
      newOffset = selection.baseOffset + bullet.length;
    }

    setState(() {
      controller.text = newText;
      controller.selection = TextSelection.collapsed(
        offset: newOffset.clamp(0, newText.length),
      );
      _previousText = controller.text;
    });
  }

  void _handleAutoBullet(String currentText) {
    final controller = _contentController;
    final textLength = currentText.length;
    final previousTextLength = _previousText.length;
    final selection = controller.selection;

    if (textLength > previousTextLength &&
        selection.isValid &&
        selection.isCollapsed &&
        currentText.substring(selection.start - 1, selection.start) == '\n') {
      final cursorPosition = selection.start;
      var previousLineStart = currentText.lastIndexOf('\n', cursorPosition - 2);
      previousLineStart = (previousLineStart == -1) ? 0 : previousLineStart + 1;

      final previousLine = currentText.substring(
        previousLineStart,
        cursorPosition - 1,
      );
      const bullet = '• ';

      if (previousLine.startsWith(bullet)) {
        if (previousLine.trim() == '•') {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final newText =
                currentText.substring(0, previousLineStart) +
                currentText.substring(cursorPosition);
            controller.text = newText;
            controller.selection = TextSelection.collapsed(
              offset: previousLineStart,
            );
            _previousText = controller.text;
          });
        } else {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final newText =
                currentText.substring(0, cursorPosition) +
                bullet +
                currentText.substring(cursorPosition);
            controller.text = newText;
            controller.selection = TextSelection.collapsed(
              offset: cursorPosition + bullet.length,
            );
            _previousText = controller.text;
          });
        }
      }
    }
  }

  // ✅ --- UI REVAMP ---
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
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
          'Edit Note',
          style: TextStyle(color: theme.colorScheme.onPrimary),
        ),
        iconTheme: IconThemeData(color: theme.colorScheme.onPrimary),
        actions: [
          IconButton(
            icon: const Icon(Icons.save_outlined),
            onPressed: _saveNote,
          ),
        ],
      ),
      body: Column(
        children: [
          // --- IMPROVED TOOLBAR ---
          Material(
            elevation: 2,
            color: Colors.grey[100],
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.format_bold),
                    color: _isBold ? theme.colorScheme.primary : Colors.black54,
                    onPressed: () => setState(() => _isBold = !_isBold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.format_italic),
                    color: _isItalic
                        ? theme.colorScheme.primary
                        : Colors.black54,
                    onPressed: () => setState(() => _isItalic = !_isItalic),
                  ),
                  IconButton(
                    icon: const Icon(Icons.format_underline),
                    color: _isUnderline
                        ? theme.colorScheme.primary
                        : Colors.black54,
                    onPressed: () =>
                        setState(() => _isUnderline = !_isUnderline),
                  ),
                  IconButton(
                    icon: const Icon(Icons.format_list_bulleted),
                    color: Colors.black54,
                    onPressed: _toggleBulletPoint,
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_task),
                    color: Colors.black54,
                    tooltip: 'Add checklist item',
                    onPressed: _addChecklistItem,
                  ),
                  const VerticalDivider(indent: 8, endIndent: 8),
                  PopupMenuButton<double>(
                    icon: Icon(Icons.format_size, color: Colors.black54),
                    onSelected: (size) => setState(() => _fontSize = size),
                    itemBuilder: (context) => [
                      const PopupMenuItem(value: 12.0, child: Text('Small')),
                      const PopupMenuItem(value: 16.0, child: Text('Normal')),
                      const PopupMenuItem(value: 20.0, child: Text('Large')),
                      const PopupMenuItem(
                        value: 24.0,
                        child: Text('Extra Large'),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: Icon(Icons.color_lens, color: _textColor),
                    onPressed: () => _showColorPicker(context),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: TextField(
                      controller: _titleController,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Note Title',
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16.0,
                      vertical: 8.0,
                    ),
                    child: _buildProjectTagDropdown(),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 200),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TextField(
                        controller: _contentController,
                        maxLines: null,
                        style: TextStyle(
                          fontSize: _fontSize,
                          fontWeight: _isBold
                              ? FontWeight.bold
                              : FontWeight.normal,
                          fontStyle: _isItalic
                              ? FontStyle.italic
                              : FontStyle.normal,
                          decoration: _isUnderline
                              ? TextDecoration.underline
                              : null,
                          color: _textColor,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Start typing...',
                          border: InputBorder.none,
                        ),
                        onChanged: (text) {
                          _handleAutoBullet(text);
                          _updateSegments(text);
                          _previousText = text;
                        },
                      ),
                    ),
                  ),
                  if (_checklistItems.isNotEmpty)
                    const Divider(height: 1, thickness: 1),
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _checklistItems.length,
                    itemBuilder: (context, index) {
                      final item = _checklistItems[index];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                        child: Row(
                          children: [
                            Checkbox(
                              value: item.isChecked,
                              onChanged: (bool? value) {
                                setState(() {
                                  item.isChecked = value ?? false;
                                });
                              },
                            ),
                            Expanded(
                              child: TextField(
                                controller: _checklistControllers[item.id],
                                onChanged: (newText) => item.text = newText,
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  hintText: 'List to-do',
                                ),
                                style: TextStyle(
                                  decoration: item.isChecked
                                      ? TextDecoration.lineThrough
                                      : TextDecoration.none,
                                  color: item.isChecked ? Colors.grey : null,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, color: Colors.grey),
                              onPressed: () => _removeChecklistItem(item.id),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProjectTagDropdown() {
    return FutureBuilder<List<Project>>(
      future: _projectsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LinearProgressIndicator();
        }
        if (snapshot.hasError) {
          return Text('Error loading tags: ${snapshot.error}');
        }
        final projects = snapshot.data ?? [];
        final isTagValid = projects.any((p) => p.name == _selectedProjectTag);
        final validSelectedTag = isTagValid ? _selectedProjectTag : null;

        return DropdownButtonFormField<String>(
          value: validSelectedTag,
          hint: const Text('Pilih tag project'),
          isExpanded: true,
          decoration: InputDecoration(
            prefixIcon: Icon(Icons.label_outline, color: Colors.grey[600]),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8.0),
            ),
          ),
          items: [
            const DropdownMenuItem<String>(
              value: null,
              child: Text('No Tag', style: TextStyle(color: Colors.grey)),
            ),
            ...projects.map((Project project) {
              return DropdownMenuItem<String>(
                value: project.name,
                child: Text(project.name),
              );
            }).toList(),
          ],
          onChanged: (String? newValue) {
            setState(() {
              _selectedProjectTag = newValue;
            });
          },
        );
      },
    );
  }

  void _showColorPicker(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Choose Color'),
        content: Wrap(
          spacing: 8,
          runSpacing: 8,
          children:
              [
                    Colors.black,
                    Colors.red,
                    Colors.blue,
                    Colors.green,
                    Colors.orange,
                    Colors.purple,
                    Colors.brown,
                    Colors.pink,
                  ]
                  .map(
                    (color) => GestureDetector(
                      onTap: () {
                        setState(() => _textColor = color);
                        Navigator.pop(context);
                      },
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.grey),
                        ),
                      ),
                    ),
                  )
                  .toList(),
        ),
      ),
    );
  }
}
