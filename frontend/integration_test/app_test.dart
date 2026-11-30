// Single entry point for the end-to-end suite. On Windows, `flutter test
// integration_test` launches the app once per *_test.dart file and later
// launches fail, so all journeys run from here in one app process.
//
// Run: flutter test integration_test -d windows
import 'package:integration_test/integration_test.dart';

import 'backup_pdf_search_journeys.dart' as backup_pdf_search;
import 'favorites_journeys.dart' as favorites;
import 'library_journeys.dart' as library_structure;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  library_structure.main();
  favorites.main();
  backup_pdf_search.main();
}
