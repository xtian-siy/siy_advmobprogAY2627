import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../constants.dart';
import '../models/login_type.dart';
import '../models/user.dart';

class UserServiceException implements Exception {
  const UserServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

// Keeps DummyJSON and Firebase authentication behind one interface so the UI
// only needs to select a [LoginType].
class UserService {
  UserService({
    firebase.FirebaseAuth? firebaseAuth,
    firestore.FirebaseFirestore? firebaseFirestore,
  }) : firebaseAuth = firebaseAuth ?? firebase.FirebaseAuth.instance,
       firebaseFirestore =
           firebaseFirestore ?? firestore.FirebaseFirestore.instance;

  final firebase.FirebaseAuth firebaseAuth;
  final firestore.FirebaseFirestore firebaseFirestore;
  String? profileSyncWarning;

  firebase.User? get currentUser => firebaseAuth.currentUser;

  Stream<firebase.User?> get authStateChanges =>
      firebaseAuth.authStateChanges();

  //signs in with a DummyJSON username or a Firebase email.
  Future<User> signIn({
    required LoginType loginType,
    required String identifier,
    required String password,
  }) async {
    if (loginType == LoginType.dummyJson) {
      final response = await loginUser(identifier, password);
      return User.fromJson(response);
    }

    profileSyncWarning = null;
    try {
      final credential = await firebaseAuth.signInWithEmailAndPassword(
        email: identifier,
        password: password,
      );
      final firebaseUser = credential.user;
      if (firebaseUser == null) {
        throw const UserServiceException(
          'Firebase did not return an authenticated user.',
        );
      }

      await _clearLocalSession();
      final cachedProfile = await _readFirebaseProfile(firebaseUser.uid);
      final userData = await _firebaseUserData(firebaseUser, cachedProfile);
      await saveUserData(userData, loginType: LoginType.firebase);
      await _trySaveFirebaseProfile(firebaseUser.uid, userData);
      return User.fromJson(userData);
    } on firebase.FirebaseAuthException catch (error) {
      throw UserServiceException(_firebaseMessage(error));
    }
  }

  //retained as the explicit DummyJSON login implementation used by signIn
  Future<Map<String, dynamic>> loginUser(
    String username,
    String password,
  ) async {
    final response = await http.post(
      Uri.parse('$host/auth/login'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({
        'username': username,
        'password': password,
        'expiresInMins': 60,
      }),
    );
    final responseData = _expectJson(response, operation: 'Login');

    await firebaseAuth.signOut();
    await _clearLocalSession();
    await saveUserData(responseData, loginType: LoginType.dummyJson);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('dummyLoginUsername', username);
    return responseData;
  }

  //creates a simulated DummyJSON user or a real Firebase
  // email/password account and starts the new user's session
  Future<User> createAccount({
    required LoginType loginType,
    required String firstName,
    required String lastName,
    required int age,
    required String contactNo,
    required String username,
    required String emailAddress,
    required String password,
  }) async {
    if (loginType == LoginType.dummyJson) {
      final response = await http.post(
        Uri.parse('$host/users/add'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({
          'firstName': firstName,
          'lastName': lastName,
          'age': age,
          'phone': contactNo,
          'username': username,
          'email': emailAddress,
          'password': password,
        }),
      );
      final responseData = _expectJson(response, operation: 'Create account');

      await firebaseAuth.signOut();
      await _clearLocalSession();
      await saveUserData(responseData, loginType: LoginType.dummyJson);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('dummyLoginUsername', username);
      return User.fromJson(responseData);
    }

    profileSyncWarning = null;
    try {
      final credential = await firebaseAuth.createUserWithEmailAndPassword(
        email: emailAddress,
        password: password,
      );
      final firebaseUser = credential.user;
      if (firebaseUser == null) {
        throw const UserServiceException(
          'Firebase did not return the newly created user.',
        );
      }

      await firebaseUser.updateDisplayName(username);
      await firebaseUser.reload();
      final refreshedUser = firebaseAuth.currentUser ?? firebaseUser;
      final profile = <String, dynamic>{
        'uid': refreshedUser.uid,
        'username': username,
        'email': emailAddress,
        'firstName': firstName,
        'lastName': lastName,
        'age': age,
        'phone': contactNo,
      };

      await _clearLocalSession();
      await _cacheFirebaseProfile(refreshedUser.uid, profile);
      final userData = await _firebaseUserData(refreshedUser, profile);
      await saveUserData(userData, loginType: LoginType.firebase);
      await _trySaveFirebaseProfile(refreshedUser.uid, userData);
      return User.fromJson(userData);
    } on firebase.FirebaseAuthException catch (error) {
      throw UserServiceException(_firebaseMessage(error));
    }
  }

  //returns fresh provider data merged with locally cached
  // profile fields. DummyJSON retries once with a refreshed access token
  Future<Map<String, dynamic>> getUserData() async {
    final loginType = await getLoginType();
    if (loginType == LoginType.firebase) {
      final firebaseUser = firebaseAuth.currentUser;
      if (firebaseUser == null) {
        throw const UserServiceException('Your Firebase session has expired.');
      }

      await firebaseUser.reload();
      final refreshedUser = firebaseAuth.currentUser ?? firebaseUser;
      final cachedProfile = await _readFirebaseProfile(refreshedUser.uid);
      final userData = await _firebaseUserData(refreshedUser, cachedProfile);
      await saveUserData(userData, loginType: LoginType.firebase);
      await _trySaveFirebaseProfile(refreshedUser.uid, userData);
      return userData;
    }

    final localData = await _readLocalUserData();
    var accessToken = localData['accessToken']?.toString() ?? '';
    if (accessToken.isEmpty) {
      return localData;
    }

    try {
      var response = await http.get(
        Uri.parse('$host/auth/me'),
        headers: {'Authorization': 'Bearer $accessToken'},
      );

      if (response.statusCode == 401 || response.statusCode == 403) {
        final tokens = await refreshDummyJsonToken();
        accessToken = tokens['accessToken']?.toString() ?? '';
        response = await http.get(
          Uri.parse('$host/auth/me'),
          headers: {'Authorization': 'Bearer $accessToken'},
        );
      }

      final remoteData = _expectJson(response, operation: 'Load profile');
      final mergedData = <String, dynamic>{...localData, ...remoteData};
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('hasUsernameOverride') ?? false) {
        mergedData['username'] = localData['username'];
      }
      mergedData['accessToken'] = accessToken;
      mergedData['refreshToken'] = prefs.getString('refreshToken') ?? '';
      await saveUserData(mergedData, loginType: LoginType.dummyJson);
      return mergedData;
    } catch (_) {
      // The cached profile keeps the screen useful while the mock API is down.
      return localData;
    }
  }

  Future<User> getUser() async => User.fromJson(await getUserData());

  Future<User> getUserById(int userId) async {
    final response = await http.get(Uri.parse('$host/users/$userId'));
    return User.fromJson(_expectJson(response, operation: 'Load profile'));
  }

  Future<int?> getSavedUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('userId') ?? prefs.getInt('id');
  }

  Future<LoginType> getLoginType() async {
    final prefs = await SharedPreferences.getInstance();
    final storedType = prefs.getString('loginType');
    if (storedType != null) {
      return LoginTypeDetails.fromStorage(storedType);
    }
    return firebaseAuth.currentUser == null
        ? LoginType.dummyJson
        : LoginType.firebase;
  }

  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    final storedType = prefs.getString('loginType');
    if (storedType == LoginType.firebase.storageValue ||
        (storedType == null && firebaseAuth.currentUser != null)) {
      return firebaseAuth.currentUser != null;
    }

    final loggedIn = prefs.getBool('isLoggedIn') ?? false;
    final userId = prefs.getInt('userId') ?? prefs.getInt('id') ?? 0;
    return loggedIn && userId > 0;
  }

  //signs out of Firebase when necessary, removes both API
  // tokens, and clears only authentication/profile session keys
  Future<void> signOut() async {
    await firebaseAuth.signOut();
    await _clearLocalSession();
  }

  Future<void> logout() => signOut();

  //updates the Firebase display name or calls DummyJSON's
  //simulated update endpoint, then refreshes the locally displayed profile
  Future<void> updateUsername({required String username}) async {
    final loginType = await getLoginType();
    final prefs = await SharedPreferences.getInstance();

    if (loginType == LoginType.firebase) {
      final firebaseUser = firebaseAuth.currentUser;
      if (firebaseUser == null) {
        throw const UserServiceException('No Firebase user is signed in.');
      }
      try {
        await firebaseUser.updateDisplayName(username);
        await firebaseUser.reload();
        final profile = await _readFirebaseProfile(firebaseUser.uid);
        profile['username'] = username;
        await _cacheFirebaseProfile(firebaseUser.uid, profile);
        await _saveFirebaseProfile(firebaseUser.uid, {
          ...profile,
          'email': firebaseUser.email ?? '',
          'image': firebaseUser.photoURL ?? '',
        });
      } on firebase.FirebaseAuthException catch (error) {
        throw UserServiceException(_firebaseMessage(error));
      }
    } else {
      final userId = prefs.getInt('userId') ?? prefs.getInt('id') ?? 0;
      if (userId <= 0) {
        throw const UserServiceException('No DummyJSON user is signed in.');
      }
      if (userId <= 208) {
        final response = await http.patch(
          Uri.parse('$host/users/$userId'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({'username': username}),
        );
        _expectJson(response, operation: 'Update username');
      }
      await prefs.setBool('hasUsernameOverride', true);
    }

    await prefs.setString('username', username);
  }

  //reauthenticates a Firebase user before deletion. The
  // DummyJSON branch validates an existing demo user and simulates deletion.
  Future<void> deleteAccount({required String password}) async {
    final loginType = await getLoginType();
    final prefs = await SharedPreferences.getInstance();

    if (loginType == LoginType.firebase) {
      final firebaseUser = firebaseAuth.currentUser;
      final email = firebaseUser?.email;
      if (firebaseUser == null || email == null) {
        throw const UserServiceException('No Firebase user is signed in.');
      }
      try {
        final credential = firebase.EmailAuthProvider.credential(
          email: email,
          password: password,
        );
        await firebaseUser.reauthenticateWithCredential(credential);
        final uid = firebaseUser.uid;
        final batch = firebaseFirestore.batch();
        batch.delete(firebaseFirestore.collection('Users').doc(uid));
        batch.delete(firebaseFirestore.collection('chat_users').doc(uid));
        await batch.commit();
        await firebaseUser.delete();
        await _removeFirebaseProfile(uid);
        await _clearLocalSession();
      } on firebase.FirebaseAuthException catch (error) {
        throw UserServiceException(_firebaseMessage(error));
      }
      return;
    }

    final userId = prefs.getInt('userId') ?? prefs.getInt('id') ?? 0;
    if (userId <= 0) {
      throw const UserServiceException('No DummyJSON user is signed in.');
    }
    if (userId <= 208) {
      await _validateDummyPassword(password);
      final response = await http.delete(Uri.parse('$host/users/$userId'));
      _expectJson(response, operation: 'Delete account');
    }
    await _clearLocalSession();
  }

  //verifies the current password before replacing it
  // DummyJSON only simulates this update; Firebase changes the real password
  Future<void> resetPasswordFromCurrentPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final loginType = await getLoginType();
    final prefs = await SharedPreferences.getInstance();

    if (loginType == LoginType.firebase) {
      final firebaseUser = firebaseAuth.currentUser;
      final email = firebaseUser?.email;
      if (firebaseUser == null || email == null) {
        throw const UserServiceException('No Firebase user is signed in.');
      }
      try {
        final credential = firebase.EmailAuthProvider.credential(
          email: email,
          password: currentPassword,
        );
        await firebaseUser.reauthenticateWithCredential(credential);
        await firebaseUser.updatePassword(newPassword);
        await refreshFirebaseToken(forceRefresh: true);
      } on firebase.FirebaseAuthException catch (error) {
        throw UserServiceException(_firebaseMessage(error));
      }
      return;
    }

    final userId = prefs.getInt('userId') ?? prefs.getInt('id') ?? 0;
    if (userId <= 0) {
      throw const UserServiceException('No DummyJSON user is signed in.');
    }
    if (userId <= 208) {
      await _validateDummyPassword(currentPassword);
      final response = await http.patch(
        Uri.parse('$host/users/$userId'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'password': newPassword}),
      );
      _expectJson(response, operation: 'Change password');
    }
  }

  // explicitly refreshes Firebase's ID token. The SDK also
  //refreshes expired ID tokens automatically during a normal session
  Future<String> refreshFirebaseToken({bool forceRefresh = true}) async {
    final firebaseUser = firebaseAuth.currentUser;
    if (firebaseUser == null) {
      throw const UserServiceException('No Firebase user is signed in.');
    }
    final token = await firebaseUser.getIdToken(forceRefresh);
    if (token == null || token.isEmpty) {
      throw const UserServiceException('Firebase could not refresh the token.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('accessToken', token);
    await prefs.setString('token', token);
    return token;
  }

  // exchanges DummyJSON's refresh token for a new token pair
  Future<Map<String, dynamic>> refreshDummyJsonToken() async {
    final prefs = await SharedPreferences.getInstance();
    final refreshToken = prefs.getString('refreshToken') ?? '';
    if (refreshToken.isEmpty) {
      throw const UserServiceException('No DummyJSON refresh token is saved.');
    }

    final response = await http.post(
      Uri.parse('$host/auth/refresh'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'refreshToken': refreshToken, 'expiresInMins': 60}),
    );
    final tokens = _expectJson(response, operation: 'Refresh session');
    await prefs.setString(
      'accessToken',
      tokens['accessToken']?.toString() ?? '',
    );
    await prefs.setString(
      'refreshToken',
      tokens['refreshToken']?.toString() ?? refreshToken,
    );
    await prefs.setString('token', tokens['accessToken']?.toString() ?? '');
    return tokens;
  }

  Future<void> saveUserData(
    Map<String, dynamic> userData, {
    required LoginType loginType,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final user = User.fromJson(userData);

    await prefs.setBool('isLoggedIn', true);
    await prefs.setString('loginType', loginType.storageValue);
    await prefs.setInt('userId', user.id);
    await prefs.setInt('id', user.id);
    await prefs.setString('uid', user.uid);
    await prefs.setString('username', user.username);
    await prefs.setString('email', user.email);
    await prefs.setString('firstName', user.firstName);
    await prefs.setString('lastName', user.lastName);
    await prefs.setInt('age', user.age);
    await prefs.setString('gender', user.gender);
    await prefs.setString('image', user.image);
    await prefs.setString('phone', user.phone);
    await prefs.setString('birthDate', user.birthDate);
    await prefs.setString('accessToken', user.accessToken);
    await prefs.setString('refreshToken', user.refreshToken);
    await prefs.setString('token', user.accessToken);
  }

  Future<Map<String, dynamic>> _readLocalUserData() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'id': prefs.getInt('userId') ?? prefs.getInt('id') ?? 0,
      'uid': prefs.getString('uid') ?? '',
      'username': prefs.getString('username') ?? '',
      'email': prefs.getString('email') ?? '',
      'firstName': prefs.getString('firstName') ?? '',
      'lastName': prefs.getString('lastName') ?? '',
      'age': prefs.getInt('age') ?? 0,
      'gender': prefs.getString('gender') ?? '',
      'image': prefs.getString('image') ?? '',
      'phone': prefs.getString('phone') ?? '',
      'birthDate': prefs.getString('birthDate') ?? '',
      'accessToken': prefs.getString('accessToken') ?? '',
      'refreshToken': prefs.getString('refreshToken') ?? '',
      'token': prefs.getString('token') ?? '',
      'loginType': prefs.getString('loginType') ?? '',
    };
  }

  Future<Map<String, dynamic>> _firebaseUserData(
    firebase.User firebaseUser,
    Map<String, dynamic> profile,
  ) async {
    final token = await firebaseUser.getIdToken();
    return {
      'id': 0,
      'uid': firebaseUser.uid,
      'username': firebaseUser.displayName ?? profile['username'] ?? '',
      'email': firebaseUser.email ?? profile['email'] ?? '',
      'firstName': profile['firstName'] ?? '',
      'lastName': profile['lastName'] ?? '',
      'age': profile['age'] ?? 0,
      'gender': profile['gender'] ?? '',
      'image': firebaseUser.photoURL ?? profile['image'] ?? '',
      'phone': firebaseUser.phoneNumber ?? profile['phone'] ?? '',
      'birthDate': profile['birthDate'] ?? '',
      'accessToken': token ?? '',
      'refreshToken': '',
    };
  }

  // Validates the current password for a dummy user
  Future<void> _validateDummyPassword(String password) async {
    final prefs = await SharedPreferences.getInstance();
    final username =
        prefs.getString('dummyLoginUsername') ??
        prefs.getString('username') ??
        '';
    final response = await http.post(
      Uri.parse('$host/auth/login'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'username': username, 'password': password}),
    );
    _expectJson(response, operation: 'Verify current password');
  }

  Map<String, dynamic> _expectJson(
    http.Response response, {
    required String operation,
  }) {
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw UserServiceException('$operation failed (${response.statusCode}).');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = decoded is Map ? decoded['message']?.toString() : null;
      throw UserServiceException(
        message?.isNotEmpty == true
            ? message!
            : '$operation failed (${response.statusCode}).',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw UserServiceException('$operation returned an invalid response.');
    }
    return decoded;
  }

  String _firebaseMessage(firebase.FirebaseAuthException error) {
    return switch (error.code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' => 'The email or password is incorrect.',
      'email-already-in-use' => 'An account already uses this email address.',
      'invalid-email' => 'Enter a valid email address.',
      'weak-password' => 'Use a stronger password with at least 6 characters.',
      'operation-not-allowed' =>
        'Enable Email/Password sign-in in the Firebase console first.',
      'requires-recent-login' =>
        'Please sign in again before changing this account.',
      'network-request-failed' =>
        'Check your internet connection and try again.',
      _ => error.message ?? 'Firebase authentication failed.',
    };
  }

  //cache profile in firebase when offline
  Future<void> _cacheFirebaseProfile(
    String uid,
    Map<String, dynamic> profile,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'firebaseProfile:$uid:username',
      profile['username']?.toString() ?? '',
    );
    await prefs.setString(
      'firebaseProfile:$uid:firstName',
      profile['firstName']?.toString() ?? '',
    );
    await prefs.setString(
      'firebaseProfile:$uid:lastName',
      profile['lastName']?.toString() ?? '',
    );
    await prefs.setInt(
      'firebaseProfile:$uid:age',
      profile['age'] is int
          ? profile['age']
          : int.tryParse(profile['age']?.toString() ?? '0') ?? 0,
    );
    await prefs.setString(
      'firebaseProfile:$uid:phone',
      profile['phone']?.toString() ?? '',
    );
  }

// Reads the user's profile from Firebase, falling back to a cached version if offline
  Future<Map<String, dynamic>> _readFirebaseProfile(String uid) async {
    try {
      final users = firebaseFirestore.collection('Users');
      final snapshot = await users.doc(uid).get();
      final profile = snapshot.data();
      if (profile != null) {
        await _cacheFirebaseProfile(uid, profile);
        return profile;
      }
    } on firestore.FirebaseException catch (error) {
      _recordProfileSyncWarning(error);
      // The local profile still lets authentication work while offline.
    }

    final prefs = await SharedPreferences.getInstance();
    return {
      'username': prefs.getString('firebaseProfile:$uid:username') ?? '',
      'firstName': prefs.getString('firebaseProfile:$uid:firstName') ?? '',
      'lastName': prefs.getString('firebaseProfile:$uid:lastName') ?? '',
      'age': prefs.getInt('firebaseProfile:$uid:age') ?? 0,
      'phone': prefs.getString('firebaseProfile:$uid:phone') ?? '',
    };
  }

// Saves the user's profile to Firebase, merging it with existing data if necessary
  Future<void> _saveFirebaseProfile(
    String uid,
    Map<String, dynamic> profile,
  ) async {
    final publicProfile = <String, dynamic>{
      'uid': uid,
      'username': profile['username']?.toString() ?? '',
      'email': profile['email']?.toString() ?? '',
      'firstName': profile['firstName']?.toString() ?? '',
      'lastName': profile['lastName']?.toString() ?? '',
      'image': profile['image']?.toString() ?? '',
      'updatedAt': firestore.FieldValue.serverTimestamp(),
    };
    final privateProfile = <String, dynamic>{
      ...publicProfile,
      'age': profile['age'] is int
          ? profile['age']
          : int.tryParse(profile['age']?.toString() ?? '0') ?? 0,
      'phone': profile['phone']?.toString() ?? '',
    };
    final batch = firebaseFirestore.batch();
    batch.set(
      firebaseFirestore.collection('Users').doc(uid),
      privateProfile,
      firestore.SetOptions(merge: true),
    );
    batch.set(
      firebaseFirestore.collection('chat_users').doc(uid),
      publicProfile,
    );
    await batch.commit();
  }

  // Attempts to save the user's profile to Firebase, catching any errors
  Future<void> _trySaveFirebaseProfile(
    String uid,
    Map<String, dynamic> profile,
  ) async {
    try {
      await _saveFirebaseProfile(uid, profile);
    } on firestore.FirebaseException catch (error) {
      _recordProfileSyncWarning(error);
    }
  }

  // Records a warning about profile synchronization issues
  void _recordProfileSyncWarning(firestore.FirebaseException error) {
    profileSyncWarning = error.code == 'permission-denied'
        ? 'Signed in, but chat is unavailable until the updated Firestore rules are published.'
        : 'Signed in, but your chat profile could not sync. Check your connection and try again.';
  }

  Future<void> _removeFirebaseProfile(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    for (final field in ['username', 'firstName', 'lastName', 'age', 'phone']) {
      await prefs.remove('firebaseProfile:$uid:$field');
    }
  }

  Future<void> _clearLocalSession() async {
    final prefs = await SharedPreferences.getInstance();
    const sessionKeys = [
      'isLoggedIn',
      'loginType',
      'userId',
      'id',
      'uid',
      'username',
      'email',
      'firstName',
      'lastName',
      'age',
      'gender',
      'image',
      'phone',
      'birthDate',
      'accessToken',
      'refreshToken',
      'token',
      'dummyLoginUsername',
      'hasUsernameOverride',
    ];
    for (final key in sessionKeys) {
      await prefs.remove(key);
    }
  }
}
