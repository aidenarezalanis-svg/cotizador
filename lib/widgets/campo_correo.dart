import 'package:flutter/material.dart';

import '../data/validacion_correo.dart';

/// Campo de correo que sugiere corregir errores comunes del dominio, sin
/// bloquear: "¿Quisiste decir ana@gmail.com?".
class CampoCorreo extends StatelessWidget {
  const CampoCorreo({
    super.key,
    required this.controller,
    required this.decoration,
    this.validator = validarCorreo,
    this.enabled = true,
    this.onEditingComplete,
  });
  final TextEditingController controller;
  final InputDecoration decoration;
  final FormFieldValidator<String> validator;
  final bool enabled;
  final VoidCallback? onEditingComplete;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: controller,
            enabled: enabled,
            decoration: decoration,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            autofillHints: const [AutofillHints.email],
            onEditingComplete: onEditingComplete,
            validator: validator,
          ),
          ValueListenableBuilder(
            valueListenable: controller,
            builder: (_, valor, __) {
              final sugerencia = sugerirCorreo(valor.text);
              if (sugerencia == null) return const SizedBox.shrink();
              return Semantics(
                liveRegion: true,
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('¿Quisiste decir $sugerencia?'),
                    TextButton(
                      onPressed:
                          enabled ? () => controller.text = sugerencia : null,
                      child: const Text('Corregir'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      );
}
