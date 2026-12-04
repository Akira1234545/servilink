import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/servilink_theme.dart';
import '../repositories/servilink_repository.dart';

class AuthView extends StatefulWidget {
  const AuthView({required this.repository, super.key});
  final ServiLinkRepository repository;

  @override
  State<AuthView> createState() => _AuthViewState();
}

class _AuthViewState extends State<AuthView> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  bool register = false;
  bool busy = false;
  bool showPassword = false;
  String? feedback;
  bool feedbackIsError = false;

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    setState(() {
      busy = true;
      feedback = null;
    });
    final auth = widget.repository.auth;
    try {
      if (register) {
        final result = await auth.signUp(
          email: email.text.trim(),
          password: password.text,
        );
        if (result.session == null && mounted) {
          setState(() {
            register = false;
            feedbackIsError = false;
            feedback = 'Revisa tu correo para confirmar la cuenta.';
          });
        }
      } else {
        await auth.signInWithPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }
    } catch (error) {
      if (!mounted) return;
      final message = switch (error) {
        AuthException(code: 'email_not_confirmed') =>
          'Confirma tu correo antes de iniciar sesión.',
        AuthException(code: 'invalid_credentials') =>
          'Revisa el correo y la contraseña.',
        AuthException(code: 'user_already_exists' || 'email_exists') => 'Ese correo ya está registrado. Pulsa «Ya tengo una cuenta» para entrar.',
        AuthException(code: 'email_address_not_authorized') => 'Este proyecto todavía no puede enviar confirmaciones a esa dirección.',
        AuthException(
          code: 'over_email_send_rate_limit' ||
              'over_request_rate_limit' ||
              'over_sms_send_rate_limit',
        ) =>
          'Se alcanzó el límite temporal de intentos. Espera antes de volver a probar.',
        AuthException(code: 'email_address_invalid') =>
          'Usa una dirección de correo válida a la que tengas acceso.',
        AuthException(code: 'weak_password') =>
          'Elige una contraseña más fuerte.',
        AuthException(code: 'signup_disabled' || 'email_provider_disabled') =>
          'El registro por correo está deshabilitado en este proyecto.',
        AuthRetryableFetchException() =>
          'No se pudo contactar con el servicio de acceso. Revisa tu conexión.',
        _ => 'No se pudo completar la operación. Inténtalo de nuevo.',
      };
      setState(() {
        feedback = message;
        feedbackIsError = true;
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 860;
          final formPanel = _formPanel(context);
          final intro = _intro(context, wide);
          return Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(wide ? 36 : 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: wide
                    ? Row(
                        children: [
                          Expanded(child: intro),
                          const SizedBox(width: 28),
                          Expanded(child: formPanel),
                        ],
                      )
                    : Column(
                        children: [
                          intro,
                          const SizedBox(height: 16),
                          formPanel,
                        ],
                      ),
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _intro(BuildContext context, bool wide) => ClipRRect(
    borderRadius: BorderRadius.circular(26),
    child: ColoredBox(
      color: ink,
      child: SizedBox(
        height: wide ? 470 : 152,
        width: double.infinity,
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _RouteArtwork())),
            Padding(
              padding: EdgeInsets.all(wide ? 32 : 20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ServiLinkWordmark(),
                  if (wide)
                    const Text(
                      'Profesionales\ncerca de ti.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 38,
                        height: 1.06,
                        letterSpacing: -1.1,
                        fontWeight: FontWeight.w800,
                      ),
                    )
                  else
                    const Text(
                      'Servicios cerca de ti',
                      style: TextStyle(
                        color: mint,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _formPanel(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Form(
          key: form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  register ? 'Crear cuenta' : 'Iniciar sesión',
                  style: theme.textTheme.headlineLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  register
                      ? 'Usa tu cuenta para pedir u ofrecer servicios.'
                      : 'Accede a tus servicios y solicitudes.',
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: email,
                  enabled: !busy,
                  decoration: const InputDecoration(
                    labelText: 'Correo electrónico',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  validator: (value) =>
                      !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                          .hasMatch(value!.trim())
                      ? 'Ingresa un correo válido'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: password,
                  enabled: !busy,
                  decoration: InputDecoration(
                    labelText: 'Contraseña',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: showPassword
                          ? 'Ocultar contraseña'
                          : 'Mostrar contraseña',
                      onPressed: () =>
                          setState(() => showPassword = !showPassword),
                      icon: Icon(
                        showPassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
                  ),
                  obscureText: !showPassword,
                  autofillHints: [
                    register
                        ? AutofillHints.newPassword
                        : AutofillHints.password,
                  ],
                  validator: (value) => value!.length < 6
                      ? 'Ingresa al menos seis caracteres'
                      : null,
                  onFieldSubmitted: (_) {
                    if (!busy) submit();
                  },
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: busy ? null : submit,
                  child: Text(
                    busy
                        ? 'Un momento…'
                        : register
                        ? 'Registrarme'
                        : 'Entrar',
                  ),
                ),
                if (feedback != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        feedback!,
                        style: TextStyle(
                          color: feedbackIsError
                              ? theme.colorScheme.error
                              : lagoon,
                        ),
                      ),
                    ),
                  ),
                TextButton(
                  onPressed: busy
                      ? null
                      : () => setState(() {
                          register = !register;
                          feedback = null;
                        }),
                  child: Text(
                    register
                        ? 'Ya tengo una cuenta'
                        : 'Quiero crear una cuenta',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RouteArtwork extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final grid = Paint()
      ..color = const Color(0xff315451)
      ..strokeWidth = 1;
    for (var x = -h; x < w; x += 34) {
      canvas.drawLine(Offset(x, h), Offset(x + h * .8, 0), grid);
    }
    for (var y = 18.0; y < h; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(w, y), grid);
    }
    final start = Offset(w * .19, h * .55);
    final end = Offset(w * .79, h * .32);
    final route = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(w * .38, h * .72, w * .40, h * .18, w * .57, h * .30)
      ..quadraticBezierTo(w * .68, h * .41, end.dx, end.dy);
    canvas.drawPath(
      route,
      Paint()
        ..color = const Color(0xff72b49a)
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(start, 6, Paint()..color = mint);
    canvas.drawCircle(end, 21, Paint()..color = const Color(0xff365b55));
    canvas.drawCircle(end, 10, Paint()..color = sand);
  }

  @override
  bool shouldRepaint(covariant _RouteArtwork oldDelegate) => false;
}
