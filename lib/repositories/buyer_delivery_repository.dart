import '../database/database_helper.dart';
import '../models/buyer_delivery.dart';

class BuyerDeliveryRepository {
  BuyerDeliveryRepository({DatabaseHelper? db})
      : _db = db ?? DatabaseHelper.instance;

  final DatabaseHelper _db;

  Future<BuyerDelivery?> getByShipmentId(int shipmentId) =>
      _db.getBuyerDeliveryByShipmentId(shipmentId);

  Future<int> add(BuyerDelivery delivery) => _db.addBuyerDelivery(delivery);

  Future<int> update(BuyerDelivery delivery) =>
      _db.updateBuyerDelivery(delivery);
}
