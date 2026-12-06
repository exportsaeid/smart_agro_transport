import '../core/result.dart';
import '../models/invoice.dart';
import '../repositories/invoice_repository.dart';

class InvoiceService {
  InvoiceService({InvoiceRepository? repo})
      : _repo = repo ?? InvoiceRepository();

  final InvoiceRepository _repo;

  Future<Result<List<Invoice>>> getAll() async {
    try {
      final list = await _repo.getAllSortedByDateDesc();
      return Success(list);
    } catch (e) {
      return Failure('خطا در دریافت لیست فاکتورها', e);
    }
  }

  Future<Result<Invoice>> getById(int id) async {
    try {
      final inv = await _repo.getById(id);
      if (inv == null) return const Failure('فاکتور یافت نشد');
      return Success(inv);
    } catch (e) {
      return Failure('خطا در دریافت فاکتور', e);
    }
  }

  Future<Result<int>> save(Invoice invoice) async {
    try {
      if (invoice.items.isEmpty) {
        return const Failure('حداقل یک قلم کالا لازم است');
      }
      final id = await _repo.save(invoice);
      return Success(id);
    } catch (e) {
      return Failure('خطا در ذخیره فاکتور', e);
    }
  }

  Future<Result<void>> delete(int id) async {
    try {
      await _repo.delete(id);
      return const Success(null);
    } catch (e) {
      return Failure('خطا در حذف فاکتور', e);
    }
  }
}
