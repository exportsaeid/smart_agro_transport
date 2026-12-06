import '../core/result.dart';
import '../models/shipment.dart';
import '../repositories/shipment_repository.dart';

class ShipmentService {
  ShipmentService({ShipmentRepository? repo})
      : _repo = repo ?? ShipmentRepository();

  final ShipmentRepository _repo;

  Future<Result<List<Shipment>>> getInTransit() async {
    try {
      return Success(await _repo.getInTransit());
    } catch (e) {
      return Failure('خطا در دریافت بارهای در مسیر', e);
    }
  }

  Future<Result<List<Shipment>>> getCleared() async {
    try {
      return Success(await _repo.getCleared());
    } catch (e) {
      return Failure('خطا در دریافت بارهای ترخیص‌شده', e);
    }
  }

  Future<Result<int>> add(Shipment shipment) async {
    try {
      if (shipment.truckName.trim().isEmpty ||
          shipment.plateNumber.trim().isEmpty) {
        return const Failure('نام کامیون و پلاک الزامی است');
      }
      final id = await _repo.add(shipment);
      return Success(id);
    } catch (e) {
      return Failure('خطا در ثبت بارگیری', e);
    }
  }
}
