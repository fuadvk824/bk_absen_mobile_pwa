import 'dart:convert';
import 'dart:typed_data';

import 'package:bk_absen/core/network/dio_client.dart';
import 'package:bk_absen/core/network/server_checker.dart';
import 'package:bk_absen/core/storage/cache_service.dart';
import 'package:bk_absen/features/home/data/attendance_repository.dart';
import 'package:bk_absen/offline/models/offline_sync_failure_model.dart';
import 'package:bk_absen/offline/repository/offline_repository.dart';
import 'package:bk_absen/offline/repository/offline_sync_failure_repository.dart';
import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

class SyncService {
  static bool _syncing = false;

  final OfflineRepository repo = OfflineRepository();

  final AttendanceRepository attendanceRepo = AttendanceRepository();

  final OfflineSyncFailureRepository failureRepo =
      OfflineSyncFailureRepository();

  final Uuid uuid = const Uuid();

  String _limitMessage(String message, {int maxLength = 9000}) {
    if (message.length <= maxLength) {
      return message;
    }

    return '${message.substring(0, maxLength)}... [message truncated]';
  }

  String _getErrorMessage(Object error) {
    if (error is DioException) {
      final responseData = error.response?.data;

      String message = error.message ?? 'Gagal melakukan sinkronisasi absensi';

      if (responseData != null) {
        try {
          final responseMessage = responseData is Map
              ? responseData['message']?.toString()
              : responseData is String
              ? responseData
              : jsonEncode(responseData);

          if (responseMessage != null && responseMessage.isNotEmpty) {
            message = '$message | Response: $responseMessage';
          }
        } catch (_) {
        }
      }

      return _limitMessage(message);
    }

    return _limitMessage(error.toString());
  }

  Future<void> _recordFailure(dynamic item, Object error) async {
    try {
      if (item.clientEventId == null || item.clientEventId!.isEmpty) {
        item.clientEventId = uuid.v4();

        try {
          await item.save();
        } catch (e) {
          print('Gagal menyimpan clientEventId: $e');
        }
      }

      final dioError = error is DioException ? error : null;
      final responseData = dioError?.response?.data;

      String? errorCode;

      if (responseData is Map) {
        errorCode = responseData['code']?.toString();
      }

      final report = OfflineSyncFailureModel(
        reportId: uuid.v4(),
        clientEventId: item.clientEventId,
        attendanceType: item.type,
        attendanceAt: item.createdAt,
        errorStage: dioError != null ? 'upload_attendance' : 'local_processing',
        httpStatus: dioError?.response?.statusCode,
        errorCode: errorCode,
        errorMessage: _getErrorMessage(error),
        attemptNumber: item.retryCount < 1 ? 1 : item.retryCount,
        createdAt: DateTime.now(),
        metadata: {
          'exception_type': error.runtimeType.toString(),
          'retry_count': item.retryCount,
        },
      );

      await failureRepo.save(report);

      print('================================');
      print('ATTENDANCE SYNC FAILURE RECORDED');
      print('REPORT ID: ${report.reportId}');
      print('CLIENT EVENT ID: ${report.clientEventId}');
      print('TYPE: ${report.attendanceType}');
      print('STAGE: ${report.errorStage}');
      print('STATUS: ${report.httpStatus}');
      print('ATTEMPT: ${report.attemptNumber}');
      print('ERROR: ${report.errorMessage}');
      print('================================');
    } catch (e) {
      print('GAGAL MENYIMPAN FAILURE LOG: $e');
    }
  }

  Future<void> _uploadPendingFailureLogs() async {
    try {
      final logs = await failureRepo.getPending();

      if (logs.isEmpty) {
        return;
      }

      print('Jumlah failure log pending: ${logs.length}');

      for (final log in logs) {
        try {
          await DioClient.dio.post(
            '/attendance-sync-logs',
            data: {
              'report_id': log.reportId,
              'client_event_id': log.clientEventId,
              'attendance_type': log.attendanceType,

              'attendance_at': log.attendanceAt?.toUtc().toIso8601String(),

              'error_stage': log.errorStage,
              'http_status': log.httpStatus,
              'error_code': log.errorCode,
              'error_message': log.errorMessage,
              'attempt_number': log.attemptNumber,
              'app_version': log.appVersion,
              'device_info': log.deviceInfo,
              'metadata': log.metadata,
            },
          );

          await failureRepo.delete(log.key);

          print('SYNC LOG BERHASIL: ${log.reportId}');
        } on DioException catch (e) {
          print('================================');
          print('GAGAL UPLOAD ATTENDANCE SYNC LOG');
          print('REPORT ID: ${log.reportId}');
          print('STATUS: ${e.response?.statusCode}');
          print('MESSAGE: ${e.message}');
          print('RESPONSE: ${e.response?.data}');
          print('================================');

          final statusCode = e.response?.statusCode;
 
          if (statusCode == null || statusCode >= 500) {
            break;
          }
 
          continue;
        } catch (e) {
          print('ERROR UPLOAD SYNC LOG: $e');

          continue;
        }
      }
    } catch (e) {
      print('GAGAL MEMBACA PENDING FAILURE LOG: $e');
    }
  }
 
  Future<bool> syncPending() async {
    if (_syncing) {
      print('SYNC SEDANG BERJALAN');
      return false;
    }

    _syncing = true;

    try {
      final alive = await ServerChecker.isAlive();

      if (!alive) {
        print('SERVER TIDAK AKTIF');
        return false;
      }
 
      await _uploadPendingFailureLogs();

      final pending = await repo.getPending();

      if (pending.isEmpty) {
        print('TIDAK ADA ABSENSI PENDING');
        return false;
      }

      pending.sort((a, b) => a.createdAt.compareTo(b.createdAt));

      for (final item in pending) {
        try {

          if (item.type == 'checkin') {
            await attendanceRepo.checkIn(
              employeeId: item.employeeId,

              imageBytes: item.imageBytes == null || item.imageBytes!.isEmpty
                  ? null
                  : Uint8List.fromList(item.imageBytes!),

              lat: item.latitude,
              lng: item.longitude,
              distance: item.distance,
              locationStatus: item.locationStatus,
              lateReason: item.lateReason,

              lateProofBytes:
                  item.lateProofBytes == null || item.lateProofBytes!.isEmpty
                  ? null
                  : Uint8List.fromList(item.lateProofBytes!),

              checkinAt: item.createdAt,
            );
 
          } else if (item.type == 'checkout') {
            await attendanceRepo.checkOut(
              employeeId: item.employeeId,

              imageBytes: item.imageBytes == null || item.imageBytes!.isEmpty
                  ? null
                  : Uint8List.fromList(item.imageBytes!),

              lat: item.latitude,
              lng: item.longitude,
              distance: item.distance,
              locationStatus: item.locationStatus,
              earlyReason: item.earlyReason,

              checkoutAt: item.createdAt,
            );
          } else {
            throw Exception('Tipe absensi tidak dikenal: ${item.type}');
          }
        } on DioException catch (e) {
          final statusCode = e.response?.statusCode;

          final responseData = e.response?.data;
          final message = responseData is Map
              ? responseData['message']?.toString()
              : null;

          if (item.type == "checkin" &&
              statusCode == 400 &&
              message == 'Sudah checkin hari ini') {
            print(
              'Check-in sudah ada di server. '
              'Menghapus Hive: ${item.employeeId}',
            );

            await repo.delete(item.key);
            continue;
          }

          if (item.type == "checkout" &&
              statusCode == 400 &&
              message == 'Sudah checkout') {
            print(
              'Checkout sudah ada di server. '
              'Menghapus Hive: ${item.employeeId}',
            );

            await repo.delete(item.key);
            continue;
          }

          item.retryCount++;

          try {
            await item.save();
          } catch (saveError) {
            print('GAGAL MENYIMPAN RETRY COUNT: $saveError');
          }

          await _recordFailure(item, e);

          await _uploadPendingFailureLogs();

          return false;
        } catch (e) {
          item.retryCount++;

          try {
            await item.save();
          } catch (saveError) {
            print('GAGAL MENYIMPAN RETRY COUNT: $saveError');
          }

          await _recordFailure(item, e);

          print('ERROR SYNC NON-DIO: $e');

          await _uploadPendingFailureLogs();

          return false;
        }
 
        try {
          await repo.delete(item.key);

          print(
            'ABSENSI BERHASIL DISINKRONKAN: '
            '${item.employeeId} - ${item.type}',
          );
        } catch (e) {
          print('GAGAL MENGHAPUS DATA HIVE: $e');

          return false;
        }
      }

      await _uploadPendingFailureLogs();

      final remaining = await repo.countPending();

      if (remaining == 0) {
        await CacheService.delete('attendance_today');

        print('SEMUA ABSENSI BERHASIL DISINKRONKAN');
 
        return true;
      }

      return false;
    } catch (e) {
      print('SYNC ERROR: $e');

      return false;
    } finally {
      _syncing = false;
    }
  }
}
