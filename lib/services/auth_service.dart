import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Enum untuk status autentikasi
enum AuthState { unknown, authenticated, unauthenticated }

class AuthService with ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  AuthState _authState = AuthState.unknown;
  User? _user;
  String? _role;

  User? get user => _user;
  String? get role => _role;
  AuthState get authState => _authState;

  AuthService() {
    _init();
  }

  // Inisialisasi: periksa sesi yang ada
  Future<void> _init() async {
    // Coba muat peran dari cache dulu
    _role = await _loadRoleFromCache();

    // Dengarkan perubahan status auth
    _auth.authStateChanges().listen((User? user) async {
      if (user == null) {
        // Pengguna logout
        _user = null;
        _role = null;
        _authState = AuthState.unauthenticated;
        await _clearCache();
      } else {
        // Pengguna login
        _user = user;
        // Coba ambil peran dari Firestore
        await _fetchUserRole(user.uid);
        _authState = AuthState.authenticated;
      }
      notifyListeners();
    });
  }

  // Ambil data peran dari Firestore
  Future<void> _fetchUserRole(String uid) async {
    try {
      DocumentSnapshot doc = await _db.collection('users').doc(uid).get();
      if (doc.exists) {
        _role = (doc.data() as Map<String, dynamic>)['role'];
        await _saveRoleToCache(_role);
      } else {
        // Dokumen user tidak ada, ini masalah
        _role = null;
      }
    } catch (e) {
      _role = null; // Gagal mengambil peran
    }
  }

  // Logika login
  Future<String> signIn(String email, String password) async {
    try {
      UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Ambil peran setelah login
      await _fetchUserRole(userCredential.user!.uid);

      if (_role == null) {
        // Jika peran tidak ditemukan, logout paksa
        await signOut();
        return Future.error("Data peran pengguna tidak ditemukan.");
      }

      notifyListeners();
      return _role!; // Kembalikan peran untuk redirect
    } on FirebaseAuthException catch (e) {
      return Future.error(_handleAuthError(e));
    } catch (e) {
      return Future.error("Terjadi kesalahan: ${e.toString()}");
    }
  }

  // Logika logout
  Future<void> signOut() async {
    await _auth.signOut();
    _user = null;
    _role = null;
    _authState = AuthState.unauthenticated;
    await _clearCache();
    notifyListeners();
  }

  // Simpan peran ke cache (shared_preferences)
  Future<void> _saveRoleToCache(String? role) async {
    if (!kIsWeb) return; // Hanya untuk web
    try {
      final prefs = await SharedPreferences.getInstance();
      if (role == null) {
        await prefs.remove('user_role');
      } else {
        await prefs.setString('user_role', role);
      }
    } catch (e) {
      // Gagal menyimpan cache tidak fatal
    }
  }

  // Muat peran dari cache
  Future<String?> _loadRoleFromCache() async {
    if (!kIsWeb) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('user_role');
    } catch (e) {
      return null;
    }
  }

  // Hapus cache
  Future<void> _clearCache() async {
    if (!kIsWeb) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('user_role');
    } catch (e) {
      //
    }
  }

  // Handle pesan error
  String _handleAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email atau password salah.';
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'user-disabled':
        return 'Akun ini telah dinonaktifkan.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba lagi nanti.';
      default:
        return 'Terjadi kesalahan. Coba lagi.';
    }
  }
}
