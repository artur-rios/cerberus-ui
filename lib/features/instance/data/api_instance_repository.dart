/// [InstanceRepository] over the generated API client (FR-DA-01, FR-DA-02).
library;

import 'package:cerberus_api_client/exports.dart';
import 'package:dio/dio.dart';

import '../../../core/config/instance_address.dart';
import '../../../core/local_store/local_store_opener.dart';
import '../../../core/logging/app_log.dart';
import '../../../core/network/http_client.dart';
import '../../../core/result/result.dart';
import 'instance_repository.dart';

/// The client a readiness check is sent with: the application's own
/// configuration — its timeouts, no cache — pointed at [address] itself,
/// because the address is not adopted yet, and reading no session token,
/// because the endpoint is public and a token belongs to the instance that
/// issued it.
Dio probeClientFor(InstanceAddress address) =>
    createHttpClient(baseUrl: address.uri, readToken: () async => null);

/// Checks readiness through `GET /health/ready` (API UC-55), which answers
/// 200 with `healthy` when the instance is ready and 503 with `unhealthy`
/// when it is not, and never says which of its dependencies is missing.
class ApiInstanceRepository implements InstanceRepository {
  /// [clientFor] builds the client for one check and [delete] removes the
  /// device's store; both are replaced in tests.
  const ApiInstanceRepository({
    this.clientFor = probeClientFor,
    this.delete = deleteLocalStore,
  });

  /// Builds the client a check of an address is sent with.
  final Dio Function(InstanceAddress address) clientFor;

  /// Deletes the device's local store.
  final Future<void> Function() delete;

  /// Stated when nothing answered at the address (UC-01 AF-02).
  static const unreachable = 'instance_unreachable';

  /// Stated when something answered and it was not an instance reporting
  /// ready (UC-01 AF-03). The answer's own words are never carried: a
  /// readiness report has none, and any other answer is not about readiness.
  static const notReady = 'instance_not_ready';

  /// Stated when the device's vault copy could not be deleted.
  static const vaultNotRemoved = 'local_store_not_removed';

  @override
  Future<Result<void>> checkReadiness(InstanceAddress address) async {
    final dio = clientFor(address);
    try {
      final report = await HealthClient(dio).getHealthReady();
      if (report.status == HealthStatusStatus.healthy) {
        AppLog.event('instance.ready');
        return const Success(null);
      }
      return _notReady();
    } on DioException catch (exception) {
      if (_answered(exception)) {
        return _notReady(exception.response?.statusCode);
      }
      AppLog.event('instance.unreachable');
      return const Failure(message: unreachable, kind: FailureKind.unreachable);
    } on Object {
      // An answer the generated client could not read as a readiness report:
      // whatever answered, it did not report ready.
      return _notReady();
    } finally {
      dio.close();
    }
  }

  @override
  Future<Result<void>> removeDeviceVault() async {
    try {
      await delete();
      return const Success(null);
    } on Exception {
      // Nothing of the platform's message, which may name a path.
      return const Failure(
        message: vaultNotRemoved,
        kind: FailureKind.deviceStorage,
      );
    }
  }

  /// Whether something answered the request [exception] ended. A response
  /// is an answer whatever its status, and so is a body the client could not
  /// read as the contract's — which it reports with no response, as an error
  /// of type or format. Everything else — a refused or failed connection, a
  /// timeout, a secure connection that could not be set up — is an instance
  /// that could not be reached.
  static bool _answered(DioException exception) =>
      exception.response != null ||
      (exception.type == DioExceptionType.unknown &&
          (exception.error is TypeError || exception.error is FormatException));

  static Failure<void> _notReady([int? status]) {
    AppLog.event('instance.not-ready', {'status': status});
    return const Failure(message: notReady, kind: FailureKind.serverError);
  }
}
