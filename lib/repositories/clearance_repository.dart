import '../database/database_helper.dart';
import '../models/clearance.dart';
import '../models/iraqi_handover.dart';

class ClearanceRepository {
  ClearanceRepository({DatabaseHelper? db}) : _db = db ?? DatabaseHelper.instance;

  final DatabaseHelper _db;

  Future<int> add(Clearance clearance) => _db.addClearance(clearance);

  Future<int> update(Clearance clearance) => _db.updateClearance(clearance);

  Future<Clearance?> getByShipmentId(int shipmentId) =>
      _db.getClearanceByShipmentId(shipmentId);

  Future<int> addIraqiHandover(IraqiHandover handover) =>
      _db.addIraqiHandover(handover);

  Future<int> updateIraqiHandover(IraqiHandover handover) =>
      _db.updateIraqiHandover(handover);

  Future<IraqiHandover?> getIraqiHandoverByShipmentId(int shipmentId) =>
      _db.getIraqiHandoverByShipmentId(shipmentId);
}
