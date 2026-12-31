import 'dart:io';
import 'dart:typed_data';

import 'package:cerberus_ui/core/config/instance_address.dart';
import 'package:cerberus_ui/core/network/http_client.dart';
import 'package:cerberus_ui/core/result/result.dart';
import 'package:cerberus_ui/features/instance/data/api_instance_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/health_payloads.dart';
import '../../../support/stub_http_adapter.dart';

const _platformFailure = FileSystemException(
  'Cannot delete file',
  '/home/owner/PATH-MARKER/cerberus_local_store.sqlite',
);

InstanceAddress _address(String input) =>
    InstanceAddress.parse(input, allowPlainHttp: false).address!;

final _vault = _address('https://vault.example');

/// The repository probing through [adapter], with the client the application
/// probes with in every other respect.
ApiInstanceRepository _repository(HttpClientAdapter adapter) =>
    ApiInstanceRepository(
      clientFor: (address) =>
          probeClientFor(address)..httpClientAdapter = adapter,
    );

/// A transport on which every request times out while connecting.
class _TimingOutAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => throw DioException.connectionTimeout(
    timeout: connectTimeout,
    requestOptions: options,
  );

  @override
  void close({bool force = false}) {}
}

/// A transport whose secure connection cannot be established: the platform's
/// failure reaches the client as it is, classified as nothing.
class _HandshakeFailingAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => throw const HandshakeException('CERTIFICATE_VERIFY_FAILED');

  @override
  void close({bool force = false}) {}
}

void main() {
  group('ApiInstanceRepository — readiness', () {
    test('Given an instance that reports ready '
        'When its readiness is checked '
        'Then the check succeeds, having asked that address\'s public '
        'readiness endpoint and nothing else (UC-01 step 5)', () async {
      final adapter = StubHttpAdapter()..on('GET', readyPath, instanceReady());

      final result = await _repository(adapter).checkReadiness(_vault);

      expect(result, isA<Success<void>>());
      final request = adapter.requests.single;
      expect(request.method, 'GET');
      expect('${request.uri}', 'https://vault.example/health/ready');
      expect(request.body, isEmpty);
    });

    test('Given an instance served under a path '
        'When its readiness is checked '
        'Then the endpoint is asked under that path', () async {
      final adapter = StubHttpAdapter()
        ..on('GET', '/cerberus$readyPath', instanceReady());

      final result = await _repository(adapter)
          .checkReadiness(_address('https://host.example/cerberus/'));

      expect(result, isA<Success<void>>());
      expect(
        '${adapter.requests.single.uri}',
        'https://host.example/cerberus/health/ready',
      );
    });

    test('Given an instance that cannot be reached '
        'When its readiness is checked '
        'Then the failure is an unreachable instance (UC-01 AF-02)', () async {
      final result = await _repository(StubHttpAdapter())
          .checkReadiness(_vault);

      expect(
        result,
        const Failure<void>(
          message: ApiInstanceRepository.unreachable,
          kind: FailureKind.unreachable,
        ),
      );
    });

    test('Given an instance that does not answer in time '
        'When its readiness is checked '
        'Then the failure is an unreachable instance (UC-01 AF-02)', () async {
      final result = await _repository(_TimingOutAdapter())
          .checkReadiness(_vault);

      expect(
        result,
        const Failure<void>(
          message: ApiInstanceRepository.unreachable,
          kind: FailureKind.unreachable,
        ),
      );
    });

    test('Given an address whose secure connection cannot be established '
        'When its readiness is checked '
        'Then the failure is an unreachable instance: nothing answered '
        '(UC-01 AF-02)', () async {
      final result = await _repository(_HandshakeFailingAdapter())
          .checkReadiness(_vault);

      expect(
        result,
        const Failure<void>(
          message: ApiInstanceRepository.unreachable,
          kind: FailureKind.unreachable,
        ),
      );
    });

    test(
      'Given an instance that answers 503 unhealthy '
      'When its readiness is checked '
      'Then the failure is an instance that is not ready (UC-01 AF-03)',
      () async {
        final adapter = StubHttpAdapter()
          ..on('GET', readyPath, instanceUnready());

        final result = await _repository(adapter).checkReadiness(_vault);

        expect(
          result,
          const Failure<void>(
            message: ApiInstanceRepository.notReady,
            kind: FailureKind.serverError,
          ),
        );
      },
    );

    test('Given an instance that answers with a failure of its own '
        'When its readiness is checked '
        'Then it is not ready, and the failure carries none of the '
        'answer\'s words (UC-01 AF-03)', () async {
      final adapter = StubHttpAdapter()..on('GET', readyPath, instanceFailed());

      final result = await _repository(adapter).checkReadiness(_vault);

      expect(
        result,
        const Failure<void>(
          message: ApiInstanceRepository.notReady,
          kind: FailureKind.serverError,
        ),
      );
      expect((result as Failure<void>).message, isNot(contains('internal')));
    });

    test('Given an address where something answers that is not a ready '
        'Cerberus instance '
        'When its readiness is checked '
        'Then it is not ready: only a readiness report saying healthy is one '
        '(UC-01 AF-03)', () async {
      const answers = <String, StubResponse>{
        'no such path': StubResponse(404),
        'healthy with a field the contract does not declare': StubResponse(
          200,
          {'status': 'healthy', 'database': 'healthy'},
        ),
        'a status the contract does not name': StubResponse(200, {
          'status': 'degraded',
        }),
        'unhealthy under 200': StubResponse(200, {'status': 'unhealthy'}),
        'not a readiness report': StubResponse(200, ['healthy']),
        'no body': StubResponse(200),
      };

      for (final MapEntry(key: name, value: answer) in answers.entries) {
        final adapter = StubHttpAdapter()..on('GET', readyPath, answer);

        final result = await _repository(adapter).checkReadiness(_vault);

        expect(
          result,
          const Failure<void>(
            message: ApiInstanceRepository.notReady,
            kind: FailureKind.serverError,
          ),
          reason: name,
        );
      }
    });
  });

  group('probeClientFor', () {
    test('Given an address that is not adopted '
        'When the client that probes it is built '
        'Then it points at that address, with the application\'s timeouts '
        'and no cache (FR-DA-12)', () {
      final dio = probeClientFor(_vault);

      expect(dio.options.baseUrl, 'https://vault.example');
      expect(dio.options.connectTimeout, connectTimeout);
      expect(dio.options.receiveTimeout, receiveTimeout);
      expect(
        dio.interceptors.where(
          (interceptor) => '${interceptor.runtimeType}'.contains('Cache'),
        ),
        isEmpty,
      );
    });
  });

  group('ApiInstanceRepository — the device\'s vault copy', () {
    test('Given a vault copy on the device '
        'When it is removed '
        'Then the removal succeeds (UC-01 AF-06)', () async {
      var deleted = false;
      final repository = ApiInstanceRepository(
        delete: () async => deleted = true,
      );

      final result = await repository.removeDeviceVault();

      expect(result, isA<Success<void>>());
      expect(deleted, isTrue);
    });

    test('Given a vault copy that cannot be deleted '
        'When it is removed '
        'Then a device-storage failure names what failed, and carries '
        'nothing of the platform message', () async {
      final repository = ApiInstanceRepository(
        delete: () async => throw _platformFailure,
      );

      final result = await repository.removeDeviceVault();

      expect(
        result,
        const Failure<void>(
          message: ApiInstanceRepository.vaultNotRemoved,
          kind: FailureKind.deviceStorage,
        ),
      );
      expect((result as Failure<void>).message, isNot(contains('PATH-MARKER')));
    });
  });
}
