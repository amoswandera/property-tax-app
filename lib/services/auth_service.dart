import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user.dart';
import 'firestore_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirestoreService _firestoreService = FirestoreService();
  
  // Stream of User object
  Stream<UserModel?> get user {
    return _auth.authStateChanges().asyncMap(_userFromFirebaseUser);
  }

  // Convert Firebase User to our User model
  Future<UserModel?> _userFromFirebaseUser(User? firebaseUser) async {
    if (firebaseUser == null) return null;
    
    // Get user data from Firestore
    return await _firestoreService.getUser(firebaseUser.uid);
  }

  // Sign in with email and password
  Future<UserModel?> signInWithEmailAndPassword(String email, String password) async {
    try {
      UserCredential result = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      
      // Update last login time
      await _firestoreService.updateUserLastLogin(result.user!.uid);
      
      return _userFromFirebaseUser(result.user);
    } catch (e) {
      print('Error signing in: $e');
      rethrow;
    }
  }

  // Register with email and password
  Future<UserModel?> registerWithEmailAndPassword(
    String email, 
    String password, 
    String name, 
    String role, 
    String? districtId,
  ) async {
    try {
      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      // Create user in Firestore
      UserModel user = UserModel(
        id: result.user!.uid,
        name: name.trim(),
        email: email.trim(),
        role: role,
        districtId: role == 'collector' ? districtId : null,
        isActive: true,
        createdAt: DateTime.now(),
        lastLogin: DateTime.now(),
      );

      await _firestoreService.createUser(user);
      return user;
    } catch (e) {
      print('Error registering user: $e');
      rethrow;
    }
  }

  // Sign out
  Future<void> signOut() async {
    try {
      // Clear any local data if needed
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      
      // Sign out from Firebase
      await _auth.signOut();
    } catch (e) {
      print('Error signing out: $e');
      rethrow;
    }
  }

  // Get current user
  Future<UserModel?> getCurrentUser() async {
    User? user = _auth.currentUser;
    if (user != null) {
      return await _userFromFirebaseUser(user);
    }
    return null;
  }

  // Check if user is logged in
  Future<bool> isLoggedIn() async {
    User? user = _auth.currentUser;
    return user != null;
  }

  // Reset password
  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } catch (e) {
      print('Error resetting password: $e');
      rethrow;
    }
  }

  // Update user profile
  Future<void> updateProfile({String? name, String? email}) async {
    try {
      User? user = _auth.currentUser;
      if (user != null) {
        if (email != null && email != user.email) {
          await user.updateEmail(email.trim());
        }
        
        // Update in Firestore
        if (name != null) {
          await _firestoreService.updateUserName(user.uid, name.trim());
        }
      }
    } catch (e) {
      print('Error updating profile: $e');
      rethrow;
    }
  }
}

// Singleton instance
final AuthService authService = AuthService();
