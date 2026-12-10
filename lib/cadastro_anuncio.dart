import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
class CadastroAnuncioScreen extends StatefulWidget {
  const CadastroAnuncioScreen({super.key});

  @override
  State<CadastroAnuncioScreen> createState() =>
      _CadastroAnuncioScreenState();
}

class _CadastroAnuncioScreenState
    extends State<CadastroAnuncioScreen> {
  final formKey = GlobalKey<FormState>();

  final nomeController = TextEditingController();
  final descricaoController = TextEditingController();
  final precoController = TextEditingController();

  String? categoriaSelecionada;
  String? condicaoSelecionada;
  String tipoAnuncio = 'Venda';

  // Foto guardada em base64 no próprio anúncio (Firestore),
  // sem depender do Firebase Storage/Blaze.
  Uint8List? fotoBytes;
  String? fotoBase64;
  bool publicando = false;

  final categorias = [
    'Livros',
    'Apostilas',
    'Fardamentos',
    'Laboratório',
    'Materiais escolares',
    'Outros',
  ];

  final condicoes = [
    'Novo',
    'Muito bom',
    'Bom',
    'Usado',
  ];

  @override
  void dispose() {
    nomeController.dispose();
    descricaoController.dispose();
    precoController.dispose();
    super.dispose();
  }

Future<void> selecionarFoto() async {
  final foto = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1024,
    maxHeight: 1024,
    imageQuality: 70,
  );
  if (foto == null) return;

  final bytes = await foto.readAsBytes();
  if (!mounted) return;

  // O documento do Firestore tem limite de 1 MiB e o base64
  // aumenta o tamanho em cerca de um terço.
  if (bytes.length > 600 * 1024) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Essa foto ficou muito grande. Tente outra imagem.',
        ),
        backgroundColor: Colors.red,
      ),
    );
    return;
  }

  setState(() {
    fotoBytes = bytes;
    fotoBase64 = base64Encode(bytes);
  });
}

Future<void> publicarAnuncio() async {
  if (publicando) return;
  if (!formKey.currentState!.validate()) {
    return;
  }

  if (tipoAnuncio == 'Venda' &&
      precoController.text.trim().isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Informe o preço do material.'),
        backgroundColor: Colors.red,
      ),
    );
    return;
  }

  final usuarioAtual = FirebaseAuth.instance.currentUser;

  if (usuarioAtual == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Você precisa estar logado para publicar um anúncio.'),
        backgroundColor: Colors.red,
      ),
    );
    return;
  }

  setState(() => publicando = true);

  try {
    final perfil = await FirebaseFirestore.instance
        .collection('usuarios')
        .doc(usuarioAtual.uid)
        .get();
    final dadosPerfil = perfil.data();
    var campus = (dadosPerfil?['campus'] ?? '').toString().trim();
    if (campus.isEmpty) {
      final endereco = (dadosPerfil?['endereco'] ?? '').toString().trim();
      if (endereco.startsWith('Campus ')) {
        campus = endereco.substring('Campus '.length);
      }
    }

    final anuncio = {
      'titulo': nomeController.text.trim(),
      'descricao': descricaoController.text.trim(),
      'categoria': categoriaSelecionada,
      'condicao': condicaoSelecionada,
      'tipo': tipoAnuncio,
      'preco': tipoAnuncio == 'Venda'
          ? 'R\$ ${precoController.text.trim()}'
          : tipoAnuncio,
      'local': campus.isEmpty ? 'Meu campus' : 'Campus $campus',
      'campus': campus,
      'status': 'disponivel',
      if (fotoBase64 != null) 'fotoBase64': fotoBase64,
      'vendedorId': usuarioAtual.uid,
      'vendedorEmail': usuarioAtual.email,
      'criadoEm': FieldValue.serverTimestamp(),
      'atualizadoEm': FieldValue.serverTimestamp(),
    };

    await FirebaseFirestore.instance
      .collection('anuncios')
      .add(anuncio);

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Anúncio publicado com sucesso!'),
        backgroundColor: Colors.green,
      ),
    );

    Navigator.pop(context);

  } catch (erro) {
    if (!mounted) return;
    setState(() => publicando = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Erro ao publicar o anúncio: $erro'),
        backgroundColor: Colors.red,
      ),
    );
  }
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F8F8),
      appBar: AppBar(
        title: const Text(
          'Anunciar material',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFFF8F8F8),
        foregroundColor: const Color(0xFF673AB7),
        elevation: 0,
      ),
      body: Form(
        key: formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Divulgue um material para outros estudantes.',
                style: TextStyle(
                  color: Color(0xFF666666),
                  fontSize: 14,
                ),
              ),

              const SizedBox(height: 24),

              campoTexto(
                titulo: 'Nome do material',
                dica: 'Ex.: Livro de Cálculo I',
                controller: nomeController,
                icone: Icons.menu_book_outlined,
                validator: (valor) {
                  if (valor == null || valor.trim().isEmpty) {
                    return 'Informe o nome do material';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 18),

              campoDropdown(
                titulo: 'Categoria',
                dica: 'Selecione uma categoria',
                valor: categoriaSelecionada,
                itens: categorias,
                icone: Icons.category_outlined,
                aoAlterar: (valor) {
                  setState(() {
                    categoriaSelecionada = valor;
                  });
                },
              ),

              const SizedBox(height: 18),

              campoTexto(
                titulo: 'Descrição',
                dica: 'Descreva o material',
                controller: descricaoController,
                icone: Icons.description_outlined,
                maxLinhas: 4,
                validator: (valor) {
                  if (valor == null || valor.trim().isEmpty) {
                    return 'Informe uma descrição';
                  }

                  if (valor.trim().length < 10) {
                    return 'Digite uma descrição mais detalhada';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 18),

              campoFoto(),

              const SizedBox(height: 18),

              campoDropdown(
                titulo: 'Condição do material',
                dica: 'Selecione a condição',
                valor: condicaoSelecionada,
                itens: condicoes,
                icone: Icons.star_border,
                aoAlterar: (valor) {
                  setState(() {
                    condicaoSelecionada = valor;
                  });
                },
              ),

              const SizedBox(height: 24),

              const Text(
                'Tipo de oferta',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              Wrap(
                spacing: 8,
                children: [
                  tipoChip('Venda', Icons.sell_outlined),
                  tipoChip('Troca', Icons.sync_alt),
                  tipoChip(
                    'Doação',
                    Icons.volunteer_activism_outlined,
                  ),
                ],
              ),

              const SizedBox(height: 18),

              if (tipoAnuncio == 'Venda')
                campoTexto(
                  titulo: 'Preço',
                  dica: 'Ex.: 35,00',
                  controller: precoController,
                  icone: Icons.attach_money,
                  teclado: TextInputType.number,
                  validator: (valor) {
                    if (valor == null || valor.trim().isEmpty) {
                      return 'Informe o preço';
                    }
                    return null;
                  },
                ),

              const SizedBox(height: 30),

              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: publicando ? null : publicarAnuncio,
                  icon: const Icon(Icons.publish_outlined),
                  label: Text(
                    publicando ? 'Publicando...' : 'Publicar anúncio',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF673AB7),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget campoFoto() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Foto do material (opcional)',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: selecionarFoto,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: double.infinity,
            height: 180,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE0E0E0)),
            ),
            child: fotoBytes == null
                ? const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_photo_alternate_outlined,
                        size: 40,
                        color: Color(0xFF673AB7),
                      ),
                      SizedBox(height: 8),
                      Text('Toque para escolher uma foto'),
                    ],
                  )
                : ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.memory(
                      fotoBytes!,
                      fit: BoxFit.cover,
                    ),
                  ),
          ),
        ),
        if (fotoBytes != null)
          Row(
            children: [
              TextButton.icon(
                onPressed: selecionarFoto,
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Trocar foto'),
              ),
              TextButton.icon(
                onPressed: () {
                  setState(() {
                    fotoBytes = null;
                    fotoBase64 = null;
                  });
                },
                icon: const Icon(Icons.delete_outline),
                label: const Text('Remover'),
              ),
            ],
          ),
      ],
    );
  }

  Widget campoTexto({
    required String titulo,
    required String dica,
    required TextEditingController controller,
    required IconData icone,
    String? Function(String?)? validator,
    TextInputType? teclado,
    int maxLinhas = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: teclado,
          maxLines: maxLinhas,
          validator: validator,
          decoration: InputDecoration(
            hintText: dica,
            prefixIcon: Icon(
              icone,
              color: const Color(0xFF673AB7),
            ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: Color(0xFFE0E0E0),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: Color(0xFF673AB7),
                width: 2,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget campoDropdown({
    required String titulo,
    required String dica,
    required String? valor,
    required List<String> itens,
    required IconData icone,
    required ValueChanged<String?> aoAlterar,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: valor,
          hint: Text(dica),
          validator: (valor) {
            if (valor == null || valor.isEmpty) {
              return 'Selecione uma opção';
            }
            return null;
          },
          onChanged: aoAlterar,
          decoration: InputDecoration(
            prefixIcon: Icon(
              icone,
              color: const Color(0xFF673AB7),
            ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          items: itens.map((item) {
            return DropdownMenuItem<String>(
              value: item,
              child: Text(item),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget tipoChip(String tipo, IconData icone) {
    final selecionado = tipoAnuncio == tipo;

    return ChoiceChip(
      label: Text(tipo),
      avatar: Icon(
        icone,
        size: 18,
        color: selecionado
            ? Colors.white
            : const Color(0xFF673AB7),
      ),
      selected: selecionado,
      selectedColor: const Color(0xFF673AB7),
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        color: selecionado
            ? Colors.white
            : const Color(0xFF555555),
      ),
      onSelected: (_) {
        setState(() {
          tipoAnuncio = tipo;
        });
      },
    );
  }
}