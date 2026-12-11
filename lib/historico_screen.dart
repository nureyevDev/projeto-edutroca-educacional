import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'chat_service.dart';
import 'conversa_screen.dart';

/// Histórico de negociações: todas as conversas do usuário,
/// da mais recente para a mais antiga, para achar de novo
/// uma negociação sem precisar procurar o anúncio.
class HistoricoScreen extends StatelessWidget {
  const HistoricoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final meuUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final chatService = ChatService();

    return Scaffold(
      backgroundColor: const Color(0xFFF8F8F8),
      appBar: AppBar(
        title: const Text('Minhas negociações'),
        backgroundColor: const Color(0xFFF8F8F8),
        foregroundColor: const Color(0xFF673AB7),
        elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: chatService.minhasConversas(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Não foi possível carregar o histórico.'),
            );
          }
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
                      Icons.history,
                      size: 70,
                      color: Color(0xFF673AB7),
                    ),
                    SizedBox(height: 18),
                    Text(
                      'Nenhuma negociação ainda',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Quando você clicar em "Tenho interesse" em um '
                      'anúncio, a conversa aparece aqui.',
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
              final dados = docs[indice].data();
              final outroUid = meuUid == dados['compradorId']
                  ? (dados['vendedorId'] ?? '').toString()
                  : (dados['compradorId'] ?? '').toString();
              final outroNome = meuUid == dados['compradorId']
                  ? (dados['nomeVendedor'] ?? 'Vendedor').toString()
                  : (dados['nomeComprador'] ?? 'Comprador').toString();
              final tituloAnuncio =
                  (dados['tituloAnuncio'] ?? 'Anúncio').toString();
              final ultimaMensagem =
                  (dados['ultimaMensagem'] ?? '').toString();

              return Card(
                color: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: ListTile(
                  title: Text(
                    tituloAnuncio,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '$outroNome\n${ultimaMensagem.isEmpty ? 'Sem mensagens ainda' : ultimaMensagem}',
                  ),
                  isThreeLine: true,
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: Color(0xFF673AB7),
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ConversaScreen(
                          conversaId: docs[indice].id,
                          tituloAnuncio: tituloAnuncio,
                          outroUsuarioId: outroUid,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
