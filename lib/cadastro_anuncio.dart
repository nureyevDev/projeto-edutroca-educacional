import 'package:flutter/material.dart';

class CadastroAnuncioScreen extends StatefulWidget {
  const CadastroAnuncioScreen({super.key});

  @override
  State<CadastroAnuncioScreen> createState() =>
      _CadastroAnuncioScreenState();
}

class _CadastroAnuncioScreenState
    extends State<CadastroAnuncioScreen> {
  final _formKey = GlobalKey<FormState>();

  final nomeController = TextEditingController();
  final descricaoController = TextEditingController();
  final precoController = TextEditingController();

  String? categoriaSelecionada;
  String? condicaoSelecionada;
  String tipoAnuncio = 'Venda';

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

  void publicarAnuncio() {
    if (!_formKey.currentState!.validate()) {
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

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Anúncio publicado com sucesso!'),
        backgroundColor: Color(0xFF4CAF50),
      ),
    );

    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) {
        Navigator.pop(context);
      }
    });
  }

  void selecionarFoto() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'A seleção de fotos será adicionada na próxima etapa.',
        ),
      ),
    );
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
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Divulgue um material para outros estudantes',
                style: TextStyle(
                  color: Color(0xFF666666),
                  fontSize: 14,
                ),
              ),

              const SizedBox(height: 22),

              const Text(
                'Fotos do material',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              GestureDetector(
                onTap: selecionarFoto,
                child: Container(
                  width: double.infinity,
                  height: 145,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFD8D8D8),
                      width: 1.5,
                    ),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_a_photo_outlined,
                        size: 38,
                        color: Color(0xFF673AB7),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Adicionar fotos',
                        style: TextStyle(
                          color: Color(0xFF673AB7),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Mostre as condições do material',
                        style: TextStyle(
                          color: Color(0xFF888888),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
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
                dica: 'Descreva o material, tamanho, edição ou detalhes importantes',
                controller: descricaoController,
                icone: Icons.description_outlined,
                maxLinhas: 4,
                validator: (valor) {
                  if (valor == null || valor.trim().isEmpty) {
                    return 'Informe uma descrição';
                  }
                  if (valor.trim().length < 10) {
                    return 'Escreva uma descrição mais detalhada';
                  }
                  return null;
                },
              ),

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
                runSpacing: 8,
                children: [
                  tipoChip('Venda', Icons.sell_outlined),
                  tipoChip('Troca', Icons.sync_alt),
                  tipoChip('Doação', Icons.volunteer_activism_outlined),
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
                    if (tipoAnuncio == 'Venda' &&
                        (valor == null || valor.trim().isEmpty)) {
                      return 'Informe o preço';
                    }
                    return null;
                  },
                ),

              const SizedBox(height: 28),

              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: publicarAnuncio,
                  icon: const Icon(Icons.publish_outlined),
                  label: const Text(
                    'Publicar anúncio',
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
            prefixIcon: Padding(
              padding: EdgeInsets.only(
                bottom: maxLinhas > 1 ? 58 : 0,
              ),
              child: Icon(
                icone,
                color: const Color(0xFF673AB7),
              ),
            ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: Color(0xFFE0E0E0),
              ),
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
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: Colors.red,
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
          value: valor,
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
              borderSide: const BorderSide(
                color: Color(0xFFE0E0E0),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: Color(0xFFE0E0E0),
              ),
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
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) {
        setState(() {
          tipoAnuncio = tipo;
        });
      },
    );
  }
}