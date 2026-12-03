import 'package:flutter_test/flutter_test.dart';
import 'package:beepgo_driver/model/trip_history_item.dart';

void main() {
  group('TripHistoryItem - DP-2D Cancellation Cause Labels (F-5)', () {
    test('driver_no_start string remains unchanged even if label is passed', () {
      final item = TripHistoryItem.fromJson({
        'cancellation_type': 'driver_no_start',
        'cancellation_type_label': 'إلغاء تلقائي — لم يبدأ الكابتن التحرك',
      });

      expect(item.cancellationType, 'driver_no_start');
      expect(item.cancellationTypeLabel, 'إلغاء تلقائي — لم يبدأ الكابتن التحرك');
      expect(item.formattedCancellationType, 'ألغيت بسبب عدم بدء الرحلة');
    });

    test('emergency string remains unchanged even if label is passed', () {
      final item = TripHistoryItem.fromJson({
        'cancellation_type': 'emergency',
        'cancellation_type_label': 'إلغاء طارئ من الكابتن',
      });

      expect(item.cancellationType, 'emergency');
      expect(item.cancellationTypeLabel, 'إلغاء طارئ من الكابتن');
      expect(item.formattedCancellationType, 'ألغيت بسبب حالة طارئة');
    });

    test('label is used for late_start_rejected when present', () {
      final item = TripHistoryItem.fromJson({
        'cancellation_type': 'late_start_rejected',
        'cancellation_type_label': 'إلغاء تلقائي — بعد رفض طلب البدء المتأخر',
      });

      expect(item.cancellationType, 'late_start_rejected');
      expect(item.cancellationTypeLabel, 'إلغاء تلقائي — بعد رفض طلب البدء المتأخر');
      expect(item.formattedCancellationType, 'إلغاء تلقائي — بعد رفض طلب البدء المتأخر');
    });

    test('label is used for no_driver_assigned when present', () {
      final item = TripHistoryItem.fromJson({
        'cancellation_type': 'no_driver_assigned',
        'cancellation_type_label': 'إلغاء تلقائي — لم يتم تعيين كابتن',
      });

      expect(item.cancellationType, 'no_driver_assigned');
      expect(item.cancellationTypeLabel, 'إلغاء تلقائي — لم يتم تعيين كابتن');
      expect(item.formattedCancellationType, 'إلغاء تلقائي — لم يتم تعيين كابتن');
    });

    test('raw type is returned when cancellation_type_label is absent or empty', () {
      final item1 = TripHistoryItem.fromJson({
        'cancellation_type': 'late_start_rejected',
      });
      expect(item1.formattedCancellationType, 'late_start_rejected');

      final item2 = TripHistoryItem.fromJson({
        'cancellation_type': 'operations_manual',
        'cancellation_type_label': '',
      });
      expect(item2.formattedCancellationType, 'operations_manual');
    });

    test('returns default ملغاة when cancellation_type is null or empty', () {
      final itemNull = TripHistoryItem.fromJson({});
      expect(itemNull.formattedCancellationType, 'ملغاة');

      final itemEmpty = TripHistoryItem.fromJson({
        'cancellation_type': '',
      });
      expect(itemEmpty.formattedCancellationType, 'ملغاة');
    });
  });
}
