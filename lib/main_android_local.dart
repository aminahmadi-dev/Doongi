import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'application/state.dart';
import 'data/database.dart';
import 'data/repository.dart';
import 'platform/android_database.dart';
import 'presentation/app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AndroidLocalApp());
}

class AndroidLocalApp extends StatelessWidget {
  const AndroidLocalApp({super.key});

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [
      repositoryProvider.overrideWith((ref) {
        final database = DoongiDatabase(openAndroidDatabase());
        ref.onDispose(() async {
          try {
            await database.close();
          } catch (error) {
            debugPrint('Doongi database close failed: ${error.runtimeType}');
          }
        });
        return LedgerRepository(
          database,
          annualAccess: () => hasAnnualAccess(ref),
        );
      }),
    ],
    child: const DoongiApp(),
  );
}
