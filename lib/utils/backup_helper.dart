import 'dart:io';
import 'package:intl/intl.dart';
import 'email_backup_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:archive/archive_io.dart';
import 'package:file_picker/file_picker.dart';
import 'package:sqflite/sqflite.dart';
import 'package:permission_handler/permission_handler.dart';
import '../database/database_helper.dart';

class BackupHelper {
  // ============================================================
  // پشتیبان‌گیری
  // ============================================================
  static Future<String?> createBackup() async {
    try {
      if (Platform.isAndroid) {
        bool hasPermission = false;
        if (await Permission.manageExternalStorage.request().isGranted) {
          hasPermission = true;
        } else if (await Permission.storage.request().isGranted) {
          hasPermission = true;
        }
        if (!hasPermission) {
          return "❌ مجوز دسترسی به حافظه داده نشد.";
        }
      }

      final String timeStamp =
      DateFormat('yyyy-MM-dd_HHmmss').format(DateTime.now());
      final String backupFileName = "smart_agro_backup_$timeStamp.zip";

      final Directory cacheDir = await getTemporaryDirectory();
      final Directory tempDir =
      Directory(p.join(cacheDir.path, "temp_backup_$timeStamp"));
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
      await tempDir.create(recursive: true);

      final Directory dbFolder = Directory(p.join(tempDir.path, "database"));
      final Directory attFolder =
      Directory(p.join(tempDir.path, "attachments"));
      await dbFolder.create();
      await attFolder.create();

      // دیتابیس
      final String dbPath = await getDatabasesPath();
      final File dbFile = File(p.join(dbPath, 'invoice_db.db'));
      if (await dbFile.exists()) {
        await dbFile.copy(p.join(dbFolder.path, 'invoice_db.db'));
      }

      // پیوست‌ها
      final appDocDir = await getApplicationDocumentsDirectory();
      final attachmentsDir =
      Directory(p.join(appDocDir.path, 'invoice_attachments'));
      if (await attachmentsDir.exists()) {
        await for (var entity in attachmentsDir.list(recursive: false)) {
          if (entity is File) {
            await entity.copy(p.join(attFolder.path, p.basename(entity.path)));
          }
        }
      }

      final File infoFile = File(p.join(tempDir.path, 'backup_info.txt'));
      await infoFile.writeAsString("تاریخ: ${DateTime.now()}");

      final zipEncoder = ZipFileEncoder();
      final String zipPath = p.join(cacheDir.path, backupFileName);
      zipEncoder.create(zipPath);
      await zipEncoder.addDirectory(tempDir);
      zipEncoder.close();

      String? outputFile;
      if (Platform.isAndroid) {
        String? selectedDirectory =
        await FilePicker.platform.getDirectoryPath();
        if (selectedDirectory != null) {
          outputFile = p.join(selectedDirectory, backupFileName);
        }
      }

      if (outputFile != null) {
        await File(zipPath).copy(outputFile);
        return "✅ پشتیبان ذخیره شد:\n$outputFile";
      }
      return "⚠️ لغو شد";
    } catch (e) {
      return "❌ خطا: $e";
    }
  }

  // ============================================================
  // بازگردانی (پشتیبانی از بکاپ اندروید + فلاتر)
  // ============================================================
  static Future<String?> restoreBackup() async {
    Directory? tempDir;
    Database? oldDb;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['zip'],
      );
      if (result == null || result.files.single.path == null) {
        return "⚠️ فایلی انتخاب نشد";
      }

      final zipFile = File(result.files.single.path!);
      if (!await zipFile.exists()) return "❌ فایل انتخاب‌شده وجود ندارد.";

      final cacheDir = await getTemporaryDirectory();
      tempDir = Directory(p.join(
        cacheDir.path,
        'restore_${DateTime.now().millisecondsSinceEpoch}',
      ));
      await tempDir.create(recursive: true);
      final stagedAttachments = Directory(p.join(tempDir.path, 'attachments'));
      await stagedAttachments.create(recursive: true);

      final archive = ZipDecoder().decodeBytes(await zipFile.readAsBytes());
      File? extractedDbFile;

      // فایل‌ها ابتدا فقط در فضای موقت استخراج می‌شوند؛ به اطلاعات فعلی دست نمی‌زنیم.
      for (final entry in archive) {
        if (!entry.isFile) continue;
        final name = entry.name.replaceAll('\\', '/');
        final lower = name.toLowerCase();
        final data = entry.content as List<int>;

        if ((lower.endsWith('/invoice_db') ||
                lower == 'invoice_db' ||
                lower.endsWith('/invoice_db.db') ||
                lower == 'invoice_db.db') &&
            !lower.endsWith('-wal') &&
            !lower.endsWith('-shm') &&
            !lower.endsWith('-journal')) {
          extractedDbFile = File(p.join(tempDir.path, 'restored_db.db'));
          await extractedDbFile.writeAsBytes(data, flush: true);
        } else if (lower.contains('attachments/')) {
          final fileName = p.basename(name);
          if (fileName.isNotEmpty && fileName != '.' && fileName != '..') {
            await File(p.join(stagedAttachments.path, fileName))
                .writeAsBytes(data, flush: true);
          }
        }
      }

      if (extractedDbFile == null || !await extractedDbFile.exists()) {
        return "❌ فایل دیتابیس معتبر داخل بکاپ پیدا نشد.";
      }

      // پیش از هر تغییری، سلامت دیتابیس بکاپ و تمام جدول‌های لازم بررسی می‌شود.
      oldDb = await openDatabase(extractedDbFile.path, readOnly: true);
      final integrity = await oldDb!.rawQuery('PRAGMA quick_check');
      if (integrity.isEmpty || integrity.first.values.first != 'ok') {
        return "❌ سلامت دیتابیس بکاپ تأیید نشد؛ اطلاعات فعلی بدون تغییر باقی ماندند.";
      }

      final invoiceTable = await oldDb!.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='invoices'",
      );
      if (invoiceTable.isEmpty) {
        return "❌ جدول فاکتورها در بکاپ وجود ندارد؛ اطلاعات فعلی حفظ شدند.";
      }

      Future<List<Map<String, dynamic>>> readRows(String table) async {
        final exists = await oldDb!.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
          [table],
        );
        if (exists.isEmpty) return <Map<String, dynamic>>[];
        return (await oldDb!.query(table))
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
      }

      const tables = <String>[
        'invoices',
        'invoice_items',
        'shipments',
        'clearances',
        'iraqi_handovers',
        'buyer_delivery',
        'attachments',
      ];
      final restoredRows = <String, List<Map<String, dynamic>>>{};
      for (final table in tables) {
        restoredRows[table] = await readRows(table);
      }

      // دیتابیس فعلی و حساب‌های کاربران (از جمله رمزهای جدید) حفظ می‌شوند.
      final newDb = await DatabaseHelper.instance.database;
      await _ensureFlutterColumns(newDb);

      // فایل‌های جدید ابتدا کپی می‌شوند؛ فایل‌های قبلی حذف یا جایگزین نمی‌شوند.
      final appDocDir = await getApplicationDocumentsDirectory();
      final liveAttachments = Directory(
        p.join(appDocDir.path, 'invoice_attachments'),
      );
      await liveAttachments.create(recursive: true);
      final restoredAttachmentNames = <String, String>{};
      await for (final entity in stagedAttachments.list()) {
        if (entity is File) {
          final originalName = p.basename(entity.path);
          var targetName = originalName;
          var targetPath = p.join(liveAttachments.path, targetName);
          if (await File(targetPath).exists()) {
            final dot = originalName.lastIndexOf('.');
            final stem = dot > 0 ? originalName.substring(0, dot) : originalName;
            final extension = dot > 0 ? originalName.substring(dot) : '';
            var suffix = DateTime.now().microsecondsSinceEpoch;
            do {
              targetName = '${stem}_restored_$suffix$extension';
              targetPath = p.join(liveAttachments.path, targetName);
              suffix++;
            } while (await File(targetPath).exists());
          }
          await entity.copy(targetPath);
          restoredAttachmentNames[originalName] = targetName;
        }
      }

      // تمام تغییرات دیتابیس در یک تراکنش انجام می‌شود.
      // اگر حتی یک درج یا بررسی تعداد رکوردها شکست بخورد، SQLite همه را Rollback می‌کند.
      await newDb.transaction((txn) async {
        for (final table in const [
          'buyer_delivery',
          'iraqi_handovers',
          'clearances',
          'shipments',
          'attachments',
          'invoice_items',
          'invoices',
        ]) {
          await txn.delete(table);
        }

        for (final table in tables) {
          final rows = restoredRows[table]!;
          for (final sourceRow in rows) {
            final row = Map<String, dynamic>.from(sourceRow);
            switch (table) {
              case 'invoices':
                row['total_amount'] = (row['total_amount'] as num?)?.toDouble() ?? 0.0;
                row['misc_cost'] = (row['misc_cost'] as num?)?.toDouble() ?? 0.0;
                row['misc_notes'] = row['misc_notes'] ?? '';
                row['load_status'] = row['load_status'] ?? 0;
                break;
              case 'invoice_items':
                row['weight'] = (row['weight'] as num?)?.toDouble() ?? 0.0;
                row['unit_price'] = (row['unit_price'] as num?)?.toDouble() ?? 0.0;
                row['notes'] = row['notes'] ?? '';
                break;
              case 'shipments':
                row['transport_cost'] = (row['transport_cost'] as num?)?.toDouble() ?? 0.0;
                row['clearance_status'] = row['clearance_status'] ?? 0;
                break;
              case 'clearances':
              case 'iraqi_handovers':
                row['clearance_cost'] = (row['clearance_cost'] as num?)?.toDouble() ?? 0.0;
                row['notes'] = row['notes'] ?? '';
                break;
              case 'buyer_delivery':
                row['received_amount'] = (row['received_amount'] as num?)?.toDouble() ?? 0.0;
                row['notes'] = row['notes'] ?? '';
                break;
              case 'attachments':
                final oldPath = (row['file_path'] as String?) ?? '';
                final oldName = p.basename(oldPath.replaceAll('\\', '/'));
                final restoredName = restoredAttachmentNames[oldName];
                if (restoredName != null) {
                  row['file_path'] = p.join(liveAttachments.path, restoredName);
                }
                break;
            }
            await txn.insert(
              table,
              row,
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }

          final countResult = await txn.rawQuery('SELECT COUNT(*) AS c FROM $table');
          final actualCount = (countResult.first['c'] as int?) ?? -1;
          if (actualCount != rows.length) {
            throw StateError('Restore verification failed for $table: '
                'expected ${rows.length}, got $actualCount');
          }
        }
      });

      int fixedCount = 0;
      try {
        fixedCount = await _fixAttachmentPaths();
      } catch (e) {
        // خطای اصلاح مسیر پیوست نباید موفقیت تراکنش دیتابیس را پنهان کند.
        print('⚠️ خطای اصلاح مسیر پیوست‌ها: $e');
      }

      final totalRows = restoredRows.values.fold<int>(
        0,
        (sum, rows) => sum + rows.length,
      );
      return "✅ بازیابی با موفقیت تأیید شد — $totalRows ردیف منتقل شد.\n"
          "🔧 $fixedCount مسیر پیوست اصلاح شد.\n"
          "اطلاعات کاربران و رمزهای ورود فعلی حفظ شدند.";
    } catch (e) {
      return "❌ بازیابی انجام نشد؛ تراکنش ناموفق، اطلاعات قبلی دیتابیس حفظ شدند.\n$e";
    } finally {
      if (oldDb != null) {
        try { await oldDb!.close(); } catch (_) {}
      }
      if (tempDir != null && await tempDir!.exists()) {
        try { await tempDir!.delete(recursive: true); } catch (_) {}
      }
    }
  }

  // ============================================================
  // اصلاح مسیر پیوست‌ها (اندروید → فلاتر)
  // ============================================================
  static Future<int> _fixAttachmentPaths() async {
    final appDocDir = await getApplicationDocumentsDirectory();
    final attachmentsDir =
    Directory(p.join(appDocDir.path, 'invoice_attachments'));
    if (!await attachmentsDir.exists()) {
      await attachmentsDir.create(recursive: true);
    }

    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('attachments');
    int fixed = 0;

    // فایل‌های واقعی روی دیسک (نام‌شان UUID است)
    final filesOnDisk = <String, String>{}; // basename -> fullPath
    for (final f in attachmentsDir.listSync().whereType<File>()) {
      filesOnDisk[p.basename(f.path)] = f.path;
    }

    print('📂 تعداد فایل روی دیسک: ${filesOnDisk.length}');
    print('📋 تعداد رکورد attachments: ${rows.length}');
    for (final name in filesOnDisk.keys) {
      print('   📄 $name');
    }

    for (final row in rows) {
      final id = row['id'] as int;
      final oldPath = ((row['file_path'] as String?) ?? '').replaceAll('\\', '/');
      final displayName = (row['file_name'] as String?) ?? '';

      // نام واقعی فایل = آخرین بخش مسیر قدیمی (UUID + پسوند)
      final diskFileName = p.basename(oldPath);

      print('🔎 id=$id | نمایش="$displayName" | دیسک="$diskFileName"');

      if (diskFileName.isEmpty) {
        print('⚠️ مسیر خالی برای id=$id');
        continue;
      }

      // تطبیق دقیق با نام UUID
      if (filesOnDisk.containsKey(diskFileName)) {
        final newPath = filesOnDisk[diskFileName]!;
        await db.update(
          'attachments',
          {'file_path': newPath},
          where: 'id = ?',
          whereArgs: [id],
        );
        fixed++;
        print('✅ اصلاح شد → $newPath');
        continue;
      }

      // تطبیق بدون حساسیت به حروف بزرگ/کوچک
      final lower = diskFileName.toLowerCase();
      String? foundKey;
      for (final key in filesOnDisk.keys) {
        if (key.toLowerCase() == lower) {
          foundKey = key;
          break;
        }
      }

      if (foundKey != null) {
        final newPath = filesOnDisk[foundKey]!;
        await db.update(
          'attachments',
          {'file_path': newPath},
          where: 'id = ?',
          whereArgs: [id],
        );
        fixed++;
        print('✅ اصلاح شد (case-insensitive) → $newPath');
      } else {
        print('❌ پیدا نشد: $diskFileName برای id=$id');
      }
    }

    print('🔧 جمع اصلاح‌شده: $fixed از ${rows.length}');
    return fixed;
  }

  // ============================================================
  // اطمینان از وجود ستون‌های فلاتر
  // ============================================================
  static Future<void> _ensureFlutterColumns(Database db) async {
    Future<void> addCol(String table, String col, String type) async {
      try {
        await db.execute('ALTER TABLE $table ADD COLUMN $col $type');
      } catch (_) {
        // ستون از قبل وجود دارد
      }
    }

    await addCol('invoices', 'misc_cost', 'REAL DEFAULT 0');
    await addCol('invoices', 'misc_notes', "TEXT DEFAULT ''");
  }
}