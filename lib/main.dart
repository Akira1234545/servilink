import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/servilink_theme.dart';
import 'local/recent_services_store.dart';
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
    if (repo != null) return _RoutedWorkspace(repository: repo);
    return MaterialApp(
      title: 'ServiLink',
      debugShowCheckedModeBanner: false,
      theme: servilinkTheme(),
      home: Scaffold(
        appBar: AppBar(title: const Text('ServiLink')),
        body: const Center(
          child: Text('Configura Supabase para iniciar ServiLink.'),
        ),
      ),
    );
  }
}

const workspacePaths = [
  '/explorar',
  '/mapa',
  '/mis-servicios',
  '/solicitudes',
  '/calendario',
  '/perfil',
];

class _RoutedWorkspace extends StatefulWidget {
  const _RoutedWorkspace({required this.repository});

  final ServiLinkRepository repository;

  @override
  State<_RoutedWorkspace> createState() => _RoutedWorkspaceState();
}

class _RoutedWorkspaceState extends State<_RoutedWorkspace> {
  late final recentStore = RecentServicesStore();
  late final GoRouter router = GoRouter(
    routes: [
      GoRoute(path: '/', redirect: (_, _) => workspacePaths.first),
      ShellRoute(
        builder: (context, state, child) => StreamBuilder<AuthState>(
          stream: widget.repository.auth.onAuthStateChange,
          builder: (context, snapshot) {
            final user = widget.repository.auth.currentUser;
            if (user == null) return AuthView(repository: widget.repository);
            return ChangeNotifierProvider(
              key: ValueKey(user.id),
              create: (_) =>
                  DashboardModel(widget.repository, recentStore: recentStore)
                    ..run(),
              child: child,
            );
          },
        ),
        routes: [
          for (var index = 0; index < workspacePaths.length; index++)
            GoRoute(
              path: workspacePaths[index],
              pageBuilder: (context, state) => NoTransitionPage<void>(
                key: const ValueKey('workspace'),
                child: DashboardView(
                  initialSection: workspacePaths.indexOf(state.uri.path),
                  onSectionChanged: (section) =>
                      router.go(workspacePaths[section]),
                ),
              ),
            ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('ServiLink')),
      body: Center(
        child: FilledButton(
          onPressed: () => router.go('/'),
          child: const Text('Volver a Explorar'),
        ),
      ),
    ),
  );

  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'ServiLink',
    debugShowCheckedModeBanner: false,
    theme: servilinkTheme(),
    routerConfig: router,
  );
}
