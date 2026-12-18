import 'dart:convert';
import 'dart:io';
import 'package:shelf_cors_headers/shelf_cors_headers.dart';
import 'package:postgres/postgres.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_router/shelf_router.dart';

// --- Kredensial Database ---
// Pastikan untuk mengganti ini dengan kredensial Anda jika berbeda
final _dbHost = Platform.environment['DB_HOST'] ?? 'localhost';
final _dbPort = int.tryParse(Platform.environment['DB_PORT'] ?? '') ?? 5432;
final _dbName = Platform.environment['DB_NAME'] ?? 'ferbos_db';
final _dbUsername = Platform.environment['DB_USER'] ?? 'postgres';
final _dbPassword = Platform.environment['DB_PASSWORD'] ?? 'your_password';
late final PostgreSQLConnection _connection;

// =====================================================
// ================= HANDLERS UNTUK NOTES ===============
// =====================================================

Future<Response> _getNotes(Request request) async {
  final results = await _connection.query(
    'SELECT * FROM notes ORDER BY last_modified DESC',
  );
  final notes = results.map((row) {
    final rowMap = row.toColumnMap();
    // Ganti nama kolom dari snake_case (database) ke camelCase (JSON)
    rowMap['projectTag'] = rowMap.remove('project_tag');
    rowMap['last_modified'] = (rowMap['last_modified'] as DateTime)
        .toIso8601String();
    return rowMap;
  }).toList();
  return Response.ok(
    jsonEncode(notes),
    headers: {'Content-Type': 'application/json'},
  );
}

Future<Response> _createNote(Request request) async {
  final body = jsonDecode(await request.readAsString());
  await _connection.query(
    'INSERT INTO notes (id, title, content, last_modified, checklist, project_tag) VALUES (@id, @title, @content, @last_modified, @checklist, @project_tag)',
    substitutionValues: {
      'id': body['id'],
      'title': body['title'],
      'content': jsonEncode(body['content']),
      'last_modified': body['lastModified'],
      'checklist': jsonEncode(body['checklist']),
      'project_tag': body['projectTag'],
    },
  );
  return Response.ok('Note created');
}

Future<Response> _updateNote(Request request, String id) async {
  final body = jsonDecode(await request.readAsString());
  await _connection.query(
    'UPDATE notes SET title = @title, content = @content, last_modified = @last_modified, checklist = @checklist, project_tag = @project_tag WHERE id = @id',
    substitutionValues: {
      'id': id,
      'title': body['title'],
      'content': jsonEncode(body['content']),
      'last_modified': body['lastModified'],
      'checklist': jsonEncode(body['checklist']),
      'project_tag': body['projectTag'],
    },
  );
  return Response.ok('Note updated');
}

Future<Response> _deleteNote(Request request, String id) async {
  await _connection.query(
    'DELETE FROM notes WHERE id = @id',
    substitutionValues: {'id': id},
  );
  return Response.ok('Note deleted');
}

// =====================================================
// ============== HANDLERS UNTUK PROJECTS ==============
// =====================================================

Future<Response> _getProjects(Request request) async {
  try {
    // Query mengambil semua project dan menggabungkannya dengan data ruangan
    final results = await _connection.query('''
      SELECT 
        p.*, 
        r.id as ruangan_id, 
        r.nama_ruangan, 
        r.lantai,
        r.komponen_list
      FROM 
        projects p
      LEFT JOIN 
        ruangan r ON p.id = r.project_id
      ORDER BY 
        p.name, r.lantai
    ''');

    // Mengelompokkan ruangan ke dalam project yang sesuai
    final Map<String, Map<String, dynamic>> projectsMap = {};
    for (final row in results) {
      final rowMap = row.toColumnMap();
      final projectId = rowMap['id'];

      if (!projectsMap.containsKey(projectId)) {
        projectsMap[projectId] = rowMap;
        projectsMap[projectId]!['ruangan_list'] = [];
      }

      if (rowMap['ruangan_id'] != null) {
        final komponenList = rowMap['komponen_list'] ?? [];
        projectsMap[projectId]!['ruangan_list'].add({
          'id': rowMap['ruangan_id'],
          'nama_ruangan': rowMap['nama_ruangan'],
          'lantai': rowMap['lantai'],
          'komponen_list': komponenList,
        });
      }
    }

    // Membersihkan field-field sementara yang tidak diperlukan di JSON akhir
    projectsMap.values.forEach((project) {
      project.remove('ruangan_id');
      project.remove('nama_ruangan');
      project.remove('lantai');
      project.remove('komponen_list');
    });

    final projects = projectsMap.values.toList();

    return Response.ok(
      jsonEncode(
        projects,
        toEncodable: (object) {
          if (object is DateTime) {
            return object.toIso8601String();
          }
          return object;
        },
      ),
      headers: {'Content-Type': 'application/json'},
    );
  } catch (e, stackTrace) {
    print('Error fetching projects: $e');
    print(stackTrace);
    return Response.internalServerError(body: 'Error fetching projects: $e');
  }
}

Future<Response> _createProject(Request request) async {
  try {
    final body = jsonDecode(await request.readAsString());
    final List<dynamic>? ruanganList = body['ruangan_list'];

    await _connection.transaction((ctx) async {
      // Memasukkan data ke tabel projects
      await ctx.query(
        '''
        INSERT INTO projects (
          id, name, customer, salesperson, execution_date, survey_date,
          no_hp, alamat, google_maps_url, alasan_efisiensi,
          masalah_listrik, rata_rata_tagihan, daya_pln, memiliki_plts,
          jumlah_lantai, luas_area_per_lantai, jumlah_penghuni,
          is_represented_by_pic, pic_name, pic_phone_number
        ) VALUES (
          @id, @name, @customer, @salesperson, @execution_date, @survey_date, 
          @no_hp, @alamat, @google_maps_url, @alasan_efisiensi,
          @masalah_listrik, @rata_rata_tagihan, @daya_pln, @memiliki_plts,
          @jumlah_lantai, @luas_area_per_lantai, @jumlah_penghuni,
          @is_represented_by_pic, @pic_name, @pic_phone_number
        )
        ''',
        substitutionValues: {
          'id': body['id'],
          'name': body['name'],
          'customer': body['customer'],
          'salesperson': body['salesperson'],
          'execution_date': body['executionDate'],
          'survey_date': body['surveyDate'],
          'no_hp': body['noHp'],
          'alamat': body['alamat'],
          'google_maps_url': body['googleMapsUrl'],
          'alasan_efisiensi': body['alasanEfisiensi'],
          'masalah_listrik': body['masalahListrik'],
          'rata_rata_tagihan': body['rataRataTagihan'],
          'daya_pln': body['dayaPln'],
          'memiliki_plts': body['memilikiPlts'],
          'jumlah_lantai': body['jumlahLantai'],
          'luas_area_per_lantai': body['luasAreaPerLantai'],
          'jumlah_penghuni': body['jumlahPenghuni'],
          'is_represented_by_pic': body['isRepresentedByPIC'] ?? false,
          'pic_name': body['picName'],
          'pic_phone_number': body['picPhoneNumber'],
        },
      );

      // Memasukkan data ke tabel ruangan jika ada
      if (ruanganList != null) {
        for (var ruangan in ruanganList) {
          await ctx.query(
            '''
            INSERT INTO ruangan (id, nama_ruangan, lantai, project_id, komponen_list)
            VALUES (@id, @nama, @lantai, @project_id, @komponen_list)
            ''',
            substitutionValues: {
              'id': ruangan['id'],
              'nama': ruangan['nama_ruangan'],
              'lantai': ruangan['lantai'],
              'project_id': body['id'],
              'komponen_list': jsonEncode(ruangan['komponen_list'] ?? []),
            },
          );
        }
      }
    });

    return Response.ok('Project created successfully');
  } catch (e) {
    print('Error creating project: $e');
    return Response.internalServerError(body: 'Error creating project: $e');
  }
}

Future<Response> _updateProject(Request request, String id) async {
  try {
    final body = jsonDecode(await request.readAsString());
    final List<dynamic>? ruanganList = body['ruangan_list'];

    await _connection.transaction((ctx) async {
      // Memperbarui data di tabel projects
      await ctx.query(
        '''
        UPDATE projects SET
          name = @name, customer = @customer, salesperson = @salesperson, 
          execution_date = @execution_date, survey_date = @survey_date,
          no_hp = @no_hp, alamat = @alamat, google_maps_url = @google_maps_url,
          alasan_efisiensi = @alasan_efisiensi, masalah_listrik = @masalah_listrik,
          rata_rata_tagihan = @rata_rata_tagihan, daya_pln = @daya_pln,
          memiliki_plts = @memiliki_plts, jumlah_lantai = @jumlah_lantai,
          luas_area_per_lantai = @luas_area_per_lantai,
          jumlah_penghuni = @jumlah_penghuni,
          is_represented_by_pic = @is_represented_by_pic,
          pic_name = @pic_name,
          pic_phone_number = @pic_phone_number
        WHERE id = @id
        ''',
        substitutionValues: {
          'id': id,
          'name': body['name'],
          'customer': body['customer'],
          'salesperson': body['salesperson'],
          'execution_date': body['executionDate'],
          'survey_date': body['surveyDate'],
          'no_hp': body['noHp'],
          'alamat': body['alamat'],
          'google_maps_url': body['googleMapsUrl'],
          'alasan_efisiensi': body['alasanEfisiensi'],
          'masalah_listrik': body['masalahListrik'],
          'rata_rata_tagihan': body['rataRataTagihan'],
          'daya_pln': body['dayaPln'],
          'memiliki_plts': body['memilikiPlts'],
          'jumlah_lantai': body['jumlahLantai'],
          'luas_area_per_lantai': body['luasAreaPerLantai'],
          'jumlah_penghuni': body['jumlahPenghuni'],
          'is_represented_by_pic': body['isRepresentedByPIC'] ?? false,
          'pic_name': body['picName'],
          'pic_phone_number': body['picPhoneNumber'],
        },
      );

      // Menghapus semua ruangan lama untuk diganti dengan yang baru (strategi sinkronisasi)
      await ctx.query(
        'DELETE FROM ruangan WHERE project_id = @id',
        substitutionValues: {'id': id},
      );

      // Memasukkan kembali data ruangan yang baru
      if (ruanganList != null) {
        for (var ruangan in ruanganList) {
          if (ruangan['nama_ruangan'] != null &&
              ruangan['nama_ruangan'].trim().isNotEmpty) {
            await ctx.query(
              '''
              INSERT INTO ruangan (id, nama_ruangan, lantai, project_id, komponen_list)
              VALUES (@id, @nama, @lantai, @project_id, @komponen_list)
              ''',
              substitutionValues: {
                'id': ruangan['id'],
                'nama': ruangan['nama_ruangan'],
                'lantai': ruangan['lantai'],
                'project_id': id,
                'komponen_list': jsonEncode(ruangan['komponen_list'] ?? []),
              },
            );
          }
        }
      }
    });

    return Response.ok('Project updated successfully');
  } catch (e) {
    print('Error updating project: $e');
    return Response.internalServerError(body: 'Error updating project: $e');
  }
}

Future<Response> _deleteProject(Request request, String id) async {
  // Karena ada ON DELETE CASCADE di database, menghapus project akan otomatis menghapus ruangan
  await _connection.query(
    'DELETE FROM projects WHERE id = @id',
    substitutionValues: {'id': id},
  );
  return Response.ok('Project and its rooms deleted');
}

// =====================================================
// ==================== MAIN FUNCTION ==================
// =====================================================

void main() async {
  // Menghubungkan ke database
  _connection = PostgreSQLConnection(
    _dbHost,
    _dbPort,
    _dbName,
    username: _dbUsername,
    password: _dbPassword,
  );
  await _connection.open();
  print('✅ Connected to database!');

  final app = Router();

  // --- Rute untuk Notes ---
  app.get('/notes', _getNotes);
  app.post('/notes', _createNote);
  app.put('/notes/<id>', _updateNote);
  app.delete('/notes/<id>', _deleteNote);

  // --- Rute untuk Projects ---
  app.get('/projects', _getProjects);
  app.post('/projects', _createProject);
  app.put('/projects/<id>', _updateProject);
  app.delete('/projects/<id>', _deleteProject);

  // Menambahkan middleware CORS dan menjalankan server
  final handler = const Pipeline()
      .addMiddleware(
        corsHeaders(),
      ) // Middleware untuk Cross-Origin Resource Sharing
      .addHandler(app);

  final server = await io.serve(handler, '0.0.0.0', 8080);
  print('🚀 Server listening on http://0.0.0.0:${server.port}');
  print('   Access from local machine: http://localhost:${server.port}');
  print('   Access from Android emulator: http://10.0.2.2:${server.port}');
}
