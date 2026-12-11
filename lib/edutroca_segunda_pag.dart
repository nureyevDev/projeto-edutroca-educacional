import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'avatar_usuario.dart';
import 'bloqueados_screen.dart';
import 'historico_screen.dart';
import 'cadastro_anuncio.dart';
import 'campi.dart';
import 'chat_service.dart';
import 'conversa_screen.dart';
import 'denuncia_dialog.dart';
import 'foto_ampliada.dart';
import 'notificacoes_screen.dart';
import 'perfil_vendedor_screen.dart';
import 'package:share_plus/share_plus.dart';
import 'mensagens_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int itemSelecionado = 0;
  String categoriaSelecionada = 'Todos';
  String pesquisa = '';
  final Set<String> favoritos = {};
  final Set<String> usuariosBloqueados = {};
  // Campus do anunciante lido do perfil dele, para os anúncios
  // antigos (que nasceram com 'Meu campus') mostrarem o campus
  // certo sem precisar republicar. A chave é o vendedorId.
  final Map<String, String> campusPorVendedor = {};
  bool notificacoesAtivas = true;
  bool somenteMeuCampus = false;
  String? campusPerfil;
  String tipoFiltro = 'Todos';
  String ordenacao = 'recentes';
  late final Stream<int> _notificacoesNaoLidasStream =
      ChatService().totalNotificacoesNaoLidas();
  bool carregandoAnuncios = true;
  String? erroAnuncios;

  String nomeUsuario = 'Estudante';
  String emailUsuario = 'estudante@ifpi.edu.br';
  String campusUsuario = 'Meu campus';
  Uint8List? fotoPerfilBytes;

  List<Anuncio> anuncios = [];
  int _limiteAnuncios = 20;
  final Map<String, Future<Map<String, dynamic>>> _avaliacaoPorVendedor = {};
  // Stream do badge criada uma única vez. Antes, _iconeMensagensComBadge()
  // criava uma stream nova a cada rebuild (e era chamado duas vezes,
  // para o ícone normal e o selecionado), o que fazia o badge piscar
  // e gerava leituras repetidas no Firestore.
  late final Stream<int> _mensagensNaoLidasStream =
      ChatService().totalMensagensNaoLidas();
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _anunciosSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _favoritosSubscription;
  StreamSubscription<Set<String>>? _bloqueadosSubscription;

  @override
  void initState() {
    super.initState();
    _carregarUsuario();
    _escutarAnuncios();
    _escutarFavoritos();
    _escutarBloqueados();
  }

  void _escutarBloqueados() {
    _bloqueadosSubscription = ChatService()
        .usuariosBloqueados()
        .listen((bloqueados) {
      if (!mounted) return;
      setState(() {
        usuariosBloqueados
          ..clear()
          ..addAll(bloqueados);
      });
    }, onError: (_) {});
  }

  Future<void> _carregarUsuario() async {
    final usuario = FirebaseAuth.instance.currentUser;
    if (usuario == null) return;

    nomeUsuario = usuario.displayName?.trim().isNotEmpty == true
        ? usuario.displayName!.trim()
        : 'Estudante';
    emailUsuario = usuario.email ?? 'E-mail não informado';

    try {
      final documento = await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(usuario.uid)
          .get();
      final dados = documento.data();
      if (dados != null) {
        nomeUsuario = (dados['nomeCompleto'] ?? nomeUsuario).toString();
        emailUsuario = (dados['email'] ?? emailUsuario).toString();
        campusUsuario = (dados['endereco'] ?? campusUsuario).toString();
        final campusSalvo = (dados['campus'] ?? '').toString().trim();
        if (campusSalvo.isNotEmpty) {
          campusPerfil = campusSalvo;
        } else if (campusUsuario.startsWith('Campus ')) {
          campusPerfil = campusUsuario.substring('Campus '.length);
        }
        if (dados['notificacoesAtivas'] is bool) {
          notificacoesAtivas = dados['notificacoesAtivas'] as bool;
        }

        final fotoPerfilBase64 =
            (dados['fotoPerfilBase64'] ?? '').toString();
        if (fotoPerfilBase64.isNotEmpty) {
          try {
            fotoPerfilBytes = base64Decode(fotoPerfilBase64);
          } on FormatException {
            fotoPerfilBytes = null;
          }
        }
      }
      if (mounted) setState(() {});
      _garantirPerfilPublico();
      if (dados?['viuTutorial'] != true) {
        _mostrarTutorial();
      }
    } catch (_) {}
  }

  // Tutorial na primeira abertura: explica o básico uma única vez.
  Future<void> _mostrarTutorial() async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bem-vindo ao EduTroca!'),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '1. Procure o material',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                'Use a busca ou o botão Filtros para achar por campus, '
                'tipo e categoria.',
              ),
              SizedBox(height: 12),
              Text(
                '2. Negocie no chat',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                'Toque em "Tenho interesse" no anúncio para conversar '
                'com o vendedor.',
              ),
              SizedBox(height: 12),
              Text(
                '3. Anuncie o que não usa mais',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                'Toque em "Anunciar" para vender, trocar ou doar um '
                'material, com até 3 fotos.',
              ),
              SizedBox(height: 12),
              Text(
                '4. Negociação concluída?',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                'Avalie o vendedor — a nota dele aparece nos anúncios.',
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Começar'),
          ),
        ],
      ),
    );
    final usuario = FirebaseAuth.instance.currentUser;
    if (usuario == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(usuario.uid)
          .set({'viuTutorial': true}, SetOptions(merge: true));
    } catch (_) {}
  }

  // Cria o perfil público (perfis/{uid}) para quem já tinha conta
  // antes da separação público/privado, sem expor e-mail/endereço.
  Future<void> _garantirPerfilPublico() async {
    final usuario = FirebaseAuth.instance.currentUser;
    if (usuario == null) return;
    try {
      final ref = FirebaseFirestore.instance
          .collection('perfis')
          .doc(usuario.uid);
      final doc = await ref.get();
      if (doc.exists) return;
      final privado = await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(usuario.uid)
          .get();
      final dados = privado.data();
      if (dados == null) return;
      await ref.set({
        'nomeCompleto':
            (dados['nomeCompleto'] ?? nomeUsuario).toString(),
        'campus': (dados['campus'] ?? '').toString(),
        if ((dados['fotoPerfilBase64'] ?? '').toString().isNotEmpty)
          'fotoPerfilBase64': dados['fotoPerfilBase64'],
        'criadoEm': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  void _escutarFavoritos() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    _favoritosSubscription = FirebaseFirestore.instance
        .collection('usuarios')
        .doc(uid)
        .collection('favoritos')
        .snapshots()
        .listen((snapshot) {
      if (!mounted) return;
      setState(() {
        favoritos
          ..clear()
          ..addAll(snapshot.docs.map((documento) => documento.id));
      });
    });
  }

  Future<void> _alternarFavorito(Anuncio anuncio) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || anuncio.id.isEmpty) return;

    final referencia = FirebaseFirestore.instance
        .collection('usuarios')
        .doc(uid)
        .collection('favoritos')
        .doc(anuncio.id);

    try {
      final jaFavoritado = favoritos.contains(anuncio.id);
      if (jaFavoritado) {
        await referencia.delete();
      } else {
        await referencia.set({
          'anuncioId': anuncio.id,
          'salvoEm': FieldValue.serverTimestamp(),
        });
        if (anuncio.vendedorId.isNotEmpty) {
          await ChatService().criarNotificacao(
            destinatarioId: anuncio.vendedorId,
            tipo: 'favorito',
            titulo: 'Novo favorito',
            texto: 'Alguém favoritou seu anúncio "${anuncio.titulo}".',
            referenciaId: anuncio.id,
          );
        }
      }
    } catch (erro) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível atualizar o favorito: $erro'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _carregarMaisAnuncios() {
    _limiteAnuncios += 20;
    _anunciosSubscription?.cancel();
    _escutarAnuncios();
  }

  Future<Map<String, dynamic>> _avaliacaoDoVendedor(String vendedorId) {
    return _avaliacaoPorVendedor.putIfAbsent(
      vendedorId,
      () => ChatService().avaliacaoDoVendedor(vendedorId),
    );
  }

  void _escutarAnuncios() {
    _anunciosSubscription = FirebaseFirestore.instance
        .collection('anuncios')
        .orderBy('criadoEm', descending: true)
        .limit(_limiteAnuncios)
        .snapshots()
        .listen(
      (snapshot) {
        final lista = snapshot.docs.map(_anuncioDoFirestore).toList();

        lista.sort((a, b) => (b.criadoEm ?? DateTime.fromMillisecondsSinceEpoch(0)).compareTo(a.criadoEm ?? DateTime.fromMillisecondsSinceEpoch(0)));


        if (!mounted) return;
        setState(() {
          anuncios = lista;
          carregandoAnuncios = false;
          erroAnuncios = null;
        });
        _carregarCampiAnunciantes(lista);
      },
      onError: (erro) {
        if (!mounted) return;
        setState(() {
          carregandoAnuncios = false;
          erroAnuncios = erro.toString();
        });
      },
    );
  }

  // Campus que vale para exibir/filtrar o anúncio: primeiro o campus
  // do perfil do anunciante (sempre atualizado), depois o campus
  // gravado no anúncio, depois o local gravado.
  String campusEfetivo(Anuncio anuncio) {
    final doPerfil = campusPorVendedor[anuncio.vendedorId];
    if (doPerfil != null && doPerfil.isNotEmpty) return doPerfil;
    if (anuncio.campus.isNotEmpty) return anuncio.campus;
    final local = anuncio.local;
    if (local.startsWith('Campus ')) {
      return local.substring('Campus '.length);
    }
    return '';
  }

  String localExibido(Anuncio anuncio) {
    final campus = campusEfetivo(anuncio);
    return campus.isEmpty ? 'Meu campus' : 'Campus $campus';
  }

  Future<void> _carregarCampiAnunciantes(List<Anuncio> lista) async {
    var mudou = false;
    for (final anuncio in lista) {
      final vendedorId = anuncio.vendedorId;
      if (vendedorId.isEmpty ||
          campusPorVendedor.containsKey(vendedorId)) {
        continue;
      }
      try {
        final documento = await FirebaseFirestore.instance
            .collection('usuarios')
            .doc(vendedorId)
            .get();
        final dados = documento.data();
        if (dados == null) continue;
        var campus = (dados['campus'] ?? '').toString().trim();
        if (campus.isEmpty) {
          final endereco = (dados['endereco'] ?? '').toString().trim();
          if (endereco.startsWith('Campus ')) {
            campus = endereco.substring('Campus '.length);
          }
        }
        if (campus.isNotEmpty) {
          campusPorVendedor[vendedorId] = campus;
          mudou = true;
        }
      } catch (_) {}
    }
    if (mudou && mounted) setState(() {});
  }

  Anuncio _anuncioDoFirestore(
    QueryDocumentSnapshot<Map<String, dynamic>> documento,
  ) {
    final dados = documento.data();
    final categoria = (dados['categoria'] ?? 'Outros').toString();
    final criadoEm = dados['criadoEm'];

    Uint8List? fotoBytes;
    final List<Uint8List> fotosBytes = [];
    final List<String> fotosBase64Lista = [];
    final fotosBase64 = dados['fotosBase64'];
    if (fotosBase64 is List) {
      for (final item in fotosBase64) {
        try {
          fotosBytes.add(base64Decode(item.toString()));
          fotosBase64Lista.add(item.toString());
        } on FormatException {
          continue;
        }
      }
    }
    final fotoBase64 = (dados['fotoBase64'] ?? '').toString();
    if (fotoBase64.isNotEmpty) {
      try {
        fotoBytes = base64Decode(fotoBase64);
      } on FormatException {
        fotoBytes = null;
      }
    }
    if (fotosBytes.isEmpty && fotoBytes != null) {
      fotosBytes.add(fotoBytes);
    }
    if (fotosBase64Lista.isEmpty && fotoBase64.isNotEmpty) {
      fotosBase64Lista.add(fotoBase64);
    }

    DateTime dataCriacao;
    if (criadoEm is Timestamp) {
      dataCriacao = criadoEm.toDate();
    } else {
      dataCriacao = DateTime.fromMillisecondsSinceEpoch(0);
    }

    return Anuncio(
      id: documento.id,
      titulo: (dados['titulo'] ?? 'Material sem título').toString(),
      descricao: (dados['descricao'] ?? '').toString(),
      categoria: categoria,
      condicao: (dados['condicao'] ?? '').toString(),
      tipo: (dados['tipo'] ?? 'Doação').toString(),
      preco: (dados['preco'] ?? 'Doação').toString(),
      local: (dados['local'] ?? 'Meu campus').toString(),
      campus: (dados['campus'] ?? '').toString(),
      status: (dados['status'] ?? 'disponivel').toString(),
      icone: iconeDaCategoria(categoria),
      cor: corDaCategoria(categoria),
      imagemUrl: (dados['imagemUrl'] ?? '').toString(),
      fotoBytes: fotoBytes,
      fotosBytes: fotosBytes,
      fotosBase64: fotosBase64Lista,
      vendedorId: (dados['vendedorId'] ?? '').toString(),
      vendedorEmail: (dados['vendedorEmail'] ?? '').toString(),
      criadoEm: dataCriacao,
    );
  }

  @override
  void dispose() {
    _anunciosSubscription?.cancel();
    _favoritosSubscription?.cancel();
    _bloqueadosSubscription?.cancel();
    super.dispose();
  }

  double _precoNumerico(Anuncio anuncio) {
    final texto = anuncio.preco
        .replaceAll('R\$', '')
        .replaceAll('.', '')
        .replaceAll(',', '.')
        .trim();
    return double.tryParse(texto) ?? 0;
  }

  List<Anuncio> get anunciosFiltrados {
    final termo = pesquisa.trim().toLowerCase();

    final filtrados = anuncios.where((anuncio) {
      final correspondeCategoria = categoriaSelecionada == 'Todos' ||
          anuncio.categoria == categoriaSelecionada;
      final correspondePesquisa = termo.isEmpty ||
          anuncio.titulo.toLowerCase().contains(termo) ||
          anuncio.descricao.toLowerCase().contains(termo) ||
          anuncio.categoria.toLowerCase().contains(termo);
      final correspondeCampus = !somenteMeuCampus ||
          campusPerfil == null ||
          campusEfetivo(anuncio) == campusPerfil;
      final correspondeTipo =
          tipoFiltro == 'Todos' || anuncio.tipo == tipoFiltro;
      return anuncio.status != 'concluido' &&
          !usuariosBloqueados.contains(anuncio.vendedorId) &&
          correspondeCategoria &&
          correspondePesquisa &&
          correspondeCampus &&
          correspondeTipo;
    }).toList();
    if (ordenacao == 'menor_preco') {
      filtrados.sort((a, b) => _precoNumerico(a).compareTo(_precoNumerico(b)));
    } else if (ordenacao == 'maior_preco') {
      filtrados.sort((a, b) => _precoNumerico(b).compareTo(_precoNumerico(a)));
    }
    return filtrados;
  }

  IconData iconeDaCategoria(String categoria) {
    switch (categoria) {
      case 'Livros':
        return Icons.menu_book;
      case 'Apostilas':
        return Icons.description_outlined;
      case 'Fardamentos':
        return Icons.checkroom_outlined;
      case 'Laboratório':
        return Icons.science_outlined;
      case 'Materiais escolares':
        return Icons.school_outlined;
      default:
        return Icons.inventory_2_outlined;
    }
  }

  Color corDaCategoria(String categoria) {
    switch (categoria) {
      case 'Livros':
        return const Color(0xFFEDE7F6);
      case 'Apostilas':
        return const Color(0xFFFFF3E0);
      case 'Fardamentos':
        return const Color(0xFFE3F2FD);
      case 'Laboratório':
        return const Color(0xFFE8F5E9);
      default:
        return const Color(0xFFF5F5F5);
    }
  }

  Future<void> abrirCadastro() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => const CadastroAnuncioScreen(),
      ),
    );
  }

  void abrirDadosPessoais() {
    final nomeController = TextEditingController(text: nomeUsuario);
    final emailController = TextEditingController(text: emailUsuario);

    // O valor salvo pode vir como "Campus Teresina Central";
    // na lista ele aparece só como "Teresina Central".
    final campusAtual = campusUsuario.startsWith('Campus ')
        ? campusUsuario.substring('Campus '.length)
        : campusUsuario;
    String? campusSelecionado =
        listaCampi.contains(campusAtual) ? campusAtual : null;

    Uint8List? fotoSelecionadaBytes = fotoPerfilBytes;
    String? fotoSelecionadaBase64;
    var fotoAlterada = false;
    var salvando = false;

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            Future<void> selecionarFotoPerfil() async {
              final foto = await ImagePicker().pickImage(
                source: ImageSource.gallery,
                maxWidth: 512,
                maxHeight: 512,
                imageQuality: 80,
              );
              if (foto == null) return;

              final bytes = await foto.readAsBytes();
              if (!dialogContext.mounted) return;

              final fotoBase64 = base64Encode(bytes);

              // Limite de 1 MB para o texto em base64, mantendo o
              // documento do perfil abaixo do limite do Firestore.
              if (fotoBase64.length > 1000000) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Essa foto ficou muito grande. Tente outra imagem.',
                    ),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }

              setDialogState(() {
                fotoSelecionadaBytes = bytes;
                fotoSelecionadaBase64 = fotoBase64;
                fotoAlterada = true;
              });
            }

            return AlertDialog(
              title: const Text('Dados pessoais'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: salvando ? null : selecionarFotoPerfil,
                      customBorder: const CircleBorder(),
                      child: CircleAvatar(
                        radius: 44,
                        backgroundColor: const Color(0xFFEDE7F6),
                        backgroundImage: fotoSelecionadaBytes == null
                            ? null
                            : MemoryImage(fotoSelecionadaBytes!),
                        child: fotoSelecionadaBytes == null
                            ? const Icon(
                                Icons.add_a_photo_outlined,
                                size: 34,
                                color: Color(0xFF673AB7),
                              )
                            : null,
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed:
                              salvando ? null : selecionarFotoPerfil,
                          icon: const Icon(Icons.photo_library_outlined),
                          label: Text(
                            fotoSelecionadaBytes == null
                                ? 'Inserir foto'
                                : 'Trocar foto',
                          ),
                        ),
                        if (fotoSelecionadaBytes != null)
                          TextButton.icon(
                            onPressed: salvando
                                ? null
                                : () {
                                    setDialogState(() {
                                      fotoSelecionadaBytes = null;
                                      fotoSelecionadaBase64 = null;
                                      fotoAlterada = true;
                                    });
                                  },
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Remover'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: nomeController,
                      decoration: const InputDecoration(
                        labelText: 'Nome',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: emailController,
                      readOnly: true,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'E-mail de login',
                        helperText:
                            'Para trocar o e-mail de login, use a '
                            'recuperação de conta.',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: campusSelecionado,
                      isExpanded: true,
                      menuMaxHeight: 320,
                      hint: const Text('Selecione seu campus'),
                      decoration: const InputDecoration(
                        labelText: 'Campus',
                        prefixIcon: Icon(Icons.school_outlined),
                      ),
                      items: listaCampi
                          .map(
                            (campus) => DropdownMenuItem<String>(
                              value: campus,
                              child: Text(campus),
                            ),
                          )
                          .toList(),
                      onChanged: salvando
                          ? null
                          : (valor) {
                              setDialogState(
                                () => campusSelecionado = valor,
                              );
                            },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: salvando
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: salvando
                      ? null
                      : () async {
                          if (nomeController.text.trim().isEmpty ||
                              emailController.text.trim().isEmpty) {
                            return;
                          }

                          if (campusSelecionado == null) {
                            ScaffoldMessenger.of(dialogContext)
                                .showSnackBar(
                              const SnackBar(
                                content: Text('Selecione seu campus.'),
                                backgroundColor: Colors.red,
                              ),
                            );
                            return;
                          }

                          final usuario =
                              FirebaseAuth.instance.currentUser;
                          final nome = nomeController.text.trim();
                          final email = emailController.text.trim();
                          final endereco = 'Campus $campusSelecionado';

                          setDialogState(() => salvando = true);

                          try {
                            if (usuario != null) {
                              await FirebaseFirestore.instance
                                  .collection('usuarios')
                                  .doc(usuario.uid)
                                  .set({
                                'nomeCompleto': nome,
                                'email': email,
                                'endereco': endereco,
                                'campus': campusSelecionado,
                                if (fotoAlterada)
                                  'fotoPerfilBase64':
                                      fotoSelecionadaBase64 ??
                                          FieldValue.delete(),
                                'atualizadoEm':
                                    FieldValue.serverTimestamp(),
                              }, SetOptions(merge: true));
                              await usuario.updateDisplayName(nome);
                              await FirebaseFirestore.instance
                                  .collection('perfis')
                                  .doc(usuario.uid)
                                  .set({
                                'nomeCompleto': nome,
                                'campus': campusSelecionado,
                                if (fotoAlterada)
                                  'fotoPerfilBase64':
                                      fotoSelecionadaBase64 ??
                                          FieldValue.delete(),
                                'atualizadoEm':
                                    FieldValue.serverTimestamp(),
                              }, SetOptions(merge: true));
                            }

                            if (!mounted) return;
                            setState(() {
                              nomeUsuario = nome;
                              emailUsuario = email;
                              campusUsuario = endereco;
                              if (fotoAlterada) {
                                fotoPerfilBytes = fotoSelecionadaBytes;
                              }
                            });
                            if (!dialogContext.mounted) return;
                            Navigator.pop(dialogContext);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Dados atualizados com sucesso.',
                                ),
                                backgroundColor: Color(0xFF4CAF50),
                              ),
                            );
                          } catch (erro) {
                            if (!dialogContext.mounted) return;
                            setDialogState(() => salvando = false);
                            ScaffoldMessenger.of(dialogContext)
                                .showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Erro ao salvar os dados: $erro',
                                ),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        },
                  child: Text(salvando ? 'Salvando...' : 'Salvar'),
                ),
              ],
            );
          },
        );
      },
    );
  }
  List<Anuncio> get meusAnuncios {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return [];
    return anuncios.where((anuncio) => anuncio.vendedorId == uid).toList();
  }

  void abrirMeusAnuncios() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (modalContext) {
        return SizedBox(
          height: MediaQuery.of(context).size.height * 0.85,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Meus anúncios',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: meusAnuncios.isEmpty
                      ? const Center(
                          child: Text('Você ainda não publicou anúncios.'),
                        )
                      : ListView.builder(
                          itemCount: meusAnuncios.length,
                          itemBuilder: (context, indice) {
                            final anuncio = meusAnuncios[indice];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                leading: _imagemAnuncio(anuncio),
                                title: Text(anuncio.titulo),
                                subtitle: Text(
                                  '${anuncio.tipo} • ${anuncio.preco} • ${rotuloStatus(anuncio.status)}',
                                ),
                                trailing: PopupMenuButton<String>(
                                  onSelected: (opcao) {
                                    if (opcao == 'editar') {
                                      Navigator.pop(modalContext);
                                      editarAnuncio(anuncio);
                                    } else if (opcao == 'excluir') {
                                      excluirAnuncio(anuncio);
                                    }
                                  },
                                  itemBuilder: (context) => const [
                                    PopupMenuItem(
                                      value: 'editar',
                                      child: Text('Editar'),
                                    ),
                                    PopupMenuItem(
                                      value: 'excluir',
                                      child: Text('Excluir'),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> excluirAnuncio(Anuncio anuncio) async {
    if (anuncio.id.isEmpty) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir anúncio?'),
        content: Text(
          'O anúncio "${anuncio.titulo}" será excluído e não '
          'aparecerá mais para outros estudantes.',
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
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;

    try {
      await FirebaseFirestore.instance
          .collection('anuncios')
          .doc(anuncio.id)
          .delete();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Anúncio excluído.')),
      );
      setState(() {});
    } catch (erro) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao excluir o anúncio: $erro'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String rotuloStatus(String status) {
    return switch (status) {
      'reservado' => 'Reservado',
      'concluido' => 'Concluído',
      _ => 'Disponível',
    };
  }

  void editarAnuncio(Anuncio anuncio) {
    final tituloController = TextEditingController(text: anuncio.titulo);
    final descricaoController =
        TextEditingController(text: anuncio.descricao);
    final precoController = TextEditingController(text: anuncio.preco);
    var tipoSelecionado =
        ['Venda', 'Troca', 'Doação'].contains(anuncio.tipo)
            ? anuncio.tipo
            : 'Venda';
    var categoriaSelecionada = anuncio.categoria;
    var condicaoSelecionada =
        anuncio.condicao.isEmpty ? 'Bom' : anuncio.condicao;

    final List<Uint8List> fotosBytesSelecionadas =
        List<Uint8List>.from(anuncio.fotosBytes);
    final List<String?> fotosBase64Selecionadas =
        List<String?>.from(anuncio.fotosBase64);
    var fotoAlterada = false;
    var salvando = false;
    var statusSelecionado = anuncio.status;

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            Future<void> selecionarFoto() async {
              final foto = await ImagePicker().pickImage(
                source: ImageSource.gallery,
                maxWidth: 1024,
                maxHeight: 1024,
                imageQuality: 70,
              );
              if (foto == null) return;

              final bytes = await foto.readAsBytes();
              if (!dialogContext.mounted) return;

              // Mesmo limite do cadastro: o documento do Firestore
              // tem no máximo 1 MiB e o base64 aumenta o tamanho.
              if (bytes.length > 600 * 1024) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Essa foto ficou muito grande. Tente outra imagem.',
                    ),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }

              setDialogState(() {
                fotosBytesSelecionadas.add(bytes);
                fotosBase64Selecionadas.add(base64Encode(bytes));
                fotoAlterada = true;
              });
            }

            return AlertDialog(
              title: const Text('Editar anúncio'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 120,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          ...fotosBytesSelecionadas
                              .asMap()
                              .entries
                              .map((entrada) {
                            final indice = entrada.key;
                            final bytes = entrada.value;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: Image.memory(
                                      bytes,
                                      width: 120,
                                      height: 120,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                    child: GestureDetector(
                                      onTap: salvando
                                          ? null
                                          : () {
                                              setDialogState(() {
                                                fotosBytesSelecionadas
                                                    .removeAt(indice);
                                                fotosBase64Selecionadas
                                                    .removeAt(indice);
                                                fotoAlterada = true;
                                              });
                                            },
                                      child: const CircleAvatar(
                                        radius: 12,
                                        backgroundColor: Colors.black54,
                                        child: Icon(
                                          Icons.close,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                          if (fotosBytesSelecionadas.length < 3)
                            InkWell(
                              onTap: salvando ? null : selecionarFoto,
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                width: 120,
                                height: 120,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF5F5F5),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFE0E0E0),
                                  ),
                                ),
                                child: const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.add_photo_alternate_outlined,
                                      size: 32,
                                      color: Color(0xFF673AB7),
                                    ),
                                    SizedBox(height: 6),
                                    Text('Adicionar'),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: salvando ? null : selecionarFoto,
                          icon: const Icon(Icons.photo_library_outlined),
                          label: Text(
                            fotosBytesSelecionadas.isEmpty
                                ? 'Inserir foto'
                                : 'Adicionar foto',
                          ),
                        ),
                        if (fotosBytesSelecionadas.isNotEmpty)
                          TextButton.icon(
                            onPressed: salvando
                                ? null
                                : () {
                                    setDialogState(() {
                                      fotosBytesSelecionadas.clear();
                                      fotosBase64Selecionadas.clear();
                                      fotoAlterada = true;
                                    });
                                  },
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Remover'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: tituloController,
                      decoration: const InputDecoration(
                        labelText: 'Nome do material',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descricaoController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Descrição',
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Tipo de oferta',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: ['Venda', 'Troca', 'Doação'].map((tipo) {
                        return ChoiceChip(
                          label: Text(tipo),
                          selected: tipoSelecionado == tipo,
                          selectedColor: const Color(0xFF673AB7),
                          labelStyle: TextStyle(
                            color: tipoSelecionado == tipo
                                ? Colors.white
                                : const Color(0xFF555555),
                          ),
                          onSelected: salvando
                              ? null
                              : (_) => setDialogState(
                                    () => tipoSelecionado = tipo,
                                  ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    if (tipoSelecionado == 'Venda')
                      TextField(
                        controller: precoController,
                        decoration: const InputDecoration(
                          labelText: 'Preço',
                        ),
                      ),
                    if (tipoSelecionado == 'Venda')
                      const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: categoriaSelecionada,
                      decoration: const InputDecoration(
                        labelText: 'Categoria',
                        prefixIcon: Icon(Icons.category_outlined),
                      ),
                      items: const [
                        'Livros',
                        'Apostilas',
                        'Fardamentos',
                        'Laboratório',
                        'Materiais escolares',
                        'Outros',
                      ]
                          .map(
                            (categoria) => DropdownMenuItem<String>(
                              value: categoria,
                              child: Text(categoria),
                            ),
                          )
                          .toList(),
                      onChanged: salvando
                          ? null
                          : (valor) {
                              if (valor == null) return;
                              setDialogState(
                                () => categoriaSelecionada = valor,
                              );
                            },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: condicaoSelecionada,
                      decoration: const InputDecoration(
                        labelText: 'Condição',
                        prefixIcon: Icon(Icons.star_outline),
                      ),
                      items: const ['Novo', 'Muito bom', 'Bom', 'Usado']
                          .map(
                            (condicao) => DropdownMenuItem<String>(
                              value: condicao,
                              child: Text(condicao),
                            ),
                          )
                          .toList(),
                      onChanged: salvando
                          ? null
                          : (valor) {
                              if (valor == null) return;
                              setDialogState(
                                () => condicaoSelecionada = valor,
                              );
                            },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: statusSelecionado,
                      decoration: const InputDecoration(
                        labelText: 'Status do anúncio',
                        prefixIcon: Icon(Icons.flag_outlined),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'disponivel',
                          child: Text('Disponível'),
                        ),
                        DropdownMenuItem(
                          value: 'reservado',
                          child: Text('Reservado'),
                        ),
                        DropdownMenuItem(
                          value: 'concluido',
                          child: Text('Concluído'),
                        ),
                      ],
                      onChanged: salvando
                          ? null
                          : (valor) {
                              if (valor == null) return;
                              setDialogState(
                                () => statusSelecionado = valor,
                              );
                            },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: salvando
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: salvando
                      ? null
                      : () async {
                          if (anuncio.id.isEmpty) return;
                          setDialogState(() => salvando = true);

                          try {
                            await FirebaseFirestore.instance
                                .collection('anuncios')
                                .doc(anuncio.id)
                                .update({
                              'titulo':
                                  tituloController.text.trim().isEmpty
                                      ? anuncio.titulo
                                      : tituloController.text.trim(),
                              'descricao': descricaoController.text.trim(),
                              'tipo': tipoSelecionado,
                              'categoria': categoriaSelecionada,
                              'condicao': condicaoSelecionada,
                              'preco': tipoSelecionado == 'Venda'
                                  ? (precoController.text.trim().isEmpty
                                      ? anuncio.preco
                                      : precoController.text.trim())
                                  : tipoSelecionado,
                              'status': statusSelecionado,
                              if (fotoAlterada)
                                'fotoBase64': fotosBytesSelecionadas.isEmpty
                                    ? FieldValue.delete()
                                    : fotosBase64Selecionadas.first,
                              if (fotoAlterada)
                                'fotosBase64':
                                    fotosBytesSelecionadas.isEmpty
                                        ? FieldValue.delete()
                                        : fotosBase64Selecionadas
                                            .whereType<String>()
                                            .toList(),
                              if (fotoAlterada)
                                'imagemUrl': FieldValue.delete(),
                              'atualizadoEm':
                                  FieldValue.serverTimestamp(),
                            });
                          } catch (erro) {
                            if (!dialogContext.mounted) return;
                            setDialogState(() => salvando = false);
                            ScaffoldMessenger.of(dialogContext)
                                .showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Erro ao atualizar o anúncio: $erro',
                                ),
                                backgroundColor: Colors.red,
                              ),
                            );
                            return;
                          }

                          if (!dialogContext.mounted) return;
                          Navigator.pop(dialogContext);
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Anúncio atualizado.'),
                              backgroundColor: Color(0xFF4CAF50),
                            ),
                          );
                        },
                  child: Text(salvando ? 'Salvando...' : 'Salvar'),
                ),
              ],
            );
          },
        );
      },
    );
  }
  void abrirFavoritos() {
    final anunciosFavoritos = anuncios
        .where((anuncio) =>
            favoritos.contains(anuncio.id) &&
            !usuariosBloqueados.contains(anuncio.vendedorId))
        .toList();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Itens favoritos',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: anunciosFavoritos.isEmpty
                      ? const Center(
                          child: Text('Você ainda não favoritou nenhum item.'),
                        )
                      : ListView(children: anunciosFavoritos.map(_cardAnuncio).toList()),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void abrirAlterarSenha() {
    final senhaAtualController = TextEditingController();
    final novaSenhaController = TextEditingController();
    final confirmarSenhaController = TextEditingController();
    var mostrarSenhas = false;
    var salvando = false;

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            Widget campoSenha({
              required TextEditingController controller,
              required String rotulo,
            }) {
              return TextField(
                controller: controller,
                obscureText: !mostrarSenhas,
                decoration: InputDecoration(
                  labelText: rotulo,
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip: mostrarSenhas
                        ? 'Ocultar senhas'
                        : 'Mostrar senhas',
                    icon: Icon(
                      mostrarSenhas
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                    onPressed: () {
                      setDialogState(
                        () => mostrarSenhas = !mostrarSenhas,
                      );
                    },
                  ),
                ),
              );
            }

            void mostrarErro(String mensagem) {
              ScaffoldMessenger.of(dialogContext).showSnackBar(
                SnackBar(
                  content: Text(mensagem),
                  backgroundColor: Colors.red,
                ),
              );
            }

            return AlertDialog(
              title: const Text('Alterar senha'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    campoSenha(
                      controller: senhaAtualController,
                      rotulo: 'Senha atual',
                    ),
                    const SizedBox(height: 12),
                    campoSenha(
                      controller: novaSenhaController,
                      rotulo: 'Nova senha',
                    ),
                    const SizedBox(height: 12),
                    campoSenha(
                      controller: confirmarSenhaController,
                      rotulo: 'Confirmar nova senha',
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: salvando
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: salvando
                      ? null
                      : () async {
                          final senhaAtual = senhaAtualController.text;
                          final novaSenha = novaSenhaController.text;
                          final confirmarSenha =
                              confirmarSenhaController.text;

                          if (senhaAtual.isEmpty ||
                              novaSenha.isEmpty ||
                              confirmarSenha.isEmpty) {
                            mostrarErro('Preencha todos os campos.');
                            return;
                          }
                          if (novaSenha.length < 6) {
                            mostrarErro(
                              'A nova senha precisa ter pelo menos '
                              '6 caracteres.',
                            );
                            return;
                          }
                          if (novaSenha != confirmarSenha) {
                            mostrarErro(
                              'A confirmação não é igual à nova senha.',
                            );
                            return;
                          }
                          if (novaSenha == senhaAtual) {
                            mostrarErro(
                              'A nova senha precisa ser diferente '
                              'da senha atual.',
                            );
                            return;
                          }

                          final usuario =
                              FirebaseAuth.instance.currentUser;
                          final email = usuario?.email;
                          if (usuario == null || email == null) {
                            mostrarErro(
                              'Você precisa estar logado para '
                              'alterar a senha.',
                            );
                            return;
                          }

                          setDialogState(() => salvando = true);

                          try {
                            // Confirma a identidade com a senha atual
                            // antes de trocar, como o Firebase exige.
                            final credencial =
                                EmailAuthProvider.credential(
                              email: email,
                              password: senhaAtual,
                            );
                            await usuario
                                .reauthenticateWithCredential(credencial);
                            await usuario.updatePassword(novaSenha);
                          } on FirebaseAuthException catch (erro) {
                            if (!dialogContext.mounted) return;
                            setDialogState(() => salvando = false);
                            mostrarErro(
                              switch (erro.code) {
                                'wrong-password' ||
                                'invalid-credential' =>
                                  'Senha atual incorreta.',
                                'weak-password' =>
                                  'A nova senha é muito fraca.',
                                'network-request-failed' =>
                                  'Sem conexão. Tente novamente.',
                                _ =>
                                  'Não foi possível alterar a senha. '
                                      'Tente novamente.',
                              },
                            );
                            return;
                          } catch (_) {
                            if (!dialogContext.mounted) return;
                            setDialogState(() => salvando = false);
                            mostrarErro(
                              'Não foi possível alterar a senha. '
                              'Tente novamente.',
                            );
                            return;
                          }

                          if (!dialogContext.mounted) return;
                          Navigator.pop(dialogContext);
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Senha alterada com sucesso.',
                              ),
                              backgroundColor: Color(0xFF4CAF50),
                            ),
                          );
                        },
                  child: Text(salvando ? 'Salvando...' : 'Salvar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void abrirConfiguracoes() {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, atualizarModal) {
            return SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ListTile(
                    title: Text(
                      'Configurações',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                  ),
                  SwitchListTile(
                    title: const Text('Receber notificações'),
                    subtitle: const Text(
                      'Preferência salva na conta; avisos push em breve',
                    ),
                    value: notificacoesAtivas,
                    onChanged: (valor) async {
                      atualizarModal(() => notificacoesAtivas = valor);
                      setState(() {});
                      final uid =
                          FirebaseAuth.instance.currentUser?.uid;
                      if (uid == null) return;
                      try {
                        await FirebaseFirestore.instance
                            .collection('usuarios')
                            .doc(uid)
                            .set(
                          {'notificacoesAtivas': valor},
                          SetOptions(merge: true),
                        );
                      } catch (_) {}
                    },
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.lock_outline,
                      color: Color(0xFF673AB7),
                    ),
                    title: const Text('Alterar senha'),
                    subtitle: const Text('Troque a senha da sua conta'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.pop(context);
                      abrirAlterarSenha();
                    },
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.description_outlined,
                      color: Color(0xFF673AB7),
                    ),
                    title: const Text('Termos de uso e privacidade'),
                    subtitle: const Text(
                      'Como o EduTroca usa seus dados',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.pop(context);
                      _abrirTermos();
                    },
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.delete_forever,
                      color: Colors.red,
                    ),
                    title: const Text(
                      'Excluir minha conta',
                      style: TextStyle(color: Colors.red),
                    ),
                    subtitle: const Text(
                      'Apaga seu perfil e seus anúncios',
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      _confirmarExcluirConta();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.logout, color: Colors.red),
                    title: const Text('Sair da conta'),
                    onTap: () async {
                      await FirebaseAuth.instance.signOut();
                      if (context.mounted) Navigator.pop(context);
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _abrirTermos() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Termos de uso e privacidade'),
        content: const SingleChildScrollView(
          child: Text(
            'EduTroca é um aplicativo para troca, venda e doação de '
            'materiais acadêmicos entre estudantes.\n\n'
            '• Você é responsável pelo que publica: anuncie apenas '
            'materiais seus e com informações verdadeiras.\n\n'
            '• Negocie com respeito. Golpes, assédio e conteúdo '
            'impróprio podem levar à remoção do anúncio ou da conta.\n\n'
            '• Seus dados: guardamos nome, campus, e-mail de login e '
            'foto de perfil. O e-mail fica apenas no seu documento '
            'privado e não é mostrado a outros usuários. Nome, foto e '
            'campus aparecem no seu perfil público para os outros '
            'usuários do app.\n\n'
            '• Denúncias e bloqueios: você pode denunciar anúncios e '
            'usuários e bloquear quem não quiser mais contato.\n\n'
            '• Excluir a conta apaga seu perfil público e privado e '
            'seus anúncios. Conversas das quais você participou podem '
            'continuar visíveis para a outra pessoa.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmarExcluirConta() async {
    final usuario = FirebaseAuth.instance.currentUser;
    if (usuario == null) return;
    final senhaController = TextEditingController();

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir minha conta?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Isso apaga seu perfil e seus anúncios. Não dá para '
                'desfazer.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: senhaController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirme sua senha atual',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () =>
                Navigator.pop(dialogContext, senhaController.text.isNotEmpty),
            child: const Text('Excluir conta'),
          ),
        ],
      ),
    );
    final senha = senhaController.text;
    senhaController.dispose();
    if (confirmar != true || senha.isEmpty || !mounted) return;

    try {
      final credencial = EmailAuthProvider.credential(
        email: usuario.email ?? '',
        password: senha,
      );
      await usuario.reauthenticateWithCredential(credencial);
      final firestore = FirebaseFirestore.instance;
      final uid = usuario.uid;

      final anuncios = await firestore
          .collection('anuncios')
          .where('vendedorId', isEqualTo: uid)
          .get();
      final lote = firestore.batch();
      for (final doc in anuncios.docs) {
        lote.delete(doc.reference);
      }
      lote.delete(firestore.collection('perfis').doc(uid));
      lote.delete(firestore.collection('usuarios').doc(uid));
      await lote.commit();
      await usuario.delete();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Conta excluída.')),
      );
    } catch (erro) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível excluir a conta: $erro'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _confirmarBloqueioUsuario(
    BuildContext context,
    String outroUid,
    String nomeOutro,
  ) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bloquear usuário?'),
        content: Text(
          'Os anúncios de $nomeOutro vão sumir das ofertas e as '
          'conversas com essa pessoa serão ocultadas. Você não '
          'vai mais conseguir iniciar conversa com ela.',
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
    if (confirmar != true || !context.mounted) return;
    try {
      await ChatService().bloquearUsuario(outroUid);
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

  Future<void> abrirDetalhesPorId(String anuncioId) async {
    final doc = await FirebaseFirestore.instance
        .collection('anuncios')
        .doc(anuncioId)
        .get();
    final dados = doc.data();
    if (dados == null || !mounted) return;
    final anuncio = anuncios.firstWhere(
      (a) => a.id == anuncioId,
      orElse: () => Anuncio(
        id: anuncioId,
        titulo: (dados['titulo'] ?? 'Material').toString(),
        descricao: (dados['descricao'] ?? '').toString(),
        categoria: (dados['categoria'] ?? 'Outros').toString(),
        condicao: (dados['condicao'] ?? '').toString(),
        tipo: (dados['tipo'] ?? 'Doação').toString(),
        preco: (dados['preco'] ?? 'Doação').toString(),
        local: (dados['local'] ?? 'Meu campus').toString(),
        campus: (dados['campus'] ?? '').toString(),
        status: (dados['status'] ?? 'disponivel').toString(),
        icone: iconeDaCategoria((dados['categoria'] ?? 'Outros').toString()),
        cor: corDaCategoria((dados['categoria'] ?? 'Outros').toString()),
        vendedorId: (dados['vendedorId'] ?? '').toString(),
        vendedorEmail: (dados['vendedorEmail'] ?? '').toString(),
        criadoEm: DateTime.fromMillisecondsSinceEpoch(0),
      ),
    );
    abrirDetalhes(anuncio);
  }

  Future<void> _abrirAvaliacao(Anuncio anuncio) async {
    var notaSelecionada = 5;
    final comentarioController = TextEditingController();
    var salvando = false;

    final enviado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text('Avaliar vendedor'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Como foi a negociação?'),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (indice) {
                        final estrela = indice + 1;
                        return IconButton(
                          onPressed: () => setDialogState(
                            () => notaSelecionada = estrela,
                          ),
                          icon: Icon(
                            estrela <= notaSelecionada
                                ? Icons.star
                                : Icons.star_border,
                            color: Colors.amber,
                            size: 32,
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: comentarioController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Comentário (opcional)',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: salvando
                      ? null
                      : () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: salvando
                      ? null
                      : () async {
                          setDialogState(() => salvando = true);
                          try {
                            await ChatService().avaliarVendedor(
                              anuncioId: anuncio.id,
                              vendedorId: anuncio.vendedorId,
                              nota: notaSelecionada,
                              comentario:
                                  comentarioController.text.trim(),
                            );
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext, true);
                            }
                          } catch (erro) {
                            if (!dialogContext.mounted) return;
                            setDialogState(() => salvando = false);
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Não foi possível enviar: $erro',
                                ),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        },
                  child: Text(salvando ? 'Enviando...' : 'Enviar'),
                ),
              ],
            );
          },
        );
      },
    );
    comentarioController.dispose();
    if (enviado == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Obrigado pela avaliação!'),
          backgroundColor: Color(0xFF4CAF50),
        ),
      );
    }
  }

  void abrirDetalhes(Anuncio anuncio) {
    final contextoHome = context;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (anuncio.vendedorId.isNotEmpty &&
                  anuncio.vendedorId !=
                      FirebaseAuth.instance.currentUser?.uid)
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    PopupMenuButton<String>(
                      tooltip: 'Denunciar ou bloquear',
                      onSelected: (opcao) async {
                        if (opcao == 'denunciar') {
                          final enviado = await mostrarDialogoDenuncia(
                            context,
                            tipo: 'anuncio',
                            alvoId: anuncio.id,
                            denunciadoId: anuncio.vendedorId,
                            anuncioId: anuncio.id,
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
                          Navigator.pop(context);
                          if (!mounted) return;
                          await _confirmarBloqueioUsuario(
                            contextoHome,
                            anuncio.vendedorId,
                            anuncio.vendedorEmail.isNotEmpty
                                ? anuncio.vendedorEmail
                                : 'este usuário',
                          );
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem<String>(
                          value: 'denunciar',
                          child: Row(
                            children: [
                              Icon(Icons.flag_outlined, color: Colors.red),
                              SizedBox(width: 8),
                              Text('Denunciar anúncio'),
                            ],
                          ),
                        ),
                        PopupMenuItem<String>(
                          value: 'bloquear',
                          child: Row(
                            children: [
                              Icon(Icons.block, color: Colors.red),
                              SizedBox(width: 8),
                              Text('Bloquear vendedor'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              if (anuncio.fotosBytes.isNotEmpty)
                SizedBox(
                  height: 180,
                  child: PageView.builder(
                    itemCount: anuncio.fotosBytes.length,
                    itemBuilder: (context, indice) {
                      final bytes = anuncio.fotosBytes[indice];
                      return GestureDetector(
                        onTap: () => mostrarFotoAmpliada(
                          context,
                          bytes,
                          titulo:
                              '${anuncio.titulo} (${indice + 1}/${anuncio.fotosBytes.length})',
                        ),
                        child: Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.memory(
                              bytes,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                )
              else
                _imagemAnuncio(anuncio, largura: double.infinity, altura: 150),
              if (anuncio.fotosBytes.length > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Deslize para ver as ${anuncio.fotosBytes.length} fotos',
                    style: const TextStyle(
                      color: Color(0xFF777777),
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              Text(
                anuncio.titulo,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF673AB7),
                ),
              ),
              const SizedBox(height: 12),
              if (anuncio.descricao.isNotEmpty) Text(anuncio.descricao),
              Text('Categoria: ${anuncio.categoria}'),
              if (anuncio.condicao.isNotEmpty) Text('Condição: ${anuncio.condicao}'),
              Text('Tipo de oferta: ${anuncio.tipo}'),
              Text('Local: ${localExibido(anuncio)}'),
              Text('Status: ${rotuloStatus(anuncio.status)}'),
              const SizedBox(height: 16),
              Text(
                anuncio.preco,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF4CAF50),
                ),
              ),
              const SizedBox(height: 12),
              if (anuncio.vendedorId.isNotEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: AvatarUsuario(uid: anuncio.vendedorId),
                  title: FutureBuilder<String>(
                    future: ChatService().nomeDoUsuario(anuncio.vendedorId),
                    builder: (context, snapshot) => Text(
                      snapshot.data ?? 'Vendedor',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  subtitle: FutureBuilder<Map<String, dynamic>>(
                    future: _avaliacaoDoVendedor(anuncio.vendedorId),
                    builder: (context, snapshot) {
                      final total =
                          (snapshot.data?['total'] as num?)?.toInt() ?? 0;
                      if (total == 0) {
                        return const Text('Ver perfil do vendedor');
                      }
                      final media =
                          (snapshot.data?['media'] as num?)?.toDouble() ?? 0;
                      return Text(
                        '★ ${media.toStringAsFixed(1)} ($total) • '
                        'Ver perfil do vendedor',
                      );
                    },
                  ),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: Color(0xFF673AB7),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      contextoHome,
                      MaterialPageRoute(
                        builder: (_) => PerfilVendedorScreen(
                          vendedorId: anuncio.vendedorId,
                          aoAbrirAnuncio: (anuncioId) async {
                            Navigator.pop(contextoHome);
                            await abrirDetalhesPorId(anuncioId);
                          },
                        ),
                      ),
                    );
                  },
                ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Share.share(
                          'EduTroca: ${anuncio.titulo} — ${anuncio.preco} '
                          '(${localExibido(anuncio)}). '
                          'Veja no app EduTroca!',
                        );
                      },
                      icon: const Icon(Icons.share_outlined),
                      label: const Text('Compartilhar'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: anuncio.vendedorId.isEmpty ||
                          anuncio.status == 'concluido' ||
                          anuncio.vendedorId == FirebaseAuth.instance.currentUser?.uid
                      ? null
                      : () async {
                          try {
                            final conversaId = await ChatService().criarOuAbrirConversa(
                              anuncioId: anuncio.id,
                              tituloAnuncio: anuncio.titulo,
                              vendedorId: anuncio.vendedorId,
                              vendedorNome: anuncio.vendedorEmail,
                            );

                            if (!context.mounted) return;
                            Navigator.pop(context);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ConversaScreen(
                                  conversaId: conversaId,
                                  tituloAnuncio: anuncio.titulo,
                                  outroUsuarioId: anuncio.vendedorId,
                                ),
                              ),
                            );
                          } catch (erro) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Não foi possível iniciar a conversa: $erro'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        },
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: Text(
                    anuncio.status == 'concluido'
                        ? 'Anúncio concluído'
                        : anuncio.vendedorId ==
                                FirebaseAuth.instance.currentUser?.uid
                            ? 'Este é o seu anúncio'
                            : 'Tenho interesse',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF673AB7),
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
              if (anuncio.status == 'concluido' &&
                  anuncio.vendedorId.isNotEmpty &&
                  anuncio.vendedorId !=
                      FirebaseAuth.instance.currentUser?.uid)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: () => _abrirAvaliacao(anuncio),
                      icon: const Icon(Icons.star_outline),
                      label: const Text('Avaliar vendedor'),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _imagemAnuncio(
    Anuncio anuncio, {
    double largura = 62,
    double altura = 62,
  }) {
    final imagem = anuncio.imagemUrl.trim();
    final fotoBytes = anuncio.fotoBytes;

    Widget iconePadrao() {
      return Icon(anuncio.icone, color: const Color(0xFF673AB7), size: 30);
    }

    Widget conteudo;
    if (fotoBytes != null) {
      conteudo = Image.memory(
        fotoBytes,
        fit: BoxFit.cover,
        errorBuilder: (context, erro, pilha) => iconePadrao(),
      );
    } else if (imagem.isNotEmpty) {
      conteudo = Image.network(
        imagem,
        fit: BoxFit.cover,
        errorBuilder: (context, erro, pilha) => iconePadrao(),
      );
    } else {
      conteudo = iconePadrao();
    }

    return Container(
      width: largura,
      height: altura,
      decoration: BoxDecoration(
        color: anuncio.cor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: conteudo,
      ),
    );
  }

  Widget _campoBusca() {
    return TextField(
      onChanged: (valor) => setState(() => pesquisa = valor),
      decoration: InputDecoration(
        hintText: 'O que você está procurando?',
        prefixIcon: const Icon(Icons.search, color: Color(0xFF673AB7)),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  int get _totalFiltrosAtivos {
    var total = 0;
    if (somenteMeuCampus) total++;
    if (tipoFiltro != 'Todos') total++;
    if (categoriaSelecionada != 'Todos') total++;
    if (ordenacao != 'recentes') total++;
    return total;
  }

  List<String> get _filtrosAtivosRotulos {
    final rotulos = <String>[];
    if (somenteMeuCampus) rotulos.add('Meu campus');
    if (tipoFiltro != 'Todos') rotulos.add(tipoFiltro);
    if (categoriaSelecionada != 'Todos') {
      rotulos.add(categoriaSelecionada);
    }
    if (ordenacao == 'menor_preco') rotulos.add('Menor preço');
    if (ordenacao == 'maior_preco') rotulos.add('Maior preço');
    return rotulos;
  }

  void _removerFiltro(String rotulo) {
    setState(() {
      if (rotulo == 'Meu campus') {
        somenteMeuCampus = false;
      } else if (rotulo == 'Menor preço' || rotulo == 'Maior preço') {
        ordenacao = 'recentes';
      } else if (rotulo == tipoFiltro) {
        tipoFiltro = 'Todos';
      } else if (rotulo == categoriaSelecionada) {
        categoriaSelecionada = 'Todos';
      }
    });
  }

  Widget _botaoFiltros() {
    final ativos = _totalFiltrosAtivos;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: _abrirFiltros,
              icon: const Icon(Icons.filter_list),
              label: Text(
                ativos == 0 ? 'Filtros' : 'Filtros ($ativos)',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF673AB7),
                side: const BorderSide(color: Color(0xFF673AB7)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
            if (ativos > 0) ...[
              const SizedBox(width: 8),
              TextButton(
                onPressed: () {
                  setState(() {
                    somenteMeuCampus = false;
                    tipoFiltro = 'Todos';
                    categoriaSelecionada = 'Todos';
                    ordenacao = 'recentes';
                  });
                },
                child: const Text('Limpar'),
              ),
            ],
          ],
        ),
        if (_filtrosAtivosRotulos.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _filtrosAtivosRotulos.map((rotulo) {
              return Chip(
                label: Text(rotulo),
                deleteIcon: const Icon(Icons.close, size: 16),
                onDeleted: () => _removerFiltro(rotulo),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  void _abrirFiltros() {
    var meuCampus = somenteMeuCampus;
    var tipo = tipoFiltro;
    var categoria = categoriaSelecionada;
    var ordem = ordenacao;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            Widget tituloSecao(String texto) {
              return Padding(
                padding: const EdgeInsets.only(top: 20, bottom: 8),
                child: Text(
                  texto,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              );
            }

            Widget chips<T>(
              List<T> opcoes,
              T selecionado,
              String Function(T) rotulo,
              void Function(T) aoSelecionar,
            ) {
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: opcoes.map((opcao) {
                  final ativa = opcao == selecionado;
                  return ChoiceChip(
                    label: Text(rotulo(opcao)),
                    selected: ativa,
                    selectedColor: const Color(0xFF673AB7),
                    labelStyle: TextStyle(
                      color: ativa
                          ? Colors.white
                          : const Color(0xFF555555),
                    ),
                    onSelected: (_) => setSheetState(
                      () => aoSelecionar(opcao),
                    ),
                  );
                }).toList(),
              );
            }

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: Container(
                          width: 44,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Filtros',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF673AB7),
                        ),
                      ),
                      tituloSecao('Campus'),
                      chips<bool>(
                        [false, true],
                        meuCampus,
                        (valor) => valor
                            ? (campusPerfil == null
                                ? 'Meu campus'
                                : 'Meu campus: $campusPerfil')
                            : 'Todos os campi',
                        (valor) => meuCampus = valor,
                      ),
                      tituloSecao('Tipo de oferta'),
                      chips<String>(
                        ['Todos', 'Venda', 'Troca', 'Doação'],
                        tipo,
                        (valor) => valor,
                        (valor) => tipo = valor,
                      ),
                      tituloSecao('Categoria'),
                      chips<String>(
                        [
                          'Todos',
                          'Livros',
                          'Apostilas',
                          'Fardamentos',
                          'Laboratório',
                          'Materiais escolares',
                          'Outros',
                        ],
                        categoria,
                        (valor) => valor,
                        (valor) => categoria = valor,
                      ),
                      tituloSecao('Ordenar por'),
                      chips<String>(
                        ['recentes', 'menor_preco', 'maior_preco'],
                        ordem,
                        (valor) => valor == 'recentes'
                            ? 'Recentes'
                            : valor == 'menor_preco'
                                ? 'Menor preço'
                                : 'Maior preço',
                        (valor) => ordem = valor,
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                setState(() {
                                  somenteMeuCampus = false;
                                  tipoFiltro = 'Todos';
                                  categoriaSelecionada = 'Todos';
                                  ordenacao = 'recentes';
                                });
                                Navigator.pop(sheetContext);
                              },
                              child: const Text('Limpar filtros'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                setState(() {
                                  somenteMeuCampus = meuCampus;
                                  tipoFiltro = tipo;
                                  categoriaSelecionada = categoria;
                                  ordenacao = ordem;
                                });
                                Navigator.pop(sheetContext);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF673AB7),
                                foregroundColor: Colors.white,
                              ),
                              child: const Text('Aplicar filtros'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _cardAnuncio(Anuncio anuncio) {
    final favorito = favoritos.contains(anuncio.id);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => abrirDetalhes(anuncio),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                _imagemAnuncio(anuncio),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        anuncio.titulo,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        anuncio.status == 'reservado'
                            ? '${localExibido(anuncio)} • Reservado'
                            : localExibido(anuncio),
                        style: const TextStyle(color: Color(0xFF777777), fontSize: 12),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        anuncio.preco,
                        style: const TextStyle(
                          color: Color(0xFF4CAF50),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (anuncio.vendedorId.isNotEmpty)
                        FutureBuilder<Map<String, dynamic>>(
                          future: _avaliacaoDoVendedor(anuncio.vendedorId),
                          builder: (context, snapshot) {
                            final total =
                                (snapshot.data?['total'] as num?)
                                        ?.toInt() ??
                                    0;
                            if (total == 0) return const SizedBox.shrink();
                            final media =
                                (snapshot.data?['media'] as num?)
                                        ?.toDouble() ??
                                    0;
                            return Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.star,
                                    size: 14,
                                    color: Colors.amber,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    '${media.toStringAsFixed(1)} '
                                    '($total)',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF777777),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Favoritar',
                  icon: Icon(
                    favorito ? Icons.favorite : Icons.favorite_border,
                    color: favorito ? Colors.red : const Color(0xFF673AB7),
                  ),
                  onPressed: () => _alternarFavorito(anuncio),
                ),
                const Icon(Icons.chevron_right, color: Color(0xFF673AB7)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _mensagemAnuncios() {
    if (carregandoAnuncios) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (erroAnuncios != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 30),
        child: Center(
          child: Text(
            'Não foi possível carregar os anúncios.\nVerifique as regras do Firestore.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.red.shade700),
          ),
        ),
      );
    }

    if (anunciosFiltrados.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: Text('Nenhum anúncio encontrado.')),
      );
    }

    final itens = anunciosFiltrados.map(_cardAnuncio).toList();
    if (anuncios.length >= _limiteAnuncios) {
      itens.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Center(
            child: OutlinedButton(
              onPressed: _carregarMaisAnuncios,
              child: const Text('Carregar mais anúncios'),
            ),
          ),
        ),
      );
    }
    return Column(children: itens);
  }

  Widget construirPaginaInicial() {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Olá, $nomeUsuario!',
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2D2D2D),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Encontre materiais para sua jornada acadêmica.',
              style: TextStyle(color: Color(0xFF777777), fontSize: 14),
            ),
            const SizedBox(height: 20),
            _campoBusca(),
            const SizedBox(height: 16),
            _botaoFiltros(),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Ofertas recentes',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                Text(
                  '${anunciosFiltrados.length} itens',
                  style: const TextStyle(color: Color(0xFF777777)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _mensagemAnuncios(),
          ],
        ),
      ),
    );
  }

  Widget construirPaginaBusca() {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Buscar materiais',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            const Text(
              'Use a busca e os filtros para encontrar uma oferta.',
              style: TextStyle(color: Color(0xFF777777)),
            ),
            const SizedBox(height: 20),
            _campoBusca(),
            const SizedBox(height: 16),
            _botaoFiltros(),
            const SizedBox(height: 16),
            _mensagemAnuncios(),
          ],
        ),
      ),
    );
  }

  Widget construirPaginaMensagens() {
    return const MensagensScreen();
  }

  Widget construirPaginaPerfil() {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 24),
            GestureDetector(
              onTap: fotoPerfilBytes == null
                  ? null
                  : () => mostrarFotoAmpliada(
                        context,
                        fotoPerfilBytes!,
                        titulo: nomeUsuario,
                      ),
              child: CircleAvatar(
                radius: 48,
                backgroundColor: const Color(0xFFEDE7F6),
                backgroundImage: fotoPerfilBytes == null
                    ? null
                    : MemoryImage(fotoPerfilBytes!),
                child: fotoPerfilBytes == null
                    ? const Icon(
                        Icons.person,
                        size: 56,
                        color: Color(0xFF673AB7),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              nomeUsuario,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(emailUsuario, style: const TextStyle(color: Color(0xFF777777))),
            const SizedBox(height: 4),
            Text(campusUsuario, style: const TextStyle(color: Color(0xFF777777))),
            const SizedBox(height: 28),
            _opcaoPerfil(
              icone: Icons.person_outline,
              titulo: 'Dados pessoais',
              subtitulo: 'Edite sua foto, nome, e-mail e campus',
              aoClicar: abrirDadosPessoais,
            ),
            _opcaoPerfil(
              icone: Icons.inventory_2_outlined,
              titulo: 'Meus anúncios',
              subtitulo: '${meusAnuncios.length} anúncios cadastrados',
              aoClicar: abrirMeusAnuncios,
            ),
            _opcaoPerfil(
              icone: Icons.history,
              titulo: 'Minhas negociações',
              subtitulo: 'Conversas com vendedores e compradores',
              aoClicar: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const HistoricoScreen(),
                  ),
                );
              },
            ),
            _opcaoPerfil(
              icone: Icons.block,
              titulo: 'Usuários bloqueados',
              subtitulo: 'Veja e desbloqueie quem você bloqueou',
              aoClicar: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const BloqueadosScreen(),
                  ),
                );
              },
            ),
            _opcaoPerfil(
              icone: Icons.favorite_border,
              titulo: 'Itens favoritos',
              subtitulo: '${favoritos.length} itens salvos',
              aoClicar: abrirFavoritos,
            ),
            _opcaoPerfil(
              icone: Icons.settings_outlined,
              titulo: 'Configurações',
              subtitulo: 'Notificações e conta',
              aoClicar: abrirConfiguracoes,
            ),
          ],
        ),
      ),
    );
  }

  Widget _opcaoPerfil({
    required IconData icone,
    required String titulo,
    required String subtitulo,
    required VoidCallback aoClicar,
  }) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Icon(icone, color: const Color(0xFF673AB7)),
        title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitulo),
        trailing: const Icon(Icons.chevron_right),
        onTap: aoClicar,
      ),
    );
  }

  Widget _iconeMensagensComBadge() {
    return StreamBuilder<int>(
      stream: _mensagensNaoLidasStream,
      builder: (context, snapshot) {
        final quantidade = snapshot.data ?? 0;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            const Icon(Icons.chat_bubble_outline),
            if (quantidade > 0)
              Positioned(
                right: -8,
                top: -8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                  constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                  child: Text(
                    quantidade > 99 ? '99+' : '$quantidade',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F8F8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8F8F8),
        elevation: 0,
        title: Row(
          children: [
            Image.asset(
              'assets/logo_edutroca_transparente.png',
              width: 84,
              height: 42,
              fit: BoxFit.contain,
            ),
            const Spacer(),
            StreamBuilder<int>(
              stream: _notificacoesNaoLidasStream,
              builder: (context, snapshot) {
                final naoLidas = snapshot.data ?? 0;
                return Stack(
                  children: [
                    IconButton(
                      tooltip: 'Notificações',
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => NotificacoesScreen(
                              aoAbrirConversa: (conversaId) async {
                                final doc = await FirebaseFirestore.instance
                                    .collection('conversas')
                                    .doc(conversaId)
                                    .get();
                                final dados = doc.data();
                                if (dados == null || !context.mounted) {
                                  return;
                                }
                                final meuUid = FirebaseAuth
                                    .instance.currentUser?.uid;
                                final outroUid = meuUid ==
                                        dados['compradorId']
                                    ? (dados['vendedorId'] ?? '').toString()
                                    : (dados['compradorId'] ?? '').toString();
                                if (!context.mounted) return;
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ConversaScreen(
                                      conversaId: conversaId,
                                      tituloAnuncio: (dados['tituloAnuncio'] ??
                                              'Anúncio')
                                          .toString(),
                                      outroUsuarioId: outroUid,
                                    ),
                                  ),
                                );
                              },
                              aoAbrirAnuncio: (anuncioId) async {
                                final doc = await FirebaseFirestore.instance
                                    .collection('anuncios')
                                    .doc(anuncioId)
                                    .get();
                                if (doc.data() == null || !mounted) return;
                                abrirDetalhesPorId(anuncioId);
                              },
                            ),
                          ),
                        );
                      },
                      icon: const Icon(
                        Icons.notifications_none,
                        color: Color(0xFF673AB7),
                      ),
                    ),
                    if (naoLidas > 0)
                      Positioned(
                        right: 6,
                        top: 6,
                        child: CircleAvatar(
                          radius: 9,
                          backgroundColor: Colors.red,
                          child: Text(
                            naoLidas > 9 ? '9+' : '$naoLidas',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
      body: IndexedStack(
        index: itemSelecionado,
        children: [
          construirPaginaInicial(),
          construirPaginaBusca(),
          construirPaginaMensagens(),
          construirPaginaPerfil(),
        ],
      ),
      floatingActionButton: itemSelecionado == 0
          ? FloatingActionButton.extended(
              onPressed: abrirCadastro,
              backgroundColor: const Color(0xFF4CAF50),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Anunciar'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: itemSelecionado,
        onDestinationSelected: (indice) {
          setState(() => itemSelecionado = indice);
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Início',
          ),
          const NavigationDestination(
            icon: Icon(Icons.search),
            label: 'Buscar',
          ),
          NavigationDestination(
            icon: _iconeMensagensComBadge(),
            selectedIcon: _iconeMensagensComBadge(),
            label: 'Mensagens',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}

class Anuncio {
  final String id;
  final String titulo;
  final String descricao;
  final String categoria;
  final String condicao;
  final String tipo;
  final String preco;
  final String local;
  final String campus;
  final String status;
  final IconData icone;
  final Color cor;
  final String imagemUrl;
  final Uint8List? fotoBytes;
  final List<Uint8List> fotosBytes;
  final List<String> fotosBase64;
  final String vendedorId;
  final String vendedorEmail;
  final DateTime? criadoEm;

  Anuncio({
    this.id = '',
    required this.titulo,
    this.descricao = '',
    required this.categoria,
    this.condicao = '',
    required this.tipo,
    required this.preco,
    required this.local,
    this.campus = '',
    this.status = 'disponivel',
    required this.icone,
    required this.cor,
    this.imagemUrl = '',
    this.fotoBytes,
    this.fotosBytes = const [],
    this.fotosBase64 = const [],
    this.vendedorId = '',
    this.vendedorEmail = '',
    this.criadoEm,
  });
}
