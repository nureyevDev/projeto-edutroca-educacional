import 'dart:async';
import 'package:flutter/services.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'avatar_usuario.dart';
import 'chat_service.dart';
import 'foto_ampliada.dart';
import 'denuncia_dialog.dart';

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

  Future<void> _confirmarBloqueio() async {
    if (widget.outroUsuarioId.isEmpty) return;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bloquear usuário?'),
        content: const Text(
          'A conversa será ocultada da sua lista e você não vai '
          'mais conseguir enviar mensagens para essa pessoa.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Bloquear'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await chatService.bloquearUsuario(widget.outroUsuarioId);
      if (!mounted) return;
      Navigator.pop(context);
      messenger.showSnackBar(
        const SnackBar(content: Text('Usuário bloqueado.')),
      );
    } catch (erro) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível bloquear: $erro'),
          backgroundColor: Colors.red,
        ),
      );
    }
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

  Future<void> enviarFoto() async {
    if (enviando) return;
    final foto = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 70,
    );
    if (foto == null) return;
    final bytes = await foto.readAsBytes();
    if (bytes.length > 600 * 1024) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Essa foto ficou muito grande. Tente outra imagem.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    setState(() => enviando = true);
    try {
      await chatService.enviarFoto(
        conversaId: widget.conversaId,
        fotoBase64: base64Encode(bytes),
      );
    } catch (erro) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível enviar a foto: $erro')),
        );
      }
    } finally {
      if (mounted) setState(() => enviando = false);
    }
  }

  Future<void> _copiarMensagem(String texto) async {
    if (texto.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: texto));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Mensagem copiada.')),
    );
  }

  Future<void> _opcoesMensagem({
    required String mensagemId,
    required String texto,
    required bool minha,
  }) async {
    final opcao = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.copy),
                title: const Text('Copiar mensagem'),
                onTap: () => Navigator.pop(sheetContext, 'copiar'),
              ),
              if (minha)
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                  ),
                  title: const Text(
                    'Excluir mensagem',
                    style: TextStyle(color: Colors.red),
                  ),
                  onTap: () => Navigator.pop(sheetContext, 'excluir'),
                ),
            ],
          ),
        );
      },
    );
    if (opcao == 'copiar') {
      await _copiarMensagem(texto);
    } else if (opcao == 'excluir') {
      await _confirmarExclusaoMensagem(mensagemId);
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

  Widget _conteudoMensagem(
    Map<String, dynamic> dados,
    bool minha,
    String texto,
  ) {
    if (dados['tipo'] == 'foto') {
      final fotoBase64 = (dados['fotoBase64'] ?? '').toString();
      if (fotoBase64.isEmpty) return const Text('Foto');
      Uint8List? bytes;
      try {
        bytes = base64Decode(fotoBase64);
      } on FormatException {
        bytes = null;
      }
      if (bytes == null) return const Text('Foto');
      return GestureDetector(
        onTap: () => mostrarFotoAmpliada(context, bytes!),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            bytes,
            width: 220,
            fit: BoxFit.cover,
          ),
        ),
      );
    }
    return Text(
      texto,
      style: TextStyle(
        color: minha ? Colors.white : const Color(0xFF333333),
        fontSize: 15,
      ),
    );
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
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Denunciar ou bloquear',
            onSelected: (opcao) async {
              if (opcao == 'denunciar') {
                final enviado = await mostrarDialogoDenuncia(
                  context,
                  tipo: 'usuario',
                  alvoId: widget.outroUsuarioId,
                  denunciadoId: widget.outroUsuarioId,
                );
                if (enviado && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Denúncia enviada. Obrigado por avisar.'),
                    ),
                  );
                }
              } else if (opcao == 'bloquear') {
                await _confirmarBloqueio();
              }
            },
            itemBuilder: (context) => const [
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
                      // Toque prolongado abre as opções: copiar (qualquer
                      // mensagem de texto) e excluir (só as enviadas por
                      // você). Foto só exclui, não copia.
                      onLongPress: dados['tipo'] == 'foto'
                          ? (minha
                              ? () => _confirmarExclusaoMensagem(
                                    documentos[indice].id,
                                  )
                              : null)
                          : () => _opcoesMensagem(
                                mensagemId: documentos[indice].id,
                                texto: texto,
                                minha: minha,
                              ),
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
                          child: _conteudoMensagem(dados, minha, texto),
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
                  IconButton(
                    tooltip: 'Enviar foto',
                    icon: const Icon(
                      Icons.photo_outlined,
                      color: Color(0xFF673AB7),
                    ),
                    onPressed: enviando ? null : enviarFoto,
                  ),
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
