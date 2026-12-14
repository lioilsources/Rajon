import 'package:integration_test/integration_test_driver.dart';

/// Driver for `flutter drive --profile`: writes frame timings of
/// watchPerformance blocks to build/integration_response_data.json.
Future<void> main() => integrationDriver();
