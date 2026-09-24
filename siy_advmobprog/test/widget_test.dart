import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siy_advmobprog/models/message.dart';

void main() {
  test('message data keeps delivery and seen fields', () {
    final timestamp = Timestamp.fromMillisecondsSinceEpoch(1234);
    final message = MessageModel(
      senderId: 'sender',
      senderEmail: 'sender@example.com',
      receiverId: 'receiver',
      message: 'Hello',
      timestamp: timestamp,
      seenBy: const ['sender', 'receiver'],
    );

    final restored = MessageModel.fromMap(message.toMap());

    expect(restored.senderId, 'sender');
    expect(restored.receiverId, 'receiver');
    expect(restored.message, 'Hello');
    expect(restored.timestamp, timestamp);
    expect(restored.seenBy, containsAll(<String>['sender', 'receiver']));
  });
}
