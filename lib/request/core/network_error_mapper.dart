import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:kazumi/request/core/network_exception.dart';

class NetworkErrorMapper {
  const NetworkErrorMapper._();

  static Future<NetworkException> mapException(DioException error) async {
    switch (error.type) {
      case DioExceptionType.badCertificate:
        return NetworkException(
          type: NetworkExceptionType.badCertificate,
          message: 'The site\'s certificate isn\'t valid',
          rawError: error,
          stackTrace: error.stackTrace,
        );
      case DioExceptionType.badResponse:
        final statusCode = error.response?.statusCode;
        return NetworkException(
          type: NetworkExceptionType.badResponse,
          message: 'Server error. Try again later',
          statusCode: statusCode,
          rawError: error,
          stackTrace: error.stackTrace,
        );
      case DioExceptionType.cancel:
        return NetworkException(
          type: NetworkExceptionType.cancel,
          message: 'The request was cancelled. Try again',
          rawError: error,
          stackTrace: error.stackTrace,
        );
      case DioExceptionType.connectionError:
        return NetworkException(
          type: NetworkExceptionType.connectionError,
          message: 'Couldn\'t connect. Check your network settings',
          rawError: error,
          stackTrace: error.stackTrace,
        );
      case DioExceptionType.connectionTimeout:
        return NetworkException(
          type: NetworkExceptionType.connectionTimeout,
          message: 'Connection timed out. Check your network settings',
          rawError: error,
          stackTrace: error.stackTrace,
        );
      case DioExceptionType.receiveTimeout:
        return NetworkException(
          type: NetworkExceptionType.receiveTimeout,
          message: 'The response timed out. Try again later',
          rawError: error,
          stackTrace: error.stackTrace,
        );
      case DioExceptionType.sendTimeout:
        return NetworkException(
          type: NetworkExceptionType.sendTimeout,
          message: 'The request timed out. Check your network settings',
          rawError: error,
          stackTrace: error.stackTrace,
        );
      case DioExceptionType.transformTimeout:
        return NetworkException(
          type: NetworkExceptionType.parseError,
          message: 'Reading the response timed out. Try again later',
          rawError: error,
          stackTrace: error.stackTrace,
        );
      case DioExceptionType.unknown:
        var connection = '';
        try {
          connection = await _connectionLabel().timeout(
            const Duration(seconds: 1),
          );
        } catch (_) {}
        return NetworkException(
          type: NetworkExceptionType.unknown,
          message: 'Network problem. $connection'.trimLeft(),
          rawError: error,
          stackTrace: error.stackTrace,
        );
    }
  }

  static NetworkException parse(Object error, StackTrace stackTrace) {
    return NetworkException(
      type: NetworkExceptionType.parseError,
      message: 'Couldn\'t read the response',
      rawError: error,
      stackTrace: stackTrace,
    );
  }

  static Future<String> _connectionLabel() async {
    final connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult.contains(ConnectivityResult.mobile)) {
      return 'Using mobile data';
    }
    if (connectivityResult.contains(ConnectivityResult.wifi)) {
      return 'Using Wi-Fi';
    }
    if (connectivityResult.contains(ConnectivityResult.ethernet)) {
      return 'Using a wired network';
    }
    if (connectivityResult.contains(ConnectivityResult.vpn)) {
      return 'Using a VPN or proxy';
    }
    if (connectivityResult.contains(ConnectivityResult.other)) {
      return 'Using another network';
    }
    if (connectivityResult.contains(ConnectivityResult.none)) {
      return 'Not connected';
    }
    return '';
  }
}
