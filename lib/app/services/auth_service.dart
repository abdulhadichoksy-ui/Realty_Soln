import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_functions/cloud_functions.dart';

class AuthService {
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseFunctions _functions = FirebaseFunctions.instanceFor(region: 'us-central1');

  // UAE Pass properties removed - using mock implementation

  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();
  User? get currentUser => _firebaseAuth.currentUser;

  Future<UserCredential?> signInWithEmail(String email, String password) async {
    try {
      return await _firebaseAuth.signInWithEmailAndPassword(email: email, password: password);
    } on FirebaseAuthException {
      rethrow;
    }
  }

  /// FINAL BRUTE-FORCE SOLUTION: Manually gets the token and passes it in the data payload.
  Future<String?> createUserByAdmin({
    required String fullName,
    required String email,
    required String password,
    required String role,
    String? landlordEmail, 
    String? propertyId,
    dynamic specialization,
    String? vendorType, // <-- NEW
    String? tradeLicenseUrl, // <-- NEW
    String? bankDocumentsUrl, // <-- NEW
  }) async {
    try {
      // Get the current user.
      final user = _firebaseAuth.currentUser;
      if (user == null) {
        throw Exception("You must be logged in to create a user.");
      }

      // Force a refresh to get the latest token with the Admin claim.
      final idToken = await user.getIdToken(true);
      if (idToken == null) {
        throw Exception("Could not retrieve authentication token.");
      }
      
      final callable = _functions.httpsCallable('createUser');
      
      // Call the function, now manually including the token in the payload.
      final response = await callable.call<Map<String, dynamic>>({
        'fullName': fullName,
        'email': email,
        'password': password,
        'role': role,
        'idToken': idToken,
        'landlordEmail': landlordEmail, 
        'propertyId': propertyId,
        'specialization': specialization,
        'vendorType': vendorType,
        'tradeLicenseUrl': tradeLicenseUrl,
        'bankDocumentsUrl': bankDocumentsUrl,
      });

      final newUid = response.data['uid'] as String?;
      
      // FORCE "Pending" status: Override Cloud Function's default
      if (newUid != null) {
         await _firestore.collection('users').doc(newUid).update({'isApproved': false});
      }

      return newUid;
    } on FirebaseFunctionsException {
      rethrow;
    } catch (e) {
      rethrow;
    }
  }

  /// Calls the 'deleteUser' Cloud Function to remove a user from Auth and Firestore.
  Future<void> deleteUserByAdmin(String uid) async {
    try {
      final user = _firebaseAuth.currentUser;
      if (user == null) {
        throw Exception("You must be logged in to delete a user.");
      }

      // Force a refresh to get the latest token with the Admin claim.
      final idToken = await user.getIdToken(true);
      if (idToken == null) {
        throw Exception("Could not retrieve authentication token.");
      }
      
      final callable = _functions.httpsCallable('deleteUser');
      
      await callable.call<Map<String, dynamic>>({
        'uid': uid,
        'idToken': idToken,
      });
    } on FirebaseFunctionsException catch (e) {
      print("Cloud Function Error: ${e.code} - ${e.message}");
      rethrow;
    } catch (e) {
      print("Error deleting user: $e");
      rethrow;
    }
  }
  Future<void> createUserDocument({required String role}) async {
    final user = _firebaseAuth.currentUser;
    if (user == null) return;
    
    await user.reload(); 
    final freshUser = _firebaseAuth.currentUser;
    if (freshUser == null) return;

    final userDocRef = _firestore.collection('users').doc(freshUser.uid);
    
    await userDocRef.set({
      'uid': freshUser.uid,
      'fullName': freshUser.displayName ?? 'New User',
      'email': freshUser.email,
      'role': role,
      'isApproved': false, // Requires admin approval
      'createdAt': Timestamp.now(),
    });
  }

  Future<void> updateUserProfile({required String fullName}) async {
    final user = _firebaseAuth.currentUser;
    if (user == null) return;
    try {
      // Only update Firestore - it's our source of truth
      // Firebase Auth profile update causes issues with newer versions
      await _firestore.collection('users').doc(user.uid).update({
        'fullName': fullName,
      });
    } catch (e) {
      rethrow;
    }
  }

  Future<UserCredential?> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null;

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      UserCredential userCredential = await _firebaseAuth.signInWithCredential(credential);

      final userDocRef = _firestore.collection('users').doc(userCredential.user!.uid);
      final doc = await userDocRef.get();

      if (!doc.exists) {
        await userDocRef.set({
          'uid': userCredential.user!.uid,
          'fullName': userCredential.user?.displayName ?? 'Google User',
          'email': userCredential.user?.email,
          'role': null,
          'isApproved': false, // New users need approval
          'createdAt': Timestamp.now(),
        });
      }
      
      return userCredential;
    } catch (e) {
      rethrow;
    }
  }

  Future<UserCredential?> signInWithUaePass() async {
    try {
      // 1. Authorize Request
      // NOTE: Bypassing actual network call for development as we don't have valid UAE Pass credentials
      // and the staging URL is returning network errors.
      /*
      final AuthorizationTokenResponse? result = await _appAuth.authorizeAndExchangeCode(
        AuthorizationTokenRequest(
          _uaePassClientId,
          _uaePassRedirectUrl,
          clientSecret: _uaePassClientSecret,
          discoveryUrl: _uaePassDiscoveryUrl,
          scopes: ['openid', 'urn:uae:digitalid:profile:general'],
        ),
      );

      if (result == null) throw Exception("UAE Pass authentication cancelled");
      */
      
      // Simulate network delay
      await Future.delayed(const Duration(seconds: 2));

      // 2. Get User Info (Mocking this part for now as we don't have a real backend to swap token)
      // In a real app, you would send `result.accessToken` to your backend, 
      // which would verify it with UAE Pass and then mint a Firebase Custom Token.
      
      // For this demo, we'll sign in anonymously or with a mock credential to Firebase
      // to allow the user to proceed.
      
      // Simulating a successful sign-in
      // NOTE: Using a test email/password because signInAnonymously might be disabled
      try {
        final userCredential = await _firebaseAuth.signInWithEmailAndPassword(
          email: 'uaepass_test@example.com', 
          password: 'password123'
        );
        return userCredential;
      } catch (e) {
        // If test user doesn't exist, create it
        final userCredential = await _firebaseAuth.createUserWithEmailAndPassword(
          email: 'uaepass_test@example.com', 
          password: 'password123'
        );
        
        // Update the user's profile with placeholder data
        await _firestore.collection('users').doc(userCredential.user!.uid).set({
          'uid': userCredential.user!.uid,
          'fullName': 'UAE Pass User', // In real app, get this from UserInfo endpoint
          'email': 'uaepass_test@example.com', 
          'role': 'tenant', // Defaulting to tenant for now
          'isApproved': false, // Requires admin approval
          'createdAt': Timestamp.now(),
          'authMethod': 'uae_pass',
        }, SetOptions(merge: true));
        
        return userCredential;
      }
      
    } catch (e) {
      print("UAE Pass Error: $e");
      rethrow;
    }
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _firebaseAuth.signOut();
  }
}