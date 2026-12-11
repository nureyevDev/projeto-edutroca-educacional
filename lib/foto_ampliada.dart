import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

/// Abre uma foto em tela cheia, com zoom (pinça) e botão de fechar.
Future<void> mostrarFotoAmpliada(
  BuildContext context,
  Uint8List bytes, {
  String titulo = 'Foto',
}) async {
  await showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (dialogContext) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4,
                child: Image.memory(bytes),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                tooltip: 'Fechar',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                ),
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(dialogContext),
              ),
            ),
            Positioned(
              left: 16,
              bottom: 16,
              child: Text(
                titulo,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Busca a foto de perfil de um usuário e abre ampliada.
/// Sem foto, avisa em vez de abrir uma tela vazia.
Future<void> mostrarFotoPerfilAmpliada(
  BuildContext context,
  String uid, {
  String nome = '',
}) async {
  if (uid.isEmpty) return;
  try {
    final documento = await FirebaseFirestore.instance
        .collection('usuarios')
        .doc(uid)
        .get();
    final fotoBase64 =
        (documento.data()?['fotoPerfilBase64'] ?? '').toString();
    if (fotoBase64.isEmpty || !context.mounted) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Este usuário ainda não tem foto de perfil.'),
          ),
        );
      }
      return;
    }
    final bytes = base64Decode(fotoBase64);
    if (!context.mounted) return;
    await mostrarFotoAmpliada(
      context,
      bytes,
      titulo: nome.isEmpty ? 'Foto de perfil' : nome,
    );
  } on FormatException {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível abrir a foto de perfil.'),
        ),
      );
    }
  }
}
