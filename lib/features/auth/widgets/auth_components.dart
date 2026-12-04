import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:copramart/core/theme/app_theme.dart';

class AuthScreen extends StatelessWidget {
  const AuthScreen({
    super.key,
    required this.heading,
    required this.title,
    required this.subtitle,
    required this.child,
    required this.onBack,
  });
  final String heading;
  final String title;
  final String subtitle;
  final Widget child;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 800) return _formContent(context, 390);
          return Row(
            children: [
              const Expanded(flex: 5, child: _AuthBrandPanel()),
              Expanded(flex: 5, child: _formContent(context, 480)),
            ],
          );
        },
      ),
    ),
  );

  Widget _formContent(BuildContext context, double width) => Center(
    child: SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 38,
                    height: 38,
                    child: IconButton(
                      onPressed: onBack,
                      icon: Icon(
                        Icons.chevron_left,
                        size: 22,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      style: IconButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      heading,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 38),
                ],
              ),
              const SizedBox(height: 38),
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF4EB),
                  borderRadius: BorderRadius.circular(15),
                ),
                alignment: Alignment.center,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color(0xFF14532D), Color(0xFF22C55E)],
                    ),
                  ),
                  child: const Icon(
                    Icons.person_outline,
                    size: 22,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 25),
              Text(title, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 5),
              Text(
                subtitle,
                style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 30),
              child,
            ],
          ),
        ),
      ),
    ),
  );
}

class _AuthBrandPanel extends StatelessWidget {
  const _AuthBrandPanel();
  @override
  Widget build(BuildContext context) => Container(
    height: double.infinity,
    padding: const EdgeInsets.all(56),
    decoration: const BoxDecoration(image: DecorationImage(
      image: AssetImage('assets/images/coconut_hero.png'), fit: BoxFit.cover,
      alignment: Alignment.centerRight,
      colorFilter: ColorFilter.mode(Color(0x99064E3B), BlendMode.darken))),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.spa, color: Color(0xFFA3E635), size: 30),
            SizedBox(width: 11),
            Text(
              'CocoMart',
              style: TextStyle(
                color: Colors.white,
                fontSize: 23,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const Spacer(),
        const Text(
          'A better market for\nyour harvest.',
          style: TextStyle(
            color: Colors.white,
            fontSize: 38,
            height: 1.12,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'Connect with buyers and keep track of opportunities for your farm.',
          style: TextStyle(color: Color(0xFFD6EEE1), fontSize: 16, height: 1.5),
        ),
        const Spacer(),
      ],
    ),
  );
}

class AuthField extends StatefulWidget {
  const AuthField({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    required this.validator,
    this.keyboardType,
    this.obscureText = false,
    this.onSubmitted,
    this.onChanged,
  });
  final String label;
  final String hint;
  final TextEditingController controller;
  final String? Function(String?) validator;
  final TextInputType? keyboardType;
  final bool obscureText;
  final VoidCallback? onSubmitted;
  final ValueChanged<String>? onChanged;

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  bool passwordVisible = false;
  final FocusNode fieldFocus = FocusNode();

  @override
  void dispose() {
    fieldFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        widget.label,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 7),
      Focus(
        onKeyEvent: (_, event) {
          if (widget.onSubmitted != null && event is KeyDownEvent &&
              (event.logicalKey == LogicalKeyboardKey.enter ||
                  event.logicalKey == LogicalKeyboardKey.numpadEnter)) {
            widget.onSubmitted!.call();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: TextFormField(
          focusNode: fieldFocus,
          controller: widget.controller,
          onChanged: widget.onChanged,
          validator: widget.validator,
          keyboardType: widget.keyboardType,
          obscureText: widget.obscureText && !passwordVisible,
          textInputAction: widget.obscureText ? TextInputAction.done : TextInputAction.next,
          onFieldSubmitted: (_) => widget.onSubmitted?.call(),
          style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurface),
          decoration: InputDecoration(
            hintText: widget.hint,
            suffixIcon: widget.obscureText
                ? IconButton(
                    tooltip: passwordVisible ? 'Hide password' : 'Show password',
                    onPressed: () {
                      setState(() => passwordVisible = !passwordVisible);
                      fieldFocus.requestFocus();
                    },
                    icon: Icon(passwordVisible
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined),
                  )
                : null,
            hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
            filled: true,
            fillColor: Theme.of(context).colorScheme.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: Color(0xFFDCE5DD)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: Color(0xFFDCE5DD)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: leaf, width: 1.5),
            ),
          ),
        ),
      ),
    ],
  );
}

class AuthError extends StatelessWidget {
  const AuthError({super.key, required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Text(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}

class AuthButton extends StatelessWidget {
  const AuthButton({
    super.key,
    required this.label,
    required this.loading,
    required this.onPressed,
  });
  final String label;
  final bool loading;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 49,
    child: ElevatedButton(
      onPressed: loading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: leaf,
        foregroundColor: Colors.white,
        disabledBackgroundColor: const Color(0xFF80AA99),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
        elevation: 4,
        shadowColor: const Color(0x33176B50),
      ),
      child: loading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
    ),
  );
}
