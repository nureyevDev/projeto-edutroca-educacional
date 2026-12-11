import 'package:material_ui/material_ui.dart';

import 'chat_service.dart';

const motivosDenuncia = [
  'Conteúdo impróprio',
  'Golpe ou fraude',
  'Assédio ou comportamento ofensivo',
  'Anúncio falso ou enganoso',
  'Outro',
];

/// Abre o diálogo de denúncia e grava a denúncia no Firestore.
/// Retorna true quando a denúncia foi enviada.
Future<bool> mostrarDialogoDenuncia(
  BuildContext context, {
  required String tipo,
  required String alvoId,
  String denunciadoId = '',
  String anuncioId = '',
}) async {
  var motivoSelecionado = motivosDenuncia.first;
  final detalhesController = TextEditingController();

  final enviado = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          return AlertDialog(
            title: const Text('Denunciar'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Conte para a moderação o que aconteceu. '
                    'Sua denúncia fica registrada para análise.',
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: motivoSelecionado,
                    decoration: const InputDecoration(
                      labelText: 'Motivo',
                      prefixIcon: Icon(Icons.flag_outlined),
                    ),
                    items: motivosDenuncia
                        .map(
                          (motivo) => DropdownMenuItem<String>(
                            value: motivo,
                            child: Text(motivo),
                          ),
                        )
                        .toList(),
                    onChanged: (valor) {
                      if (valor == null) return;
                      setDialogState(() => motivoSelecionado = valor);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: detalhesController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Detalhes (opcional)',
                      hintText: 'Descreva o que aconteceu',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                onPressed: () async {
                  try {
                    await ChatService().denunciar(
                      tipo: tipo,
                      alvoId: alvoId,
                      denunciadoId: denunciadoId,
                      anuncioId: anuncioId,
                      motivo: motivoSelecionado,
                      detalhes: detalhesController.text.trim(),
                    );
                    if (dialogContext.mounted) {
                      Navigator.pop(dialogContext, true);
                    }
                  } catch (_) {
                    if (dialogContext.mounted) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Não foi possível enviar a denúncia. '
                            'Tente novamente.',
                          ),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Enviar denúncia'),
              ),
            ],
          );
        },
      );
    },
  );

  detalhesController.dispose();
  return enviado == true;
}
