import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_api.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/logic/cubit/book_cubit.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_auth.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_link_store.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_models.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_sync.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_token_store.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/resources/repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum BookwyrmSyncStatus { signedOut, signingIn, idle, syncing }

class BookwyrmSyncState extends Equatable {
  final BookwyrmSyncStatus status;
  final String instance;
  final BookwyrmAccount? account;
  final DateTime? lastSync;
  final bool syncReviews;
  final bool syncOnStart;
  final int progressDone;
  final int progressTotal;
  final SyncResult? lastResult;
  final String? error;

  const BookwyrmSyncState({
    this.status = BookwyrmSyncStatus.signedOut,
    this.instance = BookwyrmConfig.defaultInstance,
    this.account,
    this.lastSync,
    this.syncReviews = false,
    this.syncOnStart = false,
    this.progressDone = 0,
    this.progressTotal = 0,
    this.lastResult,
    this.error,
  });

  bool get signedIn => account != null;

  BookwyrmSyncState copyWith({
    BookwyrmSyncStatus? status,
    String? instance,
    BookwyrmAccount? Function()? account,
    DateTime? Function()? lastSync,
    bool? syncReviews,
    bool? syncOnStart,
    int? progressDone,
    int? progressTotal,
    SyncResult? Function()? lastResult,
    String? Function()? error,
  }) {
    return BookwyrmSyncState(
      status: status ?? this.status,
      instance: instance ?? this.instance,
      account: account != null ? account() : this.account,
      lastSync: lastSync != null ? lastSync() : this.lastSync,
      syncReviews: syncReviews ?? this.syncReviews,
      syncOnStart: syncOnStart ?? this.syncOnStart,
      progressDone: progressDone ?? this.progressDone,
      progressTotal: progressTotal ?? this.progressTotal,
      lastResult: lastResult != null ? lastResult() : this.lastResult,
      error: error != null ? error() : this.error,
    );
  }

  @override
  List<Object?> get props => [
        status,
        instance,
        account?.id,
        account?.handle,
        lastSync,
        syncReviews,
        syncOnStart,
        progressDone,
        progressTotal,
        lastResult,
        error,
      ];
}

/// The Openreads library seen through the app's repository.
class RepositoryLibrary implements LocalLibrary {
  final Repository repository;

  RepositoryLibrary([Repository? repository])
      : repository = repository ?? Repository();

  @override
  Future<List<Book>> allBooks() => repository.getAllBooks();

  @override
  Future<int> insert(Book book) => repository.insertBook(book);

  @override
  Future<void> update(Book book) async => repository.updateBook(book);

  @override
  Future<void> setCover(Book book, Uint8List bytes) async {
    await File('${appDocumentsDirectory.path}/${book.id}.jpg')
        .writeAsBytes(bytes);
    final blurHash = await createBlurHash(bytes);
    final current = await repository.getBook(book.id!) ?? book;
    await repository
        .updateBook(current.copyWith(hasCover: true, blurHash: blurHash));
  }
}

/// Optional BookWyrm sync. Off until the user signs in; nothing here touches
/// the network before that.
class BookwyrmSyncCubit extends Cubit<BookwyrmSyncState>
    with WidgetsBindingObserver {
  static const _instanceKey = 'bookwyrm_instance';
  static const _accountKey = 'bookwyrm_account';
  static const _lastSyncKey = 'bookwyrm_last_sync';
  static const _reviewsKey = 'bookwyrm_sync_reviews';
  static const _onStartKey = 'bookwyrm_sync_on_start';

  final BookwyrmTokenStore tokenStore;
  BookLinkStore? _links;

  /// Wait this long after the last local edit before an automatic sync.
  static const editDelay = Duration(seconds: 15);

  /// Opening or returning to the app syncs only if the last sync is older
  /// than this.
  static const openInterval = Duration(minutes: 5);

  StreamSubscription<void>? _edits;
  Timer? _editTimer;

  BookwyrmSyncCubit({BookwyrmTokenStore? tokenStore})
      : tokenStore = tokenStore ?? SecureBookwyrmTokenStore(),
        super(const BookwyrmSyncState()) {
    WidgetsBinding.instance.addObserver(this);
    _edits = BookCubit.localEdits.stream.listen((_) {
      if (!_autoSyncReady) return;
      _editTimer?.cancel();
      _editTimer = Timer(editDelay, _autoSync);
    });
  }

  /// Automatic sync runs only after the user did the first sync by hand
  /// (which asks for confirmation) and turned automatic sync on.
  bool get _autoSyncReady =>
      state.signedIn && state.syncOnStart && state.lastSync != null;

  Future<void> _autoSync() async {
    if (!_autoSyncReady || state.status == BookwyrmSyncStatus.syncing) return;
    final connectivity = await Connectivity().checkConnectivity();
    if (connectivity.every((c) => c == ConnectivityResult.none)) return;
    await sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _syncIfStale();
  }

  /// Automatic sync on opening the app: skipped if it synced recently.
  Future<void> _syncIfStale() async {
    if (!_autoSyncReady) return;
    final last = state.lastSync;
    if (last != null && DateTime.now().difference(last) < openInterval) {
      return;
    }
    await _autoSync();
  }

  @override
  Future<void> close() {
    WidgetsBinding.instance.removeObserver(this);
    _edits?.cancel();
    _editTimer?.cancel();
    return super.close();
  }

  /// Sign-in uses a custom-scheme redirect (openreads://oauth), which
  /// flutter_web_auth_2 supports on Android and iOS; on Linux and Windows it
  /// needs a localhost redirect, which v1 does not register.
  static bool get platformSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  BookLinkStore get links =>
      _links ??= SqliteBookLinkStore(appDocumentsDirectory.path);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final accountJson = prefs.getString(_accountKey);
    final lastSync = prefs.getString(_lastSyncKey);
    emit(state.copyWith(
      instance: prefs.getString(_instanceKey) ?? BookwyrmConfig.defaultInstance,
      account: () => accountJson != null
          ? BookwyrmAccount.fromJson(
              jsonDecode(accountJson) as Map<String, dynamic>)
          : null,
      lastSync: () => lastSync != null ? DateTime.tryParse(lastSync) : null,
      syncReviews: prefs.getBool(_reviewsKey) ?? false,
      syncOnStart: prefs.getBool(_onStartKey) ?? false,
      status: accountJson != null
          ? BookwyrmSyncStatus.idle
          : BookwyrmSyncStatus.signedOut,
    ));
  }

  /// Called once at start-up: syncs only if the user turned that on.
  Future<void> syncOnStartIfEnabled() async {
    await load();
    await _syncIfStale();
  }

  HttpBookwyrmApi _api(String instance) =>
      HttpBookwyrmApi(instance: instance, tokenStore: tokenStore);

  /// Returns null on success, or an error message.
  Future<String?> signIn(String instanceInput) async {
    final instance = normalizeInstanceUrl(instanceInput);
    if (instance == null) return 'invalid_instance';

    emit(state.copyWith(
        status: BookwyrmSyncStatus.signingIn, error: () => null));
    try {
      final oauth = BookwyrmOAuth(instance: instance);
      final pkce = PkcePair.generate();
      final stateParam = randomState();
      final redirect = await FlutterWebAuth2.authenticate(
        url: oauth.authorizeUrl(pkce: pkce, state: stateParam).toString(),
        callbackUrlScheme: BookwyrmConfig.callbackScheme,
      );
      final code = oauth.codeFromRedirect(redirect, stateParam);
      final tokens = await oauth.exchangeCode(code, pkce);
      await tokenStore.write(tokens);

      final account = await _api(instance).me();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_instanceKey, instance);
      await prefs.setString(_accountKey, jsonEncode(account.toJson()));
      await prefs.remove(_lastSyncKey);
      await links.clear();

      emit(state.copyWith(
        status: BookwyrmSyncStatus.idle,
        instance: instance,
        account: () => account,
        lastSync: () => null,
        lastResult: () => null,
      ));
      return null;
    } catch (e) {
      await tokenStore.clear();
      final message = _describe(e);
      emit(state.copyWith(
          status: BookwyrmSyncStatus.signedOut, error: () => message));
      return message;
    }
  }

  Future<void> signOut() async {
    final tokens = await tokenStore.read();
    if (tokens != null) {
      final oauth = BookwyrmOAuth(instance: state.instance);
      if (tokens.refreshToken != null) await oauth.revoke(tokens.refreshToken!);
      await oauth.revoke(tokens.accessToken);
    }
    await tokenStore.clear();
    await links.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_accountKey);
    await prefs.remove(_lastSyncKey);
    emit(BookwyrmSyncState(
      instance: state.instance,
      syncReviews: state.syncReviews,
      syncOnStart: state.syncOnStart,
    ));
  }

  Future<void> setSyncReviews(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_reviewsKey, value);
    emit(state.copyWith(syncReviews: value));
  }

  Future<void> setSyncOnStart(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onStartKey, value);
    emit(state.copyWith(syncOnStart: value));
  }

  Future<SyncResult?> sync() async {
    if (!state.signedIn || state.status == BookwyrmSyncStatus.syncing) {
      return null;
    }
    emit(state.copyWith(
      status: BookwyrmSyncStatus.syncing,
      progressDone: 0,
      progressTotal: 0,
      error: () => null,
    ));
    try {
      final engine = BookwyrmSyncEngine(
        api: _api(state.instance),
        library: RepositoryLibrary(),
        links: links,
        syncReviews: state.syncReviews,
      );
      final result = await engine.run(
        lastSync: state.lastSync,
        onProgress: (done, total) =>
            emit(state.copyWith(progressDone: done, progressTotal: total)),
      );

      if (result.completedAt != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
            _lastSyncKey, result.completedAt!.toUtc().toIso8601String());
      }
      bookCubit.getAllBooksByStatus();
      bookCubit.getAllBooks();

      emit(state.copyWith(
        status: BookwyrmSyncStatus.idle,
        lastSync: () => result.completedAt ?? state.lastSync,
        lastResult: () => result,
      ));
      return result;
    } on BookwyrmSignedOutException {
      await signOut();
      emit(state.copyWith(error: () => 'session_expired'));
      return null;
    } catch (e) {
      emit(state.copyWith(
          status: BookwyrmSyncStatus.idle, error: () => _describe(e)));
      return null;
    }
  }

  /// Short, token-free description of an error for the UI.
  String _describe(Object e) {
    if (e is BookwyrmApiException) return e.toString();
    if (e is BookwyrmAuthException) return e.toString();
    if (e is SocketException) return 'network_error';
    if (e is PlatformException) {
      return e.code == 'CANCELED' ? 'canceled' : (e.message ?? e.code);
    }
    final text = e.toString();
    return text.length > 200 ? text.substring(0, 200) : text;
  }
}
