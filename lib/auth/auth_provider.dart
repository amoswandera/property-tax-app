import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:property_tax_app/models/user.dart';
import 'package:property_tax_app/models/user.dart' as user_model;

class AuthProvider extends ChangeNotifier {
  final firebase_auth.FirebaseAuth _auth = firebase_auth.FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  firebase_auth.User? _currentUser;
  user_model.UserModel? _userData;
  bool _isLoading = false;
  String? _errorMessage;

  firebase_auth.User? get currentUser => _currentUser;
  user_model.UserModel? get userData => _userData;
  bool get isAuthenticated => _currentUser != null && _userData != null;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  AuthProvider() {
    _initializeAuth();
  }

  Future<void> _initializeAuth() async {
    _currentUser = _auth.currentUser;
    if (_currentUser != null) {
      await _fetchUserData();
    }
    notifyListeners();
  }

  Future<void> _fetchUserData() async {
    if (_currentUser == null) return;

    try {
      DocumentSnapshot userDoc = await _firestore
          .collection('users')
          .doc(_currentUser!.uid)
          .get();

      if (userDoc.exists) {
        _userData = user_model.UserModel.fromMap(userDoc.data() as Map<String, dynamic>);
      }
    } catch (e) {
      _errorMessage = 'Error fetching user data: $e';
    }
  }

  Future<bool> login(String email, String password) async {
    _setLoading(true);
    _clearError();

    try {
      firebase_auth.UserCredential result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      _currentUser = result.user;
      await _fetchUserData();

      if (_userData != null && _userData!.isActive) {
        await _saveLoginState();
        notifyListeners();
        return true;
      } else {
        await logout();
        _errorMessage = 'Account is not active';
        return false;
      }
    } on firebase_auth.FirebaseAuthException catch (e) {
      _errorMessage = _getErrorMessage(e.code);
      return false;
    } catch (e) {
      _errorMessage = 'Login failed: $e';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> logout() async {
    try {
      await _auth.signOut();
      await _clearLoginState();
      _currentUser = null;
      _userData = null;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Logout failed: $e';
    }
  }

  Future<void> _saveLoginState() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool('is_logged_in', true);
      if (_userData != null) {
        await prefs.setString('user_role', _userData!.role);
        await prefs.setString('district_id', _userData!.districtId ?? '');
      }
    } catch (e) {
      print('Error saving login state: $e');
    }
  }

  Future<void> _clearLoginState() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove('is_logged_in');
      await prefs.remove('user_role');
      await prefs.remove('district_id');
    } catch (e) {
      print('Error clearing login state: $e');
    }
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  String _getErrorMessage(String code) {
    switch (code) {
      case 'user-not-found':
        return 'No user found with this email.';
      case 'wrong-password':
        return 'Incorrect password.';
      case 'invalid-email':
        return 'Invalid email address.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many failed attempts. Try again later.';
      default:
        return 'Login failed. Please try again.';
    }
  }

  bool isAdmin() => _userData?.role == 'admin';
  bool isCollector() => _userData?.role == 'collector';
  String? getDistrictId() => _userData?.districtId;
}
