import '../database/database_helper.dart';
import '../models/profit_item.dart';

class ProfitRepository {
  ProfitRepository({DatabaseHelper? db}) : _db = db ?? DatabaseHelper.instance;

  final DatabaseHelper _db;

  Future<List<ProfitItem>> getReport() => _db.getProfitReportData();
}
