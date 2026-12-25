import '../database/database_helper.dart';
import '../models/shipment.dart';
import '../models/invoice.dart';

class ShipmentRepository {
  ShipmentRepository({DatabaseHelper? db}) : _db = db ?? DatabaseHelper.instance;

  final DatabaseHelper _db;

  Future<int> add(Shipment shipment) => _db.addShipment(shipment);

  Future<int> update(Shipment shipment) => _db.updateShipment(shipment);

  Future<int> delete(int id, int invoiceId) =>
      _db.deleteShipment(id, invoiceId);

  Future<List<Shipment>> getAll() => _db.getAllShipments();

  Future<List<Shipment>> getInTransit() => _db.getInTransitShipments();

  Future<List<Shipment>> getCleared() => _db.getClearedShipments();

  Future<void> updateInvoiceLoadStatus(int invoiceId, int status) =>
      _db.updateInvoiceLoadStatus(invoiceId, status);

  Future<List<Invoice>> getReadyInvoices() => _db.getReadyInvoices();
}
