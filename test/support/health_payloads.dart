/// Readiness answers shaped as the Cerberus API's contract defines them
/// (`GET /health/ready`, API UC-55): a `HealthStatus` and nothing else, with
/// 200 when ready and 503 when not. It never names a dependency.
library;

import 'stub_http_adapter.dart';

const readyPath = '/health/ready';

/// 200: every dependency the instance needs is available.
StubResponse instanceReady() => const StubResponse(200, {'status': 'healthy'});

/// 503: the instance answers, and is not ready.
StubResponse instanceUnready() =>
    const StubResponse(503, {'status': 'unhealthy'});

/// 500: the API's `internal_failure`, in its `ProcessOutput` envelope.
StubResponse instanceFailed() => const StubResponse(500, {
  'messages': <String>[],
  'errors': ['internal_failure'],
  'timestamp': '2026-10-08T12:00:00Z',
  'success': false,
});
