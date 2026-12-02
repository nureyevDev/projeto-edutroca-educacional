import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class CadastroUsuarioScreen extends StatefulWidget {
  const CadastroUsuarioScreen({super.key});

  @override
  State<CadastroUsuarioScreen> createState() => _CadastroUsuarioScreenState();
}

class _CadastroUsuarioScreenState extends State<CadastroUsuarioScreen> {
  final emailController = TextEditingController();
  final senhaController = TextEditingController();
  final confirmarSenhaController = TextEditingController();

  bool mostrarSenha = false;
  bool mostrarConfirmacao = false;
  bool carregando = false;

  @override
  void dispose() {
    emailController.dispose();
    senhaController.dispose();
    confirmarSenhaController.dispose();
    super.dispose();
  }

  Future<void> cadastrar() async {
    final email = emailController.text.trim();
    final senha = senhaController.text;
    final confirmacao = confirmarSenhaController.text;

    if (email.isEmpty || senha.isEmpty || confirmacao.isEmpty) {
      mostrarMensagem('Preencha todos os campos.', erro: true);
      return;
    }

    if (senha.length < 6) {
      mostrarMensagem(
        'A senha precisa ter pelo menos 6 caracteres.',
        erro: true,
      );
      return;
    }

    if (senha != confirmacao) {
      mostrarMensagem('As senhas não são iguais.', erro: true);
      return;
    }

    setState(() => carregando = true);

    try {
      await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: senha,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Conta criada com sucesso!'),
          backgroundColor: Color(0xFF4CAF50),
        ),
      );

      await Future.delayed(const Duration(milliseconds: 700));

      if (!mounted) return;
      Navigator.pop(context);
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
    } catch (_) {
      if (!mounted) return;
      mostrarMensagem('Ocorreu um erro inesperado.', erro: true);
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

  InputDecoration decoracaoCampo({
    required String dica,
    required IconData icone,
    Widget? sufixo,
  }) {
    return InputDecoration(
      hintText: dica,
      prefixIcon: Icon(icone, color: const Color(0xFF673AB7)),
      suffixIcon: sufixo,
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
        borderSide: const BorderSide(
          color: Color(0xFF673AB7),
          width: 2,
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
          'Criar conta',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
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
                  Image.asset(
                    'assets/logo_edutroca_transparente.png',
                    width: 150,
                    height: 120,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Crie sua conta no EduTroca',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF673AB7),
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Comece a trocar, doar e vender materiais acadêmicos.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF666666)),
                  ),
                  const SizedBox(height: 30),
                  const Text(
                    'E-mail',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: decoracaoCampo(
                      dica: 'Digite seu e-mail',
                      icone: Icons.email_outlined,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Senha',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: senhaController,
                    obscureText: !mostrarSenha,
                    decoration: decoracaoCampo(
                      dica: 'Crie uma senha',
                      icone: Icons.lock_outline,
                      sufixo: IconButton(
                        icon: Icon(
                          mostrarSenha
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: const Color(0xFF673AB7),
                        ),
                        onPressed: () => setState(
                          () => mostrarSenha = !mostrarSenha,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Confirmar senha',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: confirmarSenhaController,
                    obscureText: !mostrarConfirmacao,
                    decoration: decoracaoCampo(
                      dica: 'Digite a senha novamente',
                      icone: Icons.lock_reset_outlined,
                      sufixo: IconButton(
                        icon: Icon(
                          mostrarConfirmacao
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: const Color(0xFF673AB7),
                        ),
                        onPressed: () => setState(
                          () => mostrarConfirmacao = !mostrarConfirmacao,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    height: 56,
                    child: ElevatedButton(
                      onPressed: carregando ? null : cadastrar,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF673AB7),
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: const Color(0xFFB9A5DD),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: carregando
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Criar conta',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: carregando ? null : () => Navigator.pop(context),
                    child: const Text(
                      'Já tenho uma conta. Voltar para o login',
                      style: TextStyle(color: Color(0xFF673AB7)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
