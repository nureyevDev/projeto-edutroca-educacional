import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import 'chat_service.dart';

/// Sininho de notificações dentro do app (gratuito, sem push):
/// mensagens novas e favoritos em anúncios.
class NotificacoesScreen extends StatelessWidget {
  final void Function(String conversaId) aoAbrirConversa;
  final void Function(String anuncioId) aoAbrirAnuncio;

  const NotificacoesScreen({
    super.key,
    required this.aoAbrirConversa,
    required this.aoAbrirAnuncio,
  });

  String _tempoAtras(Timestamp? data) {
    if (data == null) return '';
    final diferenca = DateTime.now().difference(data.toDate());
    if (diferenca.inMinutes < 1) return 'agora';
    if (diferenca.inMinutes < 60) return 'há ${diferenca.inMinutes} min';
    if (diferenca.inHours < 24) return 'há ${diferenca.inHours} h';
    return 'há ${diferenca.inDays} d';
  }

  @override
  Widget build(BuildContext context) {
    final chatService = ChatService();

    return Scaffold(
      backgroundColor: const Color(0xFFF8F8F8),
      appBar: AppBar(
        title: const Text('Notificações'),
        backgroundColor: const Color(0xFFF8F8F8),
        foregroundColor: const Color(0xFF673AB7),
        elevation: 0,
        actions: [
          TextButton(
            onPressed: () async {
              await chatService.marcarTodasNotificacoesComoLidas();
            },
            child: const Text('Marcar todas como lidas'),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: chatService.minhasNotificacoes(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Não foi possível carregar as notificações.'),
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
                      Icons.notifications_none,
                      size: 70,
                      color: Color(0xFF673AB7),
                    ),
                    SizedBox(height: 18),
                    Text(
                      'Nenhuma notificação ainda',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Quando alguém mandar mensagem ou favoritar '
                      'um anúncio seu, aparece aqui.',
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
              final doc = docs[indice];
              final dados = doc.data();
              final lida = dados['lida'] == true;
              final tipo = (dados['tipo'] ?? '').toString();
              final titulo = (dados['titulo'] ?? '').toString();
              final texto = (dados['texto'] ?? '').toString();
              final referenciaId = (dados['referenciaId'] ?? '').toString();

              return Card(
                color: lida ? Colors.white : const Color(0xFFF3EFFF),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFEDE7F6),
                    child: Icon(
                      tipo == 'favorito'
                          ? Icons.favorite
                          : Icons.chat_bubble_outline,
                      color: const Color(0xFF673AB7),
                    ),
                  ),
                  title: Text(
                    titulo,
                    style: TextStyle(
                      fontWeight:
                          lida ? FontWeight.w600 : FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    '$texto\n${_tempoAtras(dados['criadoEm'] as Timestamp?)}',
                  ),
                  isThreeLine: true,
                  onTap: () async {
                    await chatService.marcarNotificacaoComoLida(doc.id);
                    if (!context.mounted) return;
                    if (tipo == 'mensagem' && referenciaId.isNotEmpty) {
                      aoAbrirConversa(referenciaId);
                    } else if (tipo == 'favorito' &&
                        referenciaId.isNotEmpty) {
                      aoAbrirAnuncio(referenciaId);
                    }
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
