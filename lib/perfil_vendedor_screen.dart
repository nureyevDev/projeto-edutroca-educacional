import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import 'avatar_usuario.dart';
import 'chat_service.dart';
import 'foto_ampliada.dart';

/// Página pública do vendedor: só dados públicos — foto, nome,
/// campus, avaliação média e os anúncios disponíveis dele.
/// E-mail e endereço nunca aparecem aqui.
class PerfilVendedorScreen extends StatefulWidget {
  final String vendedorId;
  final void Function(String anuncioId) aoAbrirAnuncio;

  const PerfilVendedorScreen({
    super.key,
    required this.vendedorId,
    required this.aoAbrirAnuncio,
  });

  @override
  State<PerfilVendedorScreen> createState() => _PerfilVendedorScreenState();
}

class _PerfilVendedorScreenState extends State<PerfilVendedorScreen> {
  String nome = 'Vendedor';
  String campus = '';
  Uint8List? fotoBytes;
  double media = 0;
  int totalAvaliacoes = 0;
  bool carregando = true;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final perfil = await FirebaseFirestore.instance
        .collection('perfis')
        .doc(widget.vendedorId)
        .get();
    var dados = perfil.data();
    if (dados == null) {
      try {
        final privado = await FirebaseFirestore.instance
            .collection('usuarios')
            .doc(widget.vendedorId)
            .get();
        dados = privado.data();
      } catch (_) {}
    }
    final avaliacao =
        await ChatService().avaliacaoDoVendedor(widget.vendedorId);
    if (!mounted) return;
    setState(() {
      nome = (dados?['nomeCompleto'] ?? 'Vendedor').toString();
      campus = (dados?['campus'] ?? '').toString();
      final fotoBase64 = (dados?['fotoPerfilBase64'] ?? '').toString();
      if (fotoBase64.isNotEmpty) {
        try {
          fotoBytes = base64Decode(fotoBase64);
        } catch (_) {
          fotoBytes = null;
        }
      }
      media = (avaliacao['media'] as num?)?.toDouble() ?? 0;
      totalAvaliacoes = (avaliacao['total'] as num?)?.toInt() ?? 0;
      carregando = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F8F8),
      appBar: AppBar(
        title: const Text('Perfil do vendedor'),
        backgroundColor: const Color(0xFFF8F8F8),
        foregroundColor: const Color(0xFF673AB7),
        elevation: 0,
      ),
      body: carregando
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Column(
                      children: [
                        GestureDetector(
                          onTap: fotoBytes == null
                              ? null
                              : () => mostrarFotoAmpliada(
                                    context,
                                    fotoBytes!,
                                    titulo: nome,
                                  ),
                          child: AvatarUsuario(
                            uid: widget.vendedorId,
                            radius: 48,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          nome,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (campus.isNotEmpty)
                          Text(
                            'Campus $campus',
                            style: const TextStyle(
                              color: Color(0xFF777777),
                            ),
                          ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star,
                              color: Colors.amber,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              totalAvaliacoes == 0
                                  ? 'Sem avaliações ainda'
                                  : '${media.toStringAsFixed(1)} '
                                      '($totalAvaliacoes '
                                      '${totalAvaliacoes == 1 ? 'avaliação' : 'avaliações'})',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Anúncios deste vendedor',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance
                        .collection('anuncios')
                        .where('vendedorId', isEqualTo: widget.vendedorId)
                        .limit(20)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState ==
                          ConnectionState.waiting) {
                        return const Center(
                          child: CircularProgressIndicator(),
                        );
                      }
                      final docs = (snapshot.data?.docs ?? [])
                          .where(
                            (doc) =>
                                (doc.data()['status'] ?? 'disponivel') !=
                                'concluido',
                          )
                          .toList();
                      if (docs.isEmpty) {
                        return const Text(
                          'Nenhum anúncio disponível no momento.',
                        );
                      }
                      return Column(
                        children: docs.map((doc) {
                          final dados = doc.data();
                          return Card(
                            color: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: ListTile(
                              title: Text(
                                (dados['titulo'] ?? 'Material').toString(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                '${dados['tipo'] ?? ''} • '
                                '${dados['preco'] ?? ''}',
                              ),
                              trailing: const Icon(
                                Icons.chevron_right,
                                color: Color(0xFF673AB7),
                              ),
                              onTap: () => widget.aoAbrirAnuncio(doc.id),
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ],
              ),
            ),
    );
  }
}
