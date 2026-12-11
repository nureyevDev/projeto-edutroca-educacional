import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'campi.dart';

class CadastroUsuarioScreen extends StatefulWidget {
  const CadastroUsuarioScreen({super.key});

  @override
  State<CadastroUsuarioScreen> createState() => _CadastroUsuarioScreenState();
}

class _CadastroUsuarioScreenState extends State<CadastroUsuarioScreen> {
  final nomeController = TextEditingController();
  final sobrenomeController = TextEditingController();
  String? campusSelecionado;
  final emailController = TextEditingController();
  final senhaController = TextEditingController();
  final confirmarSenhaController = TextEditingController();

  bool mostrarSenha = false;
  bool mostrarConfirmacao = false;
  bool carregando = false;

  @override
  void dispose() {
    nomeController.dispose();
    sobrenomeController.dispose();
    emailController.dispose();
    senhaController.dispose();
    confirmarSenhaController.dispose();
    super.dispose();
  }

  Future<void> cadastrar() async {
    final nome = nomeController.text.trim();
    final sobrenome = sobrenomeController.text.trim();
    final campus = campusSelecionado ?? '';
    final email = emailController.text.trim();
    final senha = senhaController.text;
    final confirmacao = confirmarSenhaController.text;

    if ([nome, sobrenome, campus, email, senha, confirmacao]
        .any((valor) => valor.isEmpty)) {
      mostrarMensagem('Preencha todos os campos.', erro: true);
      return;
    }

    if (senha.length < 6) {
      mostrarMensagem('A senha precisa ter pelo menos 6 caracteres.', erro: true);
      return;
    }

    if (senha != confirmacao) {
      mostrarMensagem('As senhas não são iguais.', erro: true);
      return;
    }

    setState(() => carregando = true);

    try {
      final credencial = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email, password: senha);
      final usuario = credencial.user!;
      final nomeCompleto = '$nome $sobrenome';

      await usuario.updateDisplayName(nomeCompleto);
      await FirebaseFirestore.instance.collection('usuarios').doc(usuario.uid).set({
        'uid': usuario.uid,
        'nome': nome,
        'sobrenome': sobrenome,
        'nomeCompleto': nomeCompleto,
        'endereco': 'Campus $campus',
        'campus': campus,
        'email': email,
        'criadoEm': FieldValue.serverTimestamp(),
        'atualizadoEm': FieldValue.serverTimestamp(),
      });

      // Perfil público: só nome, foto e campus. E-mail e endereço
      // ficam apenas no documento privado acima.
      await FirebaseFirestore.instance.collection('perfis').doc(usuario.uid).set({
        'nomeCompleto': nomeCompleto,
        'campus': campus,
        'criadoEm': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Conta criada com sucesso!'),
          backgroundColor: Color(0xFF4CAF50),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 700));
      if (mounted) Navigator.pop(context);
    } on FirebaseAuthException catch (erro) {
      if (!mounted) return;
      var mensagem = 'Não foi possível criar a conta.';
      switch (erro.code) {
        case 'email-already-in-use':
          mensagem = 'Este e-mail já está cadastrado.';
          break;
        case 'invalid-email':
          mensagem = 'Digite um e-mail válido.';
          break;
        case 'weak-password':
          mensagem = 'A senha precisa ter pelo menos 6 caracteres.';
          break;
        case 'network-request-failed':
          mensagem = 'Verifique sua conexão com a internet.';
          break;
      }
      mostrarMensagem(mensagem, erro: true);
    } catch (erro) {
      if (mounted) mostrarMensagem('Erro ao salvar seus dados: $erro', erro: true);
    } finally {
      if (mounted) setState(() => carregando = false);
    }
  }

  void mostrarMensagem(String mensagem, {bool erro = false}) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensagem),
        backgroundColor: erro ? Colors.red : const Color(0xFF4CAF50),
      ),
    );
  }

  InputDecoration decoracao(String dica, IconData icone) => InputDecoration(
        hintText: dica,
        prefixIcon: Icon(icone, color: const Color(0xFF673AB7)),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF673AB7), width: 2),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F8F8),
      appBar: AppBar(
        title: const Text('Criar conta', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFFF8F8F8),
        foregroundColor: const Color(0xFF673AB7),
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset('assets/logo_edutroca_transparente.png', width: 150, height: 110),
                  const SizedBox(height: 10),
                  const Text('Crie sua conta no EduTroca', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF673AB7), fontSize: 26, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 26),
                  TextField(controller: nomeController, decoration: decoracao('Nome', Icons.person_outline)),
                  const SizedBox(height: 14),
                  TextField(controller: sobrenomeController, decoration: decoracao('Sobrenome', Icons.person_outline)),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: campusSelecionado,
                    isExpanded: true,
                    menuMaxHeight: 320,
                    hint: const Text('Selecione seu campus'),
                    decoration: decoracao('Campus', Icons.school_outlined),
                    items: listaCampi
                        .map((campus) => DropdownMenuItem<String>(
                              value: campus,
                              child: Text(campus),
                            ))
                        .toList(),
                    onChanged: carregando
                        ? null
                        : (valor) =>
                            setState(() => campusSelecionado = valor),
                  ),
                  const SizedBox(height: 14),
                  TextField(controller: emailController, keyboardType: TextInputType.emailAddress, decoration: decoracao('E-mail', Icons.email_outlined)),
                  const SizedBox(height: 14),
                  TextField(
                    controller: senhaController,
                    obscureText: !mostrarSenha,
                    decoration: decoracao('Senha', Icons.lock_outline).copyWith(
                      suffixIcon: IconButton(
                        icon: Icon(mostrarSenha ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: const Color(0xFF673AB7)),
                        onPressed: () => setState(() => mostrarSenha = !mostrarSenha),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: confirmarSenhaController,
                    obscureText: !mostrarConfirmacao,
                    decoration: decoracao('Confirmar senha', Icons.lock_reset_outlined).copyWith(
                      suffixIcon: IconButton(
                        icon: Icon(mostrarConfirmacao ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: const Color(0xFF673AB7)),
                        onPressed: () => setState(() => mostrarConfirmacao = !mostrarConfirmacao),
                      ),
                    ),
                  ),
                  const SizedBox(height: 26),
                  SizedBox(
                    height: 56,
                    child: ElevatedButton(
                      onPressed: carregando ? null : cadastrar,
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF673AB7), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                      child: carregando ? const CircularProgressIndicator(color: Colors.white) : const Text('Criar conta', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  TextButton(onPressed: carregando ? null : () => Navigator.pop(context), child: const Text('Já tenho uma conta. Voltar para o login')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
