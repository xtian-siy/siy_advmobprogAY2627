import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/message.dart';

class ChatService {
  ChatService({FirebaseFirestore? firestore, FirebaseAuth? firebaseAuth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _firebaseAuth;

  User? get currentUser => _firebaseAuth.currentUser;

  // Streams every public Firebase profile except the signed-in user.\
  Stream<List<Map<String, dynamic>>> getUsersStream() {
    final currentUserId = _requireCurrentUser().uid;

    return _firestore.collection('chat_users').snapshots().map((snapshot) {
      final profilesById = <String, Map<String, dynamic>>{};
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final profileId = (data['uid'] ?? doc.id).toString();
        if (profileId == currentUserId) continue;
        profilesById[profileId] = <String, dynamic>{...data, 'uid': profileId};
      }
      final users = profilesById.values.toList();

      users.sort((a, b) => _displayName(a).compareTo(_displayName(b)));
      return users;
    });
  }

  //The message-read rule checks the room document for its participants
  //Create that document before opening the message listener on a new chat
  Future<void> ensureRoom(String otherUserId) async {
    final currentUserId = _requireCurrentUser().uid;
    if (otherUserId.isEmpty || otherUserId == currentUserId) {
      throw ArgumentError('Choose another registered user to message.');
    }

    final participantIds = [currentUserId, otherUserId]..sort();
    await _roomReference(
      currentUserId,
      otherUserId,
    ).set({'participantIds': participantIds}, SetOptions(merge: true));
  }

// Send a message to another user, creating a new chat room if necessary
  Future<void> sendMessage(String receiverId, String message) async {
    final currentUser = _requireCurrentUser();
    final text = message.trim();
    if (text.isEmpty) return;
    if (receiverId.isEmpty || receiverId == currentUser.uid) {
      throw ArgumentError('Choose another registered user to message.');
    }
// Create a new message document in the chat room's messages subcollection
    final timestamp = Timestamp.now();
    final roomRef = _roomReference(currentUser.uid, receiverId);
    final messageRef = roomRef.collection('messages').doc();
    final newMessage = MessageModel(
      senderId: currentUser.uid,
      senderEmail: currentUser.email ?? '',
      receiverId: receiverId,
      message: text,
      timestamp: timestamp,
      seenBy: [currentUser.uid],
    );

    final batch = _firestore.batch();
    batch.set(roomRef, {
      'participantIds': [currentUser.uid, receiverId]..sort(),
      'lastMessage': text,
      'lastSenderId': currentUser.uid,
      'updatedAt': timestamp,
    }, SetOptions(merge: true));
    batch.set(messageRef, newMessage.toMap());
    await batch.commit();
  }

//stream of messages between the current user and another user, ordered by timestamp descending
  Stream<QuerySnapshot<Map<String, dynamic>>> getMessages(String otherUserId) {
    final currentUserId = _requireCurrentUser().uid;
    return _roomReference(currentUserId, otherUserId)
        .collection('messages')
        .orderBy('timestamp', descending: true)
        .snapshots(includeMetadataChanges: true);
  }

// Mark a list of messages as seen by the current user, updating the 'seenBy' field and 'seenAt' timestamp
  Future<void> markMessagesAsSeen(
    String otherUserId,
    Iterable<String> messageIds,
  ) async {
    final currentUserId = _requireCurrentUser().uid;
    final ids = messageIds.toSet();
    if (ids.isEmpty) return;

    final messages = _roomReference(
      currentUserId,
      otherUserId,
    ).collection('messages');
    final batch = _firestore.batch();
    for (final id in ids) {
      batch.update(messages.doc(id), {
        'seenBy': FieldValue.arrayUnion([currentUserId]),
        'seenAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

// Get the document reference for a chat room between two users, creating it if necessary
  DocumentReference<Map<String, dynamic>> _roomReference(
    String firstUserId,
    String secondUserId,
  ) {
    final ids = [firstUserId, secondUserId]..sort();
    return _firestore.collection('chat_rooms').doc(ids.join('_'));
  }

// Ensure that the current user is signed in, throwing an error if not
  User _requireCurrentUser() {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      throw StateError('Sign in with Firebase to use chat.');
    }
    return user;
  }

  String _displayName(Map<String, dynamic> user) {
    final fullName = '${user['firstName'] ?? ''} ${user['lastName'] ?? ''}'
        .trim();
    final name = fullName.isNotEmpty
        ? fullName
        : (user['username'] ?? user['email'] ?? '').toString();
    return name.toLowerCase();
  }
}
