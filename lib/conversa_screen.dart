import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'avatar_usuario.dart';
import 'chat_service.dart';

class ConversaScreen extends StatefulWidget {
  final String conversaId;
  final String tituloAnuncio;
  final String outroUsuarioId;
  final String nomeOutraPessoa;

  const ConversaScreen({
    super.key,
    required this.conversaId,
    required this.tituloAnuncio,
    this.outroUsuarioId = '',
    this.nomeOutraPessoa = '',
  });

  @override
  State<ConversaScreen> createState() => _ConversaScreenState();
}

class _ConversaScreenState extends State<ConversaScreen> {
  final ChatService chatService = ChatService();
  final TextEditingController mensagemController = TextEditingController();
  bool enviando = false;
  bool excluindoMensagem = false;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _mensagensSubscription;

  @override
  void initState() {
    super.initState();
    _marcarComoLida();
    _escutarMensagensParaMarcarLidas();
  }

  Future<void> _marcarComoLida() async {
    try {
      await chatService.marcarComoLida(widget.conversaId);
    } catch (_) {}
  }

  // Além de marcar ao abrir, marca de novo quando chega uma mensagem
  // nova da outra pessoa com esta tela aberta. Sem isso, o contador
  // sobe ao receber e continua como não lida ao sair da conversa,
  // mesmo com a mensagem já vista.
  void _escutarMensagensParaMarcarLidas() {
    final usuarioId = FirebaseAuth.instance.currentUser?.uid;
    if (usuarioId == null) return;

    _mensagensSubscription = chatService
        .mensagens(widget.conversaId)
        .listen((snapshot) {
      if (snapshot.docs.isEmpty) return;
      final ultima = snapshot.docs.first.data();
      if (ultima['remetenteId'] != null &&
          ultima['remetenteId'] != usuarioId) {
        _marcarComoLida();
      }
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _mensagensSubscription?.cancel();
    mensagemController.dispose();
    super.dispose();
  }

  Future<void> enviar() async {
    final texto = mensagemController.text.trim();
    if (texto.isEmpty || enviando) return;

    setState(() => enviando = true);
    mensagemController.clear();

    try {
      await chatService.enviarMensagem(
        conversaId: widget.conversaId,
        texto: texto,
      );
    } catch (erro) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível enviar: $erro')),
        );
      }
    } finally {
      if (mounted) setState(() => enviando = false);
    }
  }

  Future<void> _confirmarExclusaoMensagem(String mensagemId) async {
    if (excluindoMensagem) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir mensagem?'),
        content: const Text(
          'Esta mensagem será excluída para você e para a outra pessoa. '
          'Essa ação não pode ser desfeita.',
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

    if (confirmar != true || !mounted) return;

    setState(() => excluindoMensagem = true);
    try {
      await chatService.excluirMensagem(
        conversaId: widget.conversaId,
        mensagemId: mensagemId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mensagem excluída.')),
      );
    } catch (erro) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível excluir: $erro'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => excluindoMensagem = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final usuarioId = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F8F8),
      appBar: AppBar(
        title: Row(
          children: [
            AvatarUsuario(uid: widget.outroUsuarioId, radius: 16),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.nomeOutraPessoa.isEmpty
                        ? widget.tituloAnuncio
                        : widget.nomeOutraPessoa,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (widget.nomeOutraPessoa.isNotEmpty)
                    Text(
                      widget.tituloAnuncio,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF777777),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFFF8F8F8),
        foregroundColor: const Color(0xFF673AB7),
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: chatService.mensagens(widget.conversaId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text('Não foi possível carregar as mensagens.'));
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final documentos = snapshot.data?.docs ?? [];
                if (documentos.isEmpty) {
                  return const Center(
                    child: Text(
                      'Nenhuma mensagem ainda.\nEnvie uma mensagem para iniciar a conversa.',
                      textAlign: TextAlign.center,
                    ),
                  );
                }

                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: documentos.length,
                  itemBuilder: (context, indice) {
                    final dados = documentos[indice].data();
                    final minha = dados['remetenteId'] == usuarioId;
                    final texto = (dados['texto'] ?? '').toString();

                    return GestureDetector(
                      // Toque prolongado exclui a mensagem, mas só as
                      // enviadas pelo próprio usuário.
                      onLongPress: minha
                          ? () => _confirmarExclusaoMensagem(
                                documentos[indice].id,
                              )
                          : null,
                      child: Align(
                        alignment:
                            minha ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 310),
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color:
                                minha ? const Color(0xFF673AB7) : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            texto,
                            style: TextStyle(
                              color:
                                  minha ? Colors.white : const Color(0xFF333333),
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: mensagemController,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => enviar(),
                      decoration: InputDecoration(
                        hintText: 'Digite uma mensagem...',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: const Color(0xFF673AB7),
                    child: IconButton(
                      onPressed: enviando ? null : enviar,
                      icon: const Icon(Icons.send, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
