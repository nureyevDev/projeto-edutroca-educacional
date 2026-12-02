import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChatService {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;
  final FirebaseAuth auth = FirebaseAuth.instance;

  User get usuarioAtual {
    final usuario = auth.currentUser;

    if (usuario == null) {
      throw Exception('Usuário não autenticado.');
    }

    return usuario;
  }

  Future<String> criarOuAbrirConversa({
    required String anuncioId,
    required String tituloAnuncio,
    required String vendedorId,
  }) async {
    final compradorId = usuarioAtual.uid;

    if (vendedorId.isEmpty || vendedorId == 'vendedor_demo') {
      throw Exception(
        'Este anúncio ainda não possui um vendedor real cadastrado.',
      );
    }

    if (compradorId == vendedorId) {
      throw Exception(
        'Você não pode iniciar uma conversa com o próprio anúncio.',
      );
    }

    final participantes = [compradorId, vendedorId]..sort();

    final conversaId =
        '${anuncioId}_${participantes[0]}_${participantes[1]}';

    final referencia = firestore
        .collection('conversas')
        .doc(conversaId);

    final documento = await referencia.get();

    if (!documento.exists) {
      await referencia.set({
        'anuncioId': anuncioId,
        'tituloAnuncio': tituloAnuncio,
        'compradorId': compradorId,
        'vendedorId': vendedorId,
        'participantes': participantes,
        'ultimaMensagem': '',
        'ultimaMensagemEm': FieldValue.serverTimestamp(),
        'criadoEm': FieldValue.serverTimestamp(),
        'atualizadoEm': FieldValue.serverTimestamp(),
      });
    }

    return conversaId;
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> minhasConversas() {
    return firestore
        .collection('conversas')
        .where(
          'participantes',
          arrayContains: usuarioAtual.uid,
        )
        .orderBy(
          'atualizadoEm',
          descending: true,
        )
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> mensagens(
    String conversaId,
  ) {
    return firestore
        .collection('conversas')
        .doc(conversaId)
        .collection('mensagens')
        .orderBy(
          'enviadaEm',
          descending: true,
        )
        .snapshots();
  }

  Future<void> enviarMensagem({
    required String conversaId,
    required String texto,
  }) async {
    final mensagem = texto.trim();

    if (mensagem.isEmpty) {
      return;
    }

    final usuarioId = usuarioAtual.uid;

    final conversa = firestore
        .collection('conversas')
        .doc(conversaId);

    final documentoConversa = await conversa.get();

    if (!documentoConversa.exists) {
      throw Exception('Conversa não encontrada.');
    }

    final dados = documentoConversa.data()!;

    final participantes =
        List<String>.from(dados['participantes'] ?? []);

    if (!participantes.contains(usuarioId)) {
      throw Exception(
        'Você não participa desta conversa.',
      );
    }

    await conversa.collection('mensagens').add({
      'remetenteId': usuarioId,
      'texto': mensagem,
      'enviadaEm': FieldValue.serverTimestamp(),
    });

    await conversa.update({
      'ultimaMensagem': mensagem,
      'ultimaMensagemEm': FieldValue.serverTimestamp(),
      'atualizadoEm': FieldValue.serverTimestamp(),
    });
  }
}