import 'package:flutter/material.dart';
import 'cadastro_anuncio.dart';
import 'chat_service.dart';
import 'conversa_screen.dart';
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
  Set<String> favoritos = {};
  bool notificacoesAtivas = true;

String nomeUsuario = 'Estudante';
String emailUsuario = 'estudante@ifpi.edu.br';
String campusUsuario = 'Meu campus';

  List<Anuncio> anuncios = [
    Anuncio(
      titulo: 'Livro de Cálculo I',
      categoria: 'Livros',
      tipo: 'Venda',
      preco: 'R\$ 35,00',
      local: 'Campus Teresina Central',
      icone: Icons.menu_book,
      cor: const Color(0xFFEDE7F6),
      imagemUrl: 'https://m.media-amazon.com/images/I/91cKINjf9hL._AC_UF1000,1000_QL80_.jpg',
    ),
    Anuncio(
      titulo: 'Jaleco branco',
      categoria: 'Laboratório',
      tipo: 'Troca',
      preco: 'Troca',
      local: 'Campus Teresina Zona Sul',
      icone: Icons.science_outlined,
      cor: const Color(0xFFE8F5E9),
      imagemUrl: 'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcRWk5Qcbixb6XN2HydhVnCWY03MN5_dBYidGIR0w7BUyGheXEd9VHvNC90&s=10',
    ),
    Anuncio(
      titulo: 'Apostila de Química',
      categoria: 'Apostilas',
      tipo: 'Doação',
      preco: 'Doação',
      local: 'Campus Parnaíba',
      icone: Icons.description_outlined,
      cor: const Color(0xFFFFF3E0),
      imagemUrl: 'https://m.media-amazon.com/images/I/71Hj4vjONXL._UF1000,1000_QL80_.jpg',
    ),
    Anuncio(
      titulo: 'Camisa do fardamento',
      categoria: 'Fardamentos',
      tipo: 'Venda',
      preco: 'R\$ 25,00',
      local: 'Campus Floriano',
      icone: Icons.checkroom_outlined,
      cor: const Color(0xFFE3F2FD),
      imagemUrl: 'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcTxu4gNXxiCM5kASQsmzk1niPzv6vXP0px_6gNVU6BYmR5NtEFHK6s-QaUt&s=10',
    ),
  ];

  List<Anuncio> get anunciosFiltrados {
    return anuncios.where((anuncio) {
      final correspondeCategoria = categoriaSelecionada == 'Todos' ||
          anuncio.categoria == categoriaSelecionada;
      final correspondePesquisa = pesquisa.trim().isEmpty ||
          anuncio.titulo.toLowerCase().contains(pesquisa.toLowerCase());
      return correspondeCategoria && correspondePesquisa;
    }).toList();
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
    final resultado = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(
        builder: (context) => const CadastroAnuncioScreen(),
      ),
    );

    if (!mounted || resultado == null) return;

    setState(() {
      final categoria = resultado['categoria'] ?? 'Outros';

      anuncios.insert(
        0,
        Anuncio(
          id: resultado['id'] ?? '',
          titulo: resultado['titulo'] ?? 'Novo material',
          categoria: categoria,
          tipo: resultado['tipo'] ?? 'Doação',
          preco: resultado['preco'] ?? 'Doação',
          local: resultado['local'] ?? 'Meu campus',
          icone: iconeDaCategoria(categoria),
          cor: corDaCategoria(categoria),
          imagemUrl: resultado['imagemUrl'] ?? '',
          vendedorId: resultado['vendedorId'] ?? 'vendedor_demo',
        ),
      );

      categoriaSelecionada = 'Todos';
      pesquisa = '';
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Novo anúncio adicionado à lista!'),
        backgroundColor: Color(0xFF4CAF50),
      ),
    );
  }

  void abrirDadosPessoais() {
    final nomeController = TextEditingController(text: nomeUsuario);
    final emailController = TextEditingController(text: emailUsuario);
    final campusController = TextEditingController(text: campusUsuario);

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Dados pessoais'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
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
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'E-mail',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: campusController,
                  decoration: const InputDecoration(
                    labelText: 'Campus',
                    prefixIcon: Icon(Icons.school_outlined),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                if (nomeController.text.trim().isEmpty ||
                    emailController.text.trim().isEmpty) {
                  return;
                }

                setState(() {
                  nomeUsuario = nomeController.text.trim();
                  emailUsuario = emailController.text.trim();
                  campusUsuario = campusController.text.trim().isEmpty
                      ? 'Meu campus'
                      : campusController.text.trim();
                });

                Navigator.pop(dialogContext);

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Dados atualizados com sucesso.'),
                    backgroundColor: Color(0xFF4CAF50),
                  ),
                );
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );
  }

  void abrirMeusAnuncios() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (context, atualizarModal) {
            return SizedBox(
              height: MediaQuery.of(context).size.height * 0.85,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Meus anúncios',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: anuncios.isEmpty
                          ? const Center(
                              child: Text('Você ainda não publicou anúncios.'),
                            )
                          : ListView.builder(
                              itemCount: anuncios.length,
                              itemBuilder: (context, indice) {
                                final anuncio = anuncios[indice];

                                return Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: ListTile(
                                    leading: _imagemAnuncio(anuncio),
                                    title: Text(anuncio.titulo),
                                    subtitle: Text(
                                      '${anuncio.tipo} • ${anuncio.preco}',
                                    ),
                                    trailing: PopupMenuButton<String>(
                                      onSelected: (opcao) {
                                        if (opcao == 'editar') {
                                          Navigator.pop(modalContext);
                                          editarAnuncio(indice);
                                        }

                                        if (opcao == 'excluir') {
                                          setState(() {
                                            anuncios.removeAt(indice);
                                          });

                                          atualizarModal(() {});

                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Anúncio excluído.',
                                              ),
                                            ),
                                          );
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
      },
    );
  }

  void editarAnuncio(int indice) {
    final anuncio = anuncios[indice];
    final tituloController = TextEditingController(text: anuncio.titulo);
    final precoController = TextEditingController(text: anuncio.preco);

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Editar anúncio'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: tituloController,
                decoration: const InputDecoration(
                  labelText: 'Nome do material',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: precoController,
                decoration: const InputDecoration(
                  labelText: 'Preço ou tipo de oferta',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  anuncios[indice] = Anuncio(
                    titulo: tituloController.text.trim().isEmpty
                        ? anuncio.titulo
                        : tituloController.text.trim(),
                    categoria: anuncio.categoria,
                    tipo: anuncio.tipo,
                    preco: precoController.text.trim().isEmpty
                        ? anuncio.preco
                        : precoController.text.trim(),
                    local: anuncio.local,
                    icone: anuncio.icone,
                    cor: anuncio.cor,
                    imagemUrl: anuncio.imagemUrl,
                  );
                });

                Navigator.pop(dialogContext);

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Anúncio atualizado.'),
                    backgroundColor: Color(0xFF4CAF50),
                  ),
                );
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );
  }

  void abrirFavoritos() {
    final anunciosFavoritos = anuncios
        .where((anuncio) => favoritos.contains(anuncio.titulo))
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
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: anunciosFavoritos.isEmpty
                      ? const Center(
                          child: Text(
                            'Você ainda não favoritou nenhum item.',
                          ),
                        )
                      : ListView(
                          children: anunciosFavoritos
                              .map(_cardAnuncio)
                              .toList(),
                        ),
                ),
              ],
            ),
          ),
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
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  SwitchListTile(
                    title: const Text('Receber notificações'),
                    subtitle: const Text(
                      'Avisar sobre mensagens e novos anúncios',
                    ),
                    value: notificacoesAtivas,
                    onChanged: (valor) {
                      atualizarModal(() {
                        notificacoesAtivas = valor;
                      });
                      setState(() {});
                    },
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.logout,
                      color: Colors.red,
                    ),
                    title: const Text('Sair da conta'),
                    onTap: () {
                      Navigator.pop(context);

                      ScaffoldMessenger.of(this.context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'A função de sair será conectada ao Firebase depois.',
                          ),
                        ),
                      );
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

  void abrirDetalhes(Anuncio anuncio) {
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
              _imagemAnuncio(anuncio, largura: double.infinity, altura: 150),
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
              Text('Categoria: ${anuncio.categoria}'),
              Text('Tipo de oferta: ${anuncio.tipo}'),
              Text('Local: ${anuncio.local}'),
              const SizedBox(height: 16),
              Text(
                anuncio.preco,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF4CAF50),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    try {
                      final idAnuncio = anuncio.id.isEmpty
                          ? anuncio.titulo.toLowerCase().replaceAll(' ', '_')
                          : anuncio.id;

                      final conversaId = await ChatService().criarOuAbrirConversa(
                        anuncioId: idAnuncio,
                        tituloAnuncio: anuncio.titulo,
                        vendedorId: anuncio.vendedorId,
                      );

                      if (!context.mounted) return;

                      Navigator.pop(context);

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ConversaScreen(
                            conversaId: conversaId,
                            tituloAnuncio: anuncio.titulo,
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
                  label: const Text('Tenho interesse'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF673AB7),
                    foregroundColor: Colors.white,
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

    return Container(
      width: largura,
      height: altura,
      decoration: BoxDecoration(
        color: anuncio.cor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: imagem.isEmpty
          ? Icon(anuncio.icone, color: const Color(0xFF673AB7), size: 30)
          : ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.network(
                imagem,
                fit: BoxFit.cover,
                errorBuilder: (context, erro, pilha) {
                  return Icon(
                    anuncio.icone,
                    color: const Color(0xFF673AB7),
                    size: 30,
                  );
                },
              ),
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

  Widget _filtrosCategorias() {
    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: ['Todos', 'Livros', 'Apostilas', 'Fardamentos', 'Laboratório']
            .map(
              (categoria) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(categoria),
                  selected: categoriaSelecionada == categoria,
                  selectedColor: const Color(0xFF673AB7),
                  labelStyle: TextStyle(
                    color: categoriaSelecionada == categoria
                        ? Colors.white
                        : const Color(0xFF555555),
                  ),
                  onSelected: (_) {
                    setState(() => categoriaSelecionada = categoria);
                  },
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _cardAnuncio(Anuncio anuncio) {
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
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        anuncio.local,
                        style: const TextStyle(
                          color: Color(0xFF777777),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        anuncio.preco,
                        style: const TextStyle(
                          color: Color(0xFF4CAF50),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Favoritar',
                      icon: Icon(
                        favoritos.contains(anuncio.titulo)
                            ? Icons.favorite
                            : Icons.favorite_border,
                        color: favoritos.contains(anuncio.titulo)
                            ? Colors.red
                            : const Color(0xFF673AB7),
                      ),
                      onPressed: () {
                        setState(() {
                          if (favoritos.contains(anuncio.titulo)) {
                            favoritos.remove(anuncio.titulo);
                          } else {
                            favoritos.add(anuncio.titulo);
                          }
                        });
                      },
                    ),
                    const Icon(
                      Icons.chevron_right,
                      color: Color(0xFF673AB7),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget construirPaginaInicial() {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Olá, estudante!',
              style: TextStyle(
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
            const SizedBox(height: 22),
            const Text(
              'Categorias',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            _filtrosCategorias(),
            const SizedBox(height: 26),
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
            if (anunciosFiltrados.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: Text('Nenhum anúncio encontrado.')),
              )
            else
              ...anunciosFiltrados.map(_cardAnuncio),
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
            const SizedBox(height: 20),
            _filtrosCategorias(),
            const SizedBox(height: 24),
            ...anunciosFiltrados.map(_cardAnuncio),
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

            const CircleAvatar(
              radius: 48,
              backgroundColor: Color(0xFFEDE7F6),
              child: Icon(
                Icons.person,
                size: 56,
                color: Color(0xFF673AB7),
              ),
            ),

            const SizedBox(height: 16),

            Text(
              nomeUsuario,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 6),

            Text(
              emailUsuario,
              style: const TextStyle(
                color: Color(0xFF777777),
              ),
            ),

            const SizedBox(height: 4),

            Text(
              campusUsuario,
              style: const TextStyle(
                color: Color(0xFF777777),
              ),
            ),

            const SizedBox(height: 28),

            _opcaoPerfil(
              icone: Icons.person_outline,
              titulo: 'Dados pessoais',
              subtitulo: 'Edite seu nome, e-mail e campus',
              aoClicar: abrirDadosPessoais,
            ),

            _opcaoPerfil(
              icone: Icons.inventory_2_outlined,
              titulo: 'Meus anúncios',
              subtitulo: '${anuncios.length} anúncios cadastrados',
              aoClicar: abrirMeusAnuncios,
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
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 4,
        ),
        leading: Icon(
          icone,
          color: const Color(0xFF673AB7),
        ),
        title: Text(
          titulo,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(subtitulo),
        trailing: const Icon(Icons.chevron_right),
        onTap: aoClicar,
      ),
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
            IconButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Você não possui novas notificações.'),
                  ),
                );
              },
              icon: const Icon(
                Icons.notifications_none,
                color: Color(0xFF673AB7),
              ),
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
          setState(() {
            itemSelecionado = indice;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Início',
          ),
          NavigationDestination(
            icon: Icon(Icons.search),
            label: 'Buscar',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            label: 'Mensagens',
          ),
          NavigationDestination(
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
  final String categoria;
  final String tipo;
  final String preco;
  final String local;
  final IconData icone;
  final Color cor;
  final String imagemUrl;
  final String vendedorId;

  const Anuncio({
    this.id = '',
    required this.titulo,
    required this.categoria,
    required this.tipo,
    required this.preco,
    required this.local,
    required this.icone,
    required this.cor,
    this.imagemUrl = '',
    this.vendedorId = 'vendedor_demo',
  });
}
