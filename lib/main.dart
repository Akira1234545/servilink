import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/servilink_theme.dart';
import 'repositories/servilink_repository.dart';
import 'viewmodels/dashboard_model.dart';
import 'views/auth_view.dart';
import 'views/dashboard_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  ServiLinkRepository? repository;
  if (url.isNotEmpty && key.isNotEmpty) {
    await Supabase.initialize(url: url, anonKey: key);
    repository = ServiLinkRepository(Supabase.instance.client);
  }
  runApp(ServiLink(repository: repository));
}

class ServiLink extends StatelessWidget {
  const ServiLink({super.key, this.repository});
  final ServiLinkRepository? repository;

  @override
  Widget build(BuildContext context) {
    final repo = repository;
    return MaterialApp(
      title: 'ServiLink',
      debugShowCheckedModeBanner: false,
      theme: servilinkTheme(),
      home: repo == null
          ? Scaffold(
              appBar: AppBar(title: const Text('ServiLink')),
              body: const Center(
                child: Text('Configura Supabase para iniciar ServiLink.'),
              ),
            )
          : StreamBuilder<AuthState>(
              stream: repo.auth.onAuthStateChange,
              builder: (context, snapshot) {
                final user = repo.auth.currentUser;
                if (user == null) return AuthView(repository: repo);
                return ChangeNotifierProvider(
                  key: ValueKey(user.id),
                  create: (_) => DashboardModel(repo)..run(),
                  child: const DashboardView(),
                );
              },
            ),
    );
  }
}
