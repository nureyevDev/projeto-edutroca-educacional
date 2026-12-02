import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'chat_service.dart';
import 'conversa_screen.dart';

class MensagensScreen extends StatelessWidget {
  const MensagensScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final chatService = ChatService();

    return SafeArea(
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: chatService.minhasConversas(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Não foi possível carregar suas conversas.'),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final conversas = [...(snapshot.data?.docs ?? [])];

          conversas.sort((a, b) {
            final dataA = a.data()['atualizadoEm'] as Timestamp?;
            final dataB = b.data()['atualizadoEm'] as Timestamp?;

            if (dataA == null && dataB == null) return 0;
            if (dataA == null) return 1;
            if (dataB == null) return -1;

            return dataB.compareTo(dataA);
          });

          if (conversas.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.chat_bubble_outline,
                      size: 70,
                      color: Color(0xFF673AB7),
                    ),
                    SizedBox(height: 18),
                    Text(
                      'Nenhuma conversa ainda',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Clique em “Tenho interesse” em um anúncio para iniciar uma conversa.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF777777)),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            itemCount: conversas.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, indice) {
              final documento = conversas[indice];
              final dados = documento.data();
              final titulo = dados['tituloAnuncio'] as String? ?? 'Anúncio';
              final ultimaMensagem =
                  dados['ultimaMensagem'] as String? ?? '';

              return Card(
                color: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFEDE7F6),
                    child: Icon(
                      Icons.chat_bubble_outline,
                      color: Color(0xFF673AB7),
                    ),
                  ),
                  title: Text(
                    titulo,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    ultimaMensagem.isEmpty
                        ? 'Conversa iniciada'
                        : ultimaMensagem,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ConversaScreen(
                          conversaId: documento.id,
                          tituloAnuncio: titulo,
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
