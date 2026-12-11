import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import 'foto_ampliada.dart';

/// Avatar com a foto de perfil salva em base64 em
/// `usuarios/{uid}` (campo `fotoPerfilBase64`).
/// Sem foto, mostra o ícone padrão de pessoa.
class AvatarUsuario extends StatefulWidget {
  final String uid;
  final double radius;

  const AvatarUsuario({
    super.key,
    required this.uid,
    this.radius = 20,
  });

  @override
  State<AvatarUsuario> createState() => _AvatarUsuarioState();
}

class _AvatarUsuarioState extends State<AvatarUsuario> {
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _perfilStream;

  @override
  void initState() {
    super.initState();
    _atualizarStream();
  }

  @override
  void didUpdateWidget(AvatarUsuario oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _atualizarStream();
    }
  }

  void _atualizarStream() {
    // Foto pública fica em perfis/{uid}; o documento antigo em
    // usuarios/{uid} é o fallback para quem ainda não migrou.
    _perfilStream = widget.uid.isEmpty
        ? null
        : FirebaseFirestore.instance
            .collection('perfis')
            .doc(widget.uid)
            .snapshots();
  }

  Widget _avatar(Uint8List? fotoBytes) {
    final avatar = CircleAvatar(
      radius: widget.radius,
      backgroundColor: const Color(0xFFEDE7F6),
      backgroundImage: fotoBytes == null ? null : MemoryImage(fotoBytes),
      child: fotoBytes == null
          ? Icon(
              Icons.person,
              size: widget.radius,
              color: const Color(0xFF673AB7),
            )
          : null,
    );
    if (fotoBytes == null) return avatar;
    return GestureDetector(
      onTap: () => mostrarFotoAmpliada(
        context,
        fotoBytes,
        titulo: 'Foto de perfil',
      ),
      child: avatar,
    );
  }

  @override
  Widget build(BuildContext context) {
    final stream = _perfilStream;
    if (stream == null) return _avatar(null);

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        Uint8List? fotoBytes;
        final fotoBase64 =
            (snapshot.data?.data()?['fotoPerfilBase64'] ?? '').toString();
        if (fotoBase64.isNotEmpty) {
          try {
            fotoBytes = base64Decode(fotoBase64);
          } on FormatException {
            fotoBytes = null;
          }
        }
        return _avatar(fotoBytes);
      },
    );
  }
}
