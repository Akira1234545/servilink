import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/servilink_theme.dart';
import '../core/servilink_surfaces.dart';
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
    body: ServiLinkBackdrop(
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 860;
            final formPanel = _formPanel(context);
            final intro = _intro(context, wide);
            return Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(wide ? 46 : 18),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: wide
                      ? Row(
                          children: [
                            Expanded(flex: 5, child: intro),
                            const SizedBox(width: 52),
                            Expanded(flex: 4, child: formPanel),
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
    ),
  );

  Widget _intro(BuildContext context, bool wide) => Padding(
    padding: EdgeInsets.symmetric(horizontal: wide ? 14 : 5, vertical: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ServiLinkWordmark(),
        SizedBox(height: wide ? 58 : 22),
        Text(
          wide ? 'Profesionales\ncerca de ti.' : 'Servicios cerca de ti',
          style: TextStyle(
            color: Colors.white,
            fontSize: wide ? 66 : 31,
            height: .99,
            letterSpacing: wide ? -2.7 : -.8,
            fontWeight: FontWeight.w800,
            shadows: const [Shadow(color: Color(0xbb09151c), blurRadius: 18)],
          ),
        ),
      ],
    ),
  );
  Widget _formPanel(BuildContext context) {
    final theme = Theme.of(context);
    return GlassPanel(
      radius: 28,
      child: Padding(
        padding: const EdgeInsets.all(30),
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
