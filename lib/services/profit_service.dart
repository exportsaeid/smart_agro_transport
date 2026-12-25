import '../core/result.dart';
import '../models/profit_item.dart';
import '../repositories/profit_repository.dart';

class ProfitService {
  ProfitService({ProfitRepository? repo}) : _repo = repo ?? ProfitRepository();

  final ProfitRepository _repo;

  Future<Result<List<ProfitItem>>> getReport() async {
    try {
      final list = await _repo.getReport();
      return Success(list);
    } catch (e) {
      return Failure('خطا در محاسبه گزارش سود', e);
    }
  }

  /// محاسبه مجموع سود
  double totalProfit(List<ProfitItem> items) =>
      items.fold(0.0, (sum, item) => sum + item.profit);
}
