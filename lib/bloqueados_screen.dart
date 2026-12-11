import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'avatar_usuario.dart';
import 'chat_service.dart';

/// Lista de usuários bloqueados, com a opção de desbloquear.
/// Sem esta tela, um bloqueio feito por engano não tinha volta.
class BloqueadosScreen extends StatelessWidget {
  const BloqueadosScreen({super.key});

  Future<void> _confirmarDesbloqueio(
    BuildContext context,
    String outroUid,
    String nomeOutro,
  ) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Desbloquear usuário?'),
        content: Text(
          'Os anúncios de $nomeOutro vão voltar a aparecer nas '
          'ofertas e vocês poderão conversar de novo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Desbloquear'),
          ),
        ],
      ),
    );
    if (confirmar != true || !context.mounted) return;
    try {
      await ChatService().desbloquearUsuario(outroUid);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Usuário desbloqueado.')),
      );
    } catch (erro) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível desbloquear: $erro'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFFF8F8F8),
      appBar: AppBar(
        title: const Text('Usuários bloqueados'),
        backgroundColor: const Color(0xFFF8F8F8),
        foregroundColor: const Color(0xFF673AB7),
        elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('usuarios')
            .doc(uid)
            .collection('bloqueados')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.block,
                      size: 70,
                      color: Color(0xFF673AB7),
                    ),
                    SizedBox(height: 18),
                    Text(
                      'Nenhum usuário bloqueado',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Quando você bloquear alguém, a pessoa aparece aqui '
                      'e dá para desbloquear.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF777777)),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, indice) {
              final outroUid = docs[indice].id;
              return Card(
                color: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: ListTile(
                  leading: AvatarUsuario(uid: outroUid),
                  title: FutureBuilder<String>(
                    future: ChatService().nomeDoUsuario(outroUid),
                    builder: (context, snapshot) => Text(
                      snapshot.data ?? 'Usuário',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  trailing: TextButton(
                    onPressed: () async {
                      final nome = await ChatService()
                          .nomeDoUsuario(outroUid);
                      if (!context.mounted) return;
                      await _confirmarDesbloqueio(context, outroUid, nome);
                    },
                    child: const Text('Desbloquear'),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
