import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:traveler/config/global.dart';
import 'package:traveler/models/message.dart';
import 'package:traveler/models/user.dart';
import 'package:traveler/services/firestoreServices.dart';

class ChatServices {
  final FirebaseFirestore _instance = FirebaseFirestore.instance;

  init() {
    WidgetsBinding.instance
        .addObserver(LifecycleEventHandler(resumeCallBack: () async {
      if (currentUser.id != "") {
        currentUser.online = true;
        await Get.find<FirestoreServices>().updateUser(currentUser);
      }
    }, detachedCallBack: () async {
      if (currentUser.id != "") {
        currentUser.online = false;
        await Get.find<FirestoreServices>().updateUser(currentUser);
      }
    }));
  }

  sendMessage(UserModel friend, MessageModel message) async {
    // Last Message
    Map<String, dynamic> temp = message.toJSON();
    temp["profileImage"] = friend.profileImage;
    temp["userName"] = friend.name;
    temp["isRead"] = false;
    _instance
        .collection('users')
        .doc(message.ownerId)
        .collection('chat')
        .doc(message.receiverId)
        .set(temp, SetOptions(merge: true));

    temp["profileImage"] = currentUser.profileImage;
    temp["userName"] = currentUser.name;
    temp["isRead"] = false;
    _instance
        .collection('users')
        .doc(message.receiverId)
        .collection('chat')
        .doc(message.ownerId)
        .set(temp, SetOptions(merge: true));

    // Send Message
    _instance
        .collection('users')
        .doc(message.ownerId)
        .collection('chat')
        .doc(message.receiverId)
        .collection('messages')
        .doc(message.id)
        .set(message.toJSON(), SetOptions(merge: true));

    _instance
        .collection('users')
        .doc(message.receiverId)
        .collection('chat')
        .doc(message.ownerId)
        .collection('messages')
        .doc(message.id)
        .set(message.toJSON(), SetOptions(merge: true));
  }

  Query conversation() {
    return _instance
        .collection('users')
        .doc(currentUser.id)
        .collection("chat")
        .orderBy('creationDate', descending: true);
  }

  Query searchFriend(String searchKey) {
    return _instance
        .collection('users')
        .where('id', isNotEqualTo: currentUser.id)
        .where('searchName', arrayContains: searchKey)
        .orderBy('id', descending: true);
  }

Future<void> clearConvo(String userId, String otherUserId) async {
  try {
    FirebaseFirestore firestore = FirebaseFirestore.instance;
    WriteBatch batch = firestore.batch();

    List<String> userChatPaths = [
      'users/$userId/chat/$otherUserId', 
      'users/$otherUserId/chat/$userId'
    ];

    for (String path in userChatPaths) {
      // Get messages inside the chat
      QuerySnapshot messagesSnapshot =
          await firestore.collection('$path/messages').get();

      for (var messageDoc in messagesSnapshot.docs) {
        batch.delete(messageDoc.reference); // Delete each message
      }

      // Delete the chat document itself
      batch.delete(firestore.doc(path));
    }

    await batch.commit();
  } catch (e) {
    print("Error clearing conversation: $e");
  }
}
  deleteConversation(String userId) async {
    await _instance
        .collection('users')
        .doc(currentUser.id)
        .collection('chat')
        .doc(userId)
        .delete();
    await _instance
        .collection('users')
        .doc(userId)
        .collection('chat')
        .doc(currentUser.id)
        .delete();

    print("object");
  }

  readMessage(UserModel friend, MessageModel message) async {
    _instance
        .collection('users')
        .doc(friend.id)
        .collection('chat')
        .doc(currentUser.id)
        .set({'isRead': true}, SetOptions(merge: true));
    _instance
        .collection('users')
        .doc(friend.id)
        .collection('chat')
        .doc(currentUser.id)
        .collection("messages")
        .doc(message.id)
        .set({'isRead': true}, SetOptions(merge: true));
  }

  Query getFriendMessages(String friendId) {
    return _instance
        .collection('users')
        .doc(currentUser.id)
        .collection("chat")
        .doc(friendId)
        .collection("messages")
        .orderBy('creationDate', descending: true);
  }
}

class LifecycleEventHandler extends WidgetsBindingObserver {
  LifecycleEventHandler({this.resumeCallBack, this.detachedCallBack});

  dynamic resumeCallBack;
  dynamic detachedCallBack;

  @override
  didChangeAppLifecycleState(AppLifecycleState state) async {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        await detachedCallBack();
        break;
      case AppLifecycleState.resumed:
        await resumeCallBack();
        break;
    }
  }
}
