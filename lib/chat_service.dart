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

  String get nomeUsuarioAtual {
    final usuario = usuarioAtual;
    final nome = usuario.displayName?.trim();
    if (nome != null && nome.isNotEmpty) return nome;
    return usuario.email ?? 'Usuário';
  }

  Future<String> nomeDoUsuario(String uid, {String fallback = 'Usuário'}) async {
    var documento = await firestore.collection('perfis').doc(uid).get();
    var dados = documento.data();
    if (dados == null || (dados['nomeCompleto'] ?? '').toString().trim().isEmpty) {
      try {
        documento = await firestore.collection('usuarios').doc(uid).get();
        dados = documento.data();
      } catch (_) {}
    }
    if (dados == null) return fallback;
    final nome = (dados['nomeCompleto'] ?? '').toString().trim();
    if (nome.isNotEmpty) return nome;
    final nomeSeparado = '${dados['nome'] ?? ''} ${dados['sobrenome'] ?? ''}'.trim();
    if (nomeSeparado.isNotEmpty) return nomeSeparado;
    final email = (dados['email'] ?? '').toString().trim();
    if (email.isNotEmpty) return email;
    return fallback;
  }

  Future<String> _nomeSalvo(String uid, String fallback) {
    return nomeDoUsuario(uid, fallback: fallback);
  }

  Stream<Set<String>> usuariosBloqueados() {
    return firestore
        .collection('usuarios')
        .doc(usuarioAtual.uid)
        .collection('bloqueados')
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => doc.id).toSet());
  }

  Future<bool> usuarioBloqueado(String uid) async {
    if (uid.isEmpty) return false;
    final doc = await firestore
        .collection('usuarios')
        .doc(usuarioAtual.uid)
        .collection('bloqueados')
        .doc(uid)
        .get();
    return doc.exists;
  }

  Future<void> denunciar({
    required String tipo,
    required String alvoId,
    String denunciadoId = '',
    String anuncioId = '',
    required String motivo,
    String detalhes = '',
  }) async {
    final denuncianteId = usuarioAtual.uid;
    if (alvoId.isEmpty || motivo.isEmpty) {
      throw Exception('Dados da denúncia incompletos.');
    }
    await firestore.collection('denuncias').add({
      'tipo': tipo,
      'alvoId': alvoId,
      'denunciadoId': denunciadoId,
      'anuncioId': anuncioId,
      'denuncianteId': denuncianteId,
      'motivo': motivo,
      'detalhes': detalhes,
      'status': 'pendente',
      'criadoEm': FieldValue.serverTimestamp(),
    });
  }

  /// Bloqueia um usuário: os anúncios dele somem das ofertas,
  /// as conversas com ele são ocultadas e não dá mais para
  /// iniciar conversa nem enviar mensagem para ele.
  Future<void> bloquearUsuario(String outroUid) async {
    final meuUid = usuarioAtual.uid;
    if (outroUid.isEmpty || outroUid == meuUid) {
      throw Exception('Não é possível bloquear este usuário.');
    }

    final lote = firestore.batch();
    lote.set(
      firestore
          .collection('usuarios')
          .doc(meuUid)
          .collection('bloqueados')
          .doc(outroUid),
      {
        'bloqueadoUid': outroUid,
        'criadoEm': FieldValue.serverTimestamp(),
      },
    );

    final conversas = await firestore
        .collection('conversas')
        .where('participantes', arrayContains: meuUid)
        .get();
    for (final doc in conversas.docs) {
      final participantes =
          List<String>.from(doc.data()['participantes'] ?? []);
      if (!participantes.contains(outroUid)) continue;
      lote.update(doc.reference, {
        'ocultadaEmPor.$meuUid': FieldValue.serverTimestamp(),
        'naoLidasPor.$meuUid': 0,
      });
    }
    await lote.commit();
  }

  Future<void> desbloquearUsuario(String outroUid) async {
    await firestore
        .collection('usuarios')
        .doc(usuarioAtual.uid)
        .collection('bloqueados')
        .doc(outroUid)
        .delete();
  }

  Future<String> criarOuAbrirConversa({
    required String anuncioId,
    required String tituloAnuncio,
    required String vendedorId,
    String vendedorNome = 'Vendedor',
  }) async {
    final compradorId = usuarioAtual.uid;

    if (vendedorId.isEmpty || vendedorId == 'vendedor_demo') {
      throw Exception('Este anúncio ainda não possui um vendedor real cadastrado.');
    }
    if (compradorId == vendedorId) {
      throw Exception('Você não pode iniciar uma conversa com o próprio anúncio.');
    }
    if (await usuarioBloqueado(vendedorId)) {
      throw Exception('Você bloqueou este usuário.');
    }

    final participantes = [compradorId, vendedorId]..sort();
    final nomeComprador = await _nomeSalvo(compradorId, nomeUsuarioAtual);
    final nomeVendedorSalvo = await _nomeSalvo(vendedorId, vendedorNome);
    final conversaId = '${anuncioId}_${participantes[0]}_${participantes[1]}';
    final referencia = firestore.collection('conversas').doc(conversaId);
    final documento = await referencia.get();

    if (documento.exists) {
      // Se o comprador tinha excluído a conversa só para ele,
      // abrir de novo pelo anúncio traz a conversa de volta.
      final ocultadaEmPor = documento.data()?['ocultadaEmPor'];
      if (ocultadaEmPor is Map && ocultadaEmPor.containsKey(compradorId)) {
        await referencia.update({
          'ocultadaEmPor.$compradorId': FieldValue.delete(),
        });
      }
    } else {
      await referencia.set({
        'anuncioId': anuncioId,
        'tituloAnuncio': tituloAnuncio,
        'compradorId': compradorId,
        'vendedorId': vendedorId,
        'nomeComprador': nomeComprador,
        'nomeVendedor': nomeVendedorSalvo.trim().isEmpty ? 'Vendedor' : nomeVendedorSalvo,
        'participantes': participantes,
        'ultimaMensagem': '',
        'ultimaMensagemEm': FieldValue.serverTimestamp(),
        'criadoEm': FieldValue.serverTimestamp(),
        'atualizadoEm': FieldValue.serverTimestamp(),
        'naoLidasPor': {compradorId: 0, vendedorId: 0},
      });
    }

    return conversaId;
  }

  Future<void> criarNotificacao({
    required String destinatarioId,
    required String tipo,
    required String titulo,
    required String texto,
    String referenciaId = '',
  }) async {
    if (destinatarioId.isEmpty || destinatarioId == usuarioAtual.uid) {
      return;
    }
    try {
      await firestore
          .collection('usuarios')
          .doc(destinatarioId)
          .collection('notificacoes')
          .add({
        'remetenteId': usuarioAtual.uid,
        'tipo': tipo,
        'titulo': titulo,
        'texto': texto,
        'referenciaId': referenciaId,
        'lida': false,
        'criadoEm': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> minhasNotificacoes() {
    return firestore
        .collection('usuarios')
        .doc(usuarioAtual.uid)
        .collection('notificacoes')
        .orderBy('criadoEm', descending: true)
        .limit(50)
        .snapshots();
  }

  Stream<int> totalNotificacoesNaoLidas() {
    return minhasNotificacoes().map((snapshot) {
      return snapshot.docs
          .where((doc) => doc.data()['lida'] != true)
          .length;
    });
  }

  Future<void> marcarNotificacaoComoLida(String notificacaoId) async {
    await firestore
        .collection('usuarios')
        .doc(usuarioAtual.uid)
        .collection('notificacoes')
        .doc(notificacaoId)
        .update({'lida': true});
  }

  Future<void> marcarTodasNotificacoesComoLidas() async {
    final snapshot = await firestore
        .collection('usuarios')
        .doc(usuarioAtual.uid)
        .collection('notificacoes')
        .where('lida', isEqualTo: false)
        .get();
    final lote = firestore.batch();
    for (final doc in snapshot.docs) {
      lote.update(doc.reference, {'lida': true});
    }
    await lote.commit();
  }

  // Avaliação do vendedor: uma por avaliador em cada anúncio.
  Future<void> avaliarVendedor({
    required String anuncioId,
    required String vendedorId,
    required int nota,
    String comentario = '',
  }) async {
    final avaliadorId = usuarioAtual.uid;
    if (vendedorId.isEmpty || vendedorId == avaliadorId) {
      throw Exception('Você não pode avaliar a si mesmo.');
    }
    if (nota < 1 || nota > 5) {
      throw Exception('A nota precisa ser de 1 a 5 estrelas.');
    }
    await firestore.collection('avaliacoes').doc('${anuncioId}_$avaliadorId').set({
      'anuncioId': anuncioId,
      'vendedorId': vendedorId,
      'avaliadorId': avaliadorId,
      'nota': nota,
      'comentario': comentario,
      'criadoEm': FieldValue.serverTimestamp(),
    });
  }

  Future<Map<String, dynamic>> avaliacaoDoVendedor(String vendedorId) async {
    final snapshot = await firestore
        .collection('avaliacoes')
        .where('vendedorId', isEqualTo: vendedorId)
        .get();
    if (snapshot.docs.isEmpty) return {'media': 0.0, 'total': 0};
    var soma = 0;
    for (final doc in snapshot.docs) {
      soma += (doc.data()['nota'] as num?)?.toInt() ?? 0;
    }
    return {
      'media': soma / snapshot.docs.length,
      'total': snapshot.docs.length,
    };
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> minhasConversas() {
    return firestore
        .collection('conversas')
        .where('participantes', arrayContains: usuarioAtual.uid)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> mensagens(String conversaId) {
    return firestore
        .collection('conversas')
        .doc(conversaId)
        .collection('mensagens')
        .orderBy('enviadaEm', descending: true)
        .snapshots();
  }

  // Conversa excluída só para mim fica oculta até chegar uma
  // mensagem nova depois do momento em que foi ocultada.
  bool conversaOcultaParaMim(Map<String, dynamic> dados) {
    final ocultadaEmPor = dados['ocultadaEmPor'];
    if (ocultadaEmPor is! Map) return false;
    final ocultadaEm = ocultadaEmPor[usuarioAtual.uid];
    if (ocultadaEm is! Timestamp) return false;
    final atualizadoEm = dados['atualizadoEm'];
    if (atualizadoEm is! Timestamp) return true;
    return !atualizadoEm.toDate().isAfter(ocultadaEm.toDate());
  }

  Stream<int> totalMensagensNaoLidas() {
    return minhasConversas().map((snapshot) {
      var total = 0;
      for (final documento in snapshot.docs) {
        final dados = documento.data();
        if (conversaOcultaParaMim(dados)) continue;
        final mapa = dados['naoLidasPor'];
        if (mapa is Map) {
          final valor = mapa[usuarioAtual.uid];
          if (valor is num) total += valor.toInt();
        }
      }
      return total;
    });
  }

  Future<void> marcarComoLida(String conversaId) async {
    await firestore.collection('conversas').doc(conversaId).update({
      'naoLidasPor.${usuarioAtual.uid}': 0,
    });
  }

  Future<void> enviarMensagem({
    required String conversaId,
    required String texto,
  }) async {
    final mensagem = texto.trim();
    if (mensagem.isEmpty) return;

    final usuarioId = usuarioAtual.uid;
    final conversa = firestore.collection('conversas').doc(conversaId);
    final documentoConversa = await conversa.get();

    if (!documentoConversa.exists) {
      throw Exception('Conversa não encontrada.');
    }

    final dados = documentoConversa.data()!;
    final participantes = List<String>.from(dados['participantes'] ?? []);
    if (!participantes.contains(usuarioId)) {
      throw Exception('Você não participa desta conversa.');
    }

    final destinatarioId = participantes.firstWhere(
      (id) => id != usuarioId,
      orElse: () => '',
    );
    if (destinatarioId.isNotEmpty &&
        await usuarioBloqueado(destinatarioId)) {
      throw Exception('Você bloqueou este usuário.');
    }

    // Mensagem e atualização da conversa vão no mesmo lote: ou grava
    // tudo, ou não grava nada. Assim a mensagem nunca fica salva sem
    // incrementar o contador de não lidas do destinatário.
    final novaMensagem = conversa.collection('mensagens').doc();
    final lote = firestore.batch();
    lote.set(novaMensagem, {
      'remetenteId': usuarioId,
      'texto': mensagem,
      'enviadaEm': FieldValue.serverTimestamp(),
    });
    lote.update(conversa, {
      'ultimaMensagem': mensagem,
      'ultimaMensagemEm': FieldValue.serverTimestamp(),
      'atualizadoEm': FieldValue.serverTimestamp(),
      if (destinatarioId.isNotEmpty) 'naoLidasPor.$destinatarioId': FieldValue.increment(1),
    });
    await lote.commit();

    if (destinatarioId.isNotEmpty) {
      await criarNotificacao(
        destinatarioId: destinatarioId,
        tipo: 'mensagem',
        titulo: 'Nova mensagem',
        texto: '$nomeUsuarioAtual: $mensagem',
        referenciaId: conversaId,
      );
    }
  }

  // Foto no chat: a mensagem guarda a foto em base64 e o texto
  // fica com 'Foto' para o resumo da conversa.
  Future<void> enviarFoto({
    required String conversaId,
    required String fotoBase64,
  }) async {
    final usuarioId = usuarioAtual.uid;
    final conversa = firestore.collection('conversas').doc(conversaId);
    final documentoConversa = await conversa.get();
    if (!documentoConversa.exists) {
      throw Exception('Conversa não encontrada.');
    }
    final dados = documentoConversa.data()!;
    final participantes = List<String>.from(dados['participantes'] ?? []);
    if (!participantes.contains(usuarioId)) {
      throw Exception('Você não participa desta conversa.');
    }
    final destinatarioId = participantes.firstWhere(
      (id) => id != usuarioId,
      orElse: () => '',
    );
    if (destinatarioId.isNotEmpty &&
        await usuarioBloqueado(destinatarioId)) {
      throw Exception('Você bloqueou este usuário.');
    }

    final novaMensagem = conversa.collection('mensagens').doc();
    final lote = firestore.batch();
    lote.set(novaMensagem, {
      'remetenteId': usuarioId,
      'texto': 'Foto',
      'tipo': 'foto',
      'fotoBase64': fotoBase64,
      'enviadaEm': FieldValue.serverTimestamp(),
    });
    lote.update(conversa, {
      'ultimaMensagem': 'Foto',
      'ultimaMensagemEm': FieldValue.serverTimestamp(),
      'atualizadoEm': FieldValue.serverTimestamp(),
      if (destinatarioId.isNotEmpty) 'naoLidasPor.$destinatarioId': FieldValue.increment(1),
    });
    await lote.commit();

    if (destinatarioId.isNotEmpty) {
      await criarNotificacao(
        destinatarioId: destinatarioId,
        tipo: 'mensagem',
        titulo: 'Nova mensagem',
        texto: '$nomeUsuarioAtual enviou uma foto.',
        referenciaId: conversaId,
      );
    }
  }

  Future<void> excluirMensagem({
    required String conversaId,
    required String mensagemId,
  }) async {
    final usuarioId = usuarioAtual.uid;
    final conversa = firestore.collection('conversas').doc(conversaId);
    final documentoConversa = await conversa.get();

    if (!documentoConversa.exists) {
      throw Exception('Conversa não encontrada.');
    }

    final dadosConversa = documentoConversa.data()!;
    final participantes =
        List<String>.from(dadosConversa['participantes'] ?? []);
    if (!participantes.contains(usuarioId)) {
      throw Exception('Você não participa desta conversa.');
    }

    final mensagem = conversa.collection('mensagens').doc(mensagemId);
    final documentoMensagem = await mensagem.get();
    if (!documentoMensagem.exists) return;

    final dadosMensagem = documentoMensagem.data()!;
    if (dadosMensagem['remetenteId'] != usuarioId) {
      throw Exception('Você só pode excluir as suas próprias mensagens.');
    }

    // Se a mensagem excluída for a última da conversa, o resumo exibido no
    // histórico (ultimaMensagem) precisa voltar para a mensagem anterior.
    final ultimasMensagens = await conversa
        .collection('mensagens')
        .orderBy('enviadaEm', descending: true)
        .limit(2)
        .get();

    final lote = firestore.batch();
    lote.delete(mensagem);

    if (ultimasMensagens.docs.isNotEmpty &&
        ultimasMensagens.docs.first.id == mensagemId) {
      if (ultimasMensagens.docs.length > 1) {
        final anterior = ultimasMensagens.docs[1].data();
        lote.update(conversa, {
          'ultimaMensagem': (anterior['texto'] ?? '').toString(),
          'ultimaMensagemEm':
              anterior['enviadaEm'] ?? FieldValue.serverTimestamp(),
          'atualizadoEm': FieldValue.serverTimestamp(),
        });
      } else {
        lote.update(conversa, {
          'ultimaMensagem': '',
          'ultimaMensagemEm': FieldValue.serverTimestamp(),
          'atualizadoEm': FieldValue.serverTimestamp(),
        });
      }
    }

    await lote.commit();
  }

  // Exclui a conversa só para o usuário atual: ela some da lista
  // dele, mas continua existindo para a outra pessoa, com todo o
  // histórico. Se chegar uma mensagem nova, ela volta a aparecer.
  Future<void> excluirConversaParaMim(String conversaId) async {
    final conversa = firestore.collection('conversas').doc(conversaId);
    final documento = await conversa.get();
    if (!documento.exists) return;

    final dados = documento.data()!;
    final participantes = List<String>.from(dados['participantes'] ?? []);
    if (!participantes.contains(usuarioAtual.uid)) {
      throw Exception('Você não participa desta conversa.');
    }

    await conversa.update({
      'ocultadaEmPor.${usuarioAtual.uid}': FieldValue.serverTimestamp(),
      'naoLidasPor.${usuarioAtual.uid}': 0,
    });
  }
}
