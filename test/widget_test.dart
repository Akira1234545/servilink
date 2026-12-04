import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:servilink/core/servilink_theme.dart';
import 'package:servilink/main.dart';
import 'package:servilink/models/catalog.dart';
import 'package:servilink/repositories/servilink_repository.dart';
import 'package:servilink/viewmodels/dashboard_model.dart';
import 'package:servilink/views/auth_view.dart';
import 'package:servilink/views/dashboard_view.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _UnusedRepository implements ServiLinkRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CatalogRepository extends _UnusedRepository {
  @override
  String get userId => 'client';
}

void main() {
  testWidgets('Informa cuando falta la configuración de Supabase', (
    tester,
  ) async {
    await tester.pumpWidget(const ServiLink());
    expect(find.text('ServiLink'), findsOneWidget);
    expect(
      find.text('Configura Supabase para iniciar ServiLink.'),
      findsOneWidget,
    );
  });

  testWidgets('Permite pasar del inicio de sesión al registro', (tester) async {
    tester.view.physicalSize = const Size(390, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: servilinkTheme(),
        home: AuthView(repository: _UnusedRepository()),
      ),
    );
    expect(find.text('Iniciar sesión'), findsOneWidget);
    final register = find.text('Quiero crear una cuenta');
    await tester.ensureVisible(register);
    await tester.tap(register);
    await tester.pump();
    expect(find.text('Crear cuenta'), findsOneWidget);
    expect(find.text('Registrarme'), findsOneWidget);
  });

  testWidgets('El catálogo permite buscar y abrir un servicio', (tester) async {
    final model = DashboardModel(_CatalogRepository())
      ..ready = true
      ..services = [
        Service({
          'id': 'service',
          'professional_id': 'professional',
          'title': 'Instalación de luminarias',
          'description': 'Instalación y revisión de luces.',
          'categories': {'name': 'Electricidad'},
          'profiles': {'full_name': 'Ana'},
        }),
      ];
    addTearDown(model.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: servilinkTheme(),
        home: ChangeNotifierProvider.value(
          value: model,
          child: const DashboardView(),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField), 'plomería');
    await tester.pump();
    expect(find.text('No encontramos servicios.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'luminarias');
    await tester.pump();
    await tester.tap(find.text('Instalación de luminarias'));
    await tester.pumpAndSettle();
    expect(find.text('Instalación y revisión de luces.'), findsOneWidget);
    expect(find.text('Solicitar'), findsOneWidget);
  });

  testWidgets(
    'Rechaza correo inválido y contraseña corta antes de autenticar',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: AuthView(repository: _UnusedRepository())),
      );
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.first, 'sin-arroba');
      await tester.enterText(fields.last, '123');
      final submit = find.text('Entrar');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();
      expect(find.text('Ingresa un correo válido'), findsOneWidget);
      expect(find.text('Ingresa al menos seis caracteres'), findsOneWidget);
    },
  );

  test('La búsqueda combina nombre y categoría y admite limpiar filtros', () {
    final model = DashboardModel(_CatalogRepository())
      ..services = [
        Service({'title': 'Revisión eléctrica', 'category_id': 1}),
        Service({'title': 'Revisión de cañerías', 'category_id': 2}),
        Service({'title': 'Instalación de luces', 'category_id': 1}),
      ];
    addTearDown(model.dispose);
    model.filter('  REVISIÓN ', 1);
    expect(model.filtered.map((service) => service.title), [
      'Revisión eléctrica',
    ]);
    model.filter('', null);
    expect(model.filtered, hasLength(3));
  });

  test(
    'Explica por qué un servicio con solicitudes no puede borrarse',
    () async {
      final model = DashboardModel(_CatalogRepository());
      addTearDown(model.dispose);
      for (final code in ['23001', '23503']) {
        final saved = await model.run(() async {
          throw PostgrestException(
            message: 'Restricción de historial',
            code: code,
          );
        });
        expect(saved, isFalse);
        expect(model.busy, isFalse);
        expect(model.error, 'Este servicio tiene solicitudes asociadas.');
      }
    },
  );
}
