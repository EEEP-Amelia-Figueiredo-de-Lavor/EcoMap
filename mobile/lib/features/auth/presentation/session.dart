import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../data/auth_repository.dart';
import '../domain/user.dart';

enum SessionStatus { loading, signedOut, signedIn }

class SessionState {
  const SessionState({
    required this.status,
    this.user,
    this.flash,
    this.justRegistered = false,
  });

  final SessionStatus status;
  final AppUser? user;

  /// Mensagem mostrada no login (sessão expirada, senha alterada etc.).
  final String? flash;

  /// Logo após o cadastro, o app leva à verificação de e-mail.
  final bool justRegistered;

  bool get signedIn => status == SessionStatus.signedIn && user != null;
}

/// Sessão do app: token no armazenamento seguro, usuário atual e expiração.
class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() {
    final api = ref.read(apiClientProvider);
    api.onUnauthorized = _expire;
    Future.microtask(_restore);
    return const SessionState(status: SessionStatus.loading);
  }

  Future<void> _restore() async {
    final token = await ref.read(tokenStoreProvider).read();
    if (token == null) {
      state = const SessionState(status: SessionStatus.signedOut);
      return;
    }
    ref.read(apiClientProvider).token = token;
    try {
      final user = await ref.read(authRepositoryProvider).me();
      state = SessionState(status: SessionStatus.signedIn, user: user);
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await _clearToken();
        state = const SessionState(status: SessionStatus.signedOut);
      } else {
        // Sem conexão: mantém o token e mostra o login com o aviso; ao
        // entrar de novo a sessão é recriada.
        state = SessionState(
          status: SessionStatus.signedOut,
          flash: e.userMessage,
        );
      }
    }
  }

  Future<void> _clearToken() async {
    ref.read(apiClientProvider).token = null;
    await ref.read(tokenStoreProvider).clear();
  }

  Future<void> signIn(
    String token,
    AppUser user, {
    bool justRegistered = false,
  }) async {
    ref.read(apiClientProvider).token = token;
    await ref.read(tokenStoreProvider).write(token);
    state = SessionState(
      status: SessionStatus.signedIn,
      user: user,
      justRegistered: justRegistered,
    );
  }

  void updateUser(AppUser user) {
    if (!state.signedIn) return;
    state = SessionState(
      status: SessionStatus.signedIn,
      user: user,
      justRegistered: state.justRegistered && !user.emailVerified,
    );
  }

  void finishRegistrationFlow() {
    if (!state.signedIn) return;
    state = SessionState(status: SessionStatus.signedIn, user: state.user);
  }

  Future<AppUser?> refreshUser() async {
    if (!state.signedIn) return null;
    final user = await ref.read(authRepositoryProvider).me();
    updateUser(user);
    return user;
  }

  /// Sai da conta. [callApi] revoga o token no servidor.
  Future<void> signOut({String? message, bool callApi = true}) async {
    if (callApi && ref.read(apiClientProvider).token != null) {
      try {
        await ref.read(authRepositoryProvider).logout();
      } catch (_) {}
    }
    await _clearToken();
    state = SessionState(status: SessionStatus.signedOut, flash: message);
  }

  void _expire() {
    if (state.status != SessionStatus.signedIn) return;
    final wasAdmin = state.user?.isAdmin ?? false;
    signOut(
      callApi: false,
      message: wasAdmin
          ? 'Por segurança, sua sessão de administrador expirou. Entre de novo.'
          : ApiException.sessionExpiredMessage,
    );
  }

  void clearFlash() {
    if (state.flash == null) return;
    state = SessionState(status: state.status, user: state.user);
  }
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(
  SessionController.new,
);
