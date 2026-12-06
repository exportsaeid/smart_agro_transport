import 'package:flutter_test/flutter_test.dart';
import 'package:smart_agro_transport/core/result.dart';
import 'package:smart_agro_transport/services/profit_service.dart';
import 'package:smart_agro_transport/models/profit_item.dart';
import 'package:smart_agro_transport/repositories/invoice_repository.dart';

void main() {
  group('ProfitService', () {
    test('totalProfit sums correctly', () {
      final service = ProfitService();
      final items = [
        ProfitItem(
          invoiceNumber: '1',
          buyerName: 'A',
          invoiceAmount: 100,
          miscCost: 0,
          iranianTransport: 0,
          iranianClearance: 0,
          iraqiTotalCost: 0,
          receivedAmount: 150,
          profit: 50,
        ),
        ProfitItem(
          invoiceNumber: '2',
          buyerName: 'B',
          invoiceAmount: 200,
          miscCost: 0,
          iranianTransport: 0,
          iranianClearance: 0,
          iraqiTotalCost: 0,
          receivedAmount: 180,
          profit: -20,
        ),
      ];
      expect(service.totalProfit(items), 30);
    });
  });

  group('InvoiceRepository calculations', () {
    test('calcRowTotal works', () {
      expect(InvoiceRepository.calcRowTotal(10, 5), 50);
    });

    test('calcGrandTotal includes misc', () {
      expect(
        InvoiceRepository.calcGrandTotal(rowTotals: [100, 50], miscCost: 20),
        170,
      );
    });

    test('calcRowTotal rejects negative', () {
      expect(
        () => InvoiceRepository.calcRowTotal(-1, 5),
        throwsArgumentError,
      );
    });
  });

  group('Result type', () {
    test('Success and Failure behave correctly', () {
      const success = Success<int>(42);
      const failure = Failure<int>('خطا');

      expect(success.isSuccess, true);
      expect(success.dataOrNull, 42);
      expect(failure.isFailure, true);
      expect(failure.errorMessage, 'خطا');
      expect(failure.dataOrNull, null);
    });
  });
}
