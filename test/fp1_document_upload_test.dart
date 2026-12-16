import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:beepgo_driver/model/driver_document.dart';

void main() {
  group('FP-1 Document Upload Integrity & Validation Tests', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('fp1_doc_test_');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('A1: DriverDocument.toJson throws clear Arabic exception when local file does not exist', () {
      final doc = DriverDocument(
        documentName: 'رخصة القيادة',
        documentNumber: 'DL-12345',
        documentExpiryDate: '2030-12-31',
        documentLocalFilePath: '${tempDir.path}/non_existent_file.jpg',
      );

      expect(
        () => doc.toJson(),
        throwsA(predicate((e) =>
            e is Exception &&
            e.toString().contains('تعذر العثور على ملف رخصة القيادة') &&
            e.toString().contains('إعادة اختيار المستند'))),
      );
    });

    test('A1: DriverDocument.toJson throws clear Arabic exception when local file is empty (0 bytes)', () {
      final emptyFile = File('${tempDir.path}/empty_doc.jpg');
      emptyFile.writeAsBytesSync([]);

      final doc = DriverDocument(
        documentName: 'بطاقة الرقم القومي',
        documentNumber: '29501011234567',
        documentExpiryDate: '2030-12-31',
        documentLocalFilePath: emptyFile.path,
      );

      expect(
        () => doc.toJson(),
        throwsA(predicate((e) =>
            e is Exception &&
            e.toString().contains('ملف بطاقة الرقم القومي فارغ (0 بايت)'))),
      );
    });

    test('A1: DriverDocument.toJson succeeds and encodes valid image bytes when file exists and has content', () {
      final validFile = File('${tempDir.path}/valid_doc.jpg');
      final sampleBytes = utf8.encode('FakeJPEGImageContentForTestingPurpose12345');
      validFile.writeAsBytesSync(sampleBytes);

      final doc = DriverDocument(
        documentName: 'رخصة المركبة',
        documentNumber: 'VL-998877',
        documentExpiryDate: '2030-12-31',
        documentLocalFilePath: validFile.path,
      );

      final json = doc.toJson();
      expect(json['document_name'], 'رخصة المركبة');
      expect(json['document_number'], 'VL-998877');
      expect(json['document_image'], base64Encode(sampleBytes));
    });

    test('DriverDocument.toJson succeeds without image when remote_file_path is present and local path is null', () {
      final doc = DriverDocument(
        documentName: 'رخصة القيادة',
        documentNumber: 'DL-12345',
        documentExpiryDate: '2030-12-31',
        documentLocalFilePath: null,
        documentRemoteFilePath: '/storage/images/driver/license.jpg',
      );

      final json = doc.toJson();
      expect(json['remote_file_path'], '/storage/images/driver/license.jpg');
      expect(json['document_image'], '');
    });

    test('National ID 14 digits pattern validation', () {
      expect(DriverDocument.isValidNationalId('29501011234567'), isTrue);
      expect(DriverDocument.isValidNationalId('12345678901234'), isTrue);
      expect(DriverDocument.isValidNationalId('12345'), isFalse);
      expect(DriverDocument.isValidNationalId('123456789012345'), isFalse);
      expect(DriverDocument.isValidNationalId('2950101123456A'), isFalse);
      expect(DriverDocument.isValidNationalId(''), isFalse);
    });
  });
}
