import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'avatar_usuario.dart';
import 'chat_service.dart';
import 'denuncia_dialog.dart';
import 'conversa_screen.dart';

class MensagensScreen extends StatelessWidget {
  const MensagensScreen({super.key});

  String _uidDaOutraPessoa(Map<String, dynamic> dados, String meuUid) {
    final compradorId = (dados['compradorId'] ?? '').toString();
    final vendedorId = (dados['vendedorId'] ?? '').toString();
    return meuUid == compradorId ? vendedorId : compradorId;
  }

  int _naoLidas(Map<String, dynamic> dados, String meuUid) {
    final mapa = dados['naoLidasPor'];
    if (mapa is Map) {
      final valor = mapa[meuUid];
      if (valor is num) return valor.toInt();
    }
    return 0;
  }

  Future<void> _confirmarExclusao(
    BuildContext context,
    ChatService chatService,
    String conversaId,
  ) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir conversa para você?'),
        content: const Text(
          'A conversa some da sua lista, mas continua para a outra '
          'pessoa. Se ela mandar uma mensagem nova, a conversa volta '
          'a aparecer para você.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    try {
      await chatService.excluirConversaParaMim(conversaId);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Conversa excluída para você.')),
      );
    } catch (erro) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível excluir: $erro'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _confirmarBloqueio(
    BuildContext context,
    ChatService chatService,
    String outroUid,
  ) async {
    if (outroUid.isEmpty) return;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bloquear usuário?'),
        content: const Text(
          'Os anúncios dessa pessoa vão sumir das ofertas e a '
          'conversa será ocultada da sua lista.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Bloquear'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    try {
      await chatService.bloquearUsuario(outroUid);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Usuário bloqueado.')),
      );
    } catch (erro) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível bloquear: $erro'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final chatService = ChatService();
    final meuUid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return SafeArea(
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: chatService.minhasConversas(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Não foi possível carregar suas conversas.'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final conversas = [...(snapshot.data?.docs ?? [])]
            ..removeWhere(
              (documento) =>
                  chatService.conversaOcultaParaMim(documento.data()),
            );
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
                    Icon(Icons.chat_bubble_outline, size: 70, color: Color(0xFF673AB7)),
                    SizedBox(height: 18),
                    Text('Nenhuma conversa ainda', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                    SizedBox(height: 8),
                    Text('Clique em “Tenho interesse” em um anúncio para iniciar uma conversa.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF777777))),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            itemCount: conversas.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, indice) {
              final documento = conversas[indice];
              final dados = documento.data();
              final outroUid = _uidDaOutraPessoa(dados, meuUid);
              final nomeSalvo = meuUid == (dados['compradorId'] ?? '')
                  ? (dados['nomeVendedor'] ?? '').toString()
                  : (dados['nomeComprador'] ?? '').toString();
              final tituloAnuncio = (dados['tituloAnuncio'] ?? 'Anúncio').toString();
              final ultimaMensagem = (dados['ultimaMensagem'] ?? '').toString();
              final naoLidas = _naoLidas(dados, meuUid);

              return Dismissible(
                key: ValueKey(documento.id),
                direction: DismissDirection.endToStart,
                confirmDismiss: (_) async {
                  await _confirmarExclusao(context, chatService, documento.id);
                  return false;
                },
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 24),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(Icons.delete, color: Colors.white),
                ),
                child: Card(
                  color: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: AvatarUsuario(uid: outroUid),
                    title: FutureBuilder<String>(
                      future: nomeSalvo.isNotEmpty
                          ? Future.value(nomeSalvo)
                          : chatService.nomeDoUsuario(outroUid),
                      builder: (context, nomeSnapshot) {
                        final nome = nomeSnapshot.data ??
                            (nomeSalvo.isEmpty ? 'Usuário' : nomeSalvo);
                        return Text(
                          nome,
                          style: TextStyle(
                            fontWeight: naoLidas > 0
                                ? FontWeight.bold
                                : FontWeight.w600,
                          ),
                        );
                      },
                    ),
                    subtitle: Text(
                      ultimaMensagem.isEmpty ? tituloAnuncio : '$tituloAnuncio\n$ultimaMensagem',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (naoLidas > 0)
                          CircleAvatar(
                            radius: 13,
                            backgroundColor: const Color(0xFF673AB7),
                            child: Text(
                              naoLidas > 99 ? '99+' : '$naoLidas',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        PopupMenuButton<String>(
                          tooltip: 'Opções da conversa',
                          onSelected: (opcao) async {
                            if (opcao == 'excluir') {
                              _confirmarExclusao(
                                context,
                                chatService,
                                documento.id,
                              );
                            } else if (opcao == 'denunciar') {
                              final enviado = await mostrarDialogoDenuncia(
                                context,
                                tipo: 'usuario',
                                alvoId: outroUid,
                                denunciadoId: outroUid,
                              );
                              if (enviado && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Denúncia enviada. Obrigado por avisar.',
                                    ),
                                  ),
                                );
                              }
                            } else if (opcao == 'bloquear') {
                              await _confirmarBloqueio(
                                context,
                                chatService,
                                outroUid,
                              );
                            }
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem<String>(
                              value: 'excluir',
                              child: Row(
                                children: [
                                  Icon(Icons.delete_outline, color: Colors.red),
                                  SizedBox(width: 8),
                                  Text('Excluir para mim'),
                                ],
                              ),
                            ),
                            PopupMenuItem<String>(
                              value: 'denunciar',
                              child: Row(
                                children: [
                                  Icon(Icons.flag_outlined, color: Colors.red),
                                  SizedBox(width: 8),
                                  Text('Denunciar usuário'),
                                ],
                              ),
                            ),
                            PopupMenuItem<String>(
                              value: 'bloquear',
                              child: Row(
                                children: [
                                  Icon(Icons.block, color: Colors.red),
                                  SizedBox(width: 8),
                                  Text('Bloquear usuário'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ConversaScreen(
                            conversaId: documento.id,
                            tituloAnuncio: tituloAnuncio,
                            outroUsuarioId: outroUid,
                            nomeOutraPessoa: nomeSalvo,
                          ),
                        ),
                      );
                    },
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
