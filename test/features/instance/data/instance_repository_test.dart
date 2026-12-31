import 'package:cerberus_ui/features/instance/data/api_instance_repository.dart';
import 'package:cerberus_ui/features/instance/data/instance_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('instanceRepositoryProvider', () {
    test('Given no instance adopted '
        'When the repository is read '
        'Then it is the API-backed one, needing no adopted instance to '
        'check a candidate (FR-DA-01, FR-CF-03)', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(
        container.read(instanceRepositoryProvider),
        isA<ApiInstanceRepository>(),
      );
    });
  });
}
