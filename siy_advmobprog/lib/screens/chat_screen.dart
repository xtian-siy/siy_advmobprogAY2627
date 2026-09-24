import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../services/chat_service.dart';
import 'chat_detail_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}
// State class for the chat screen
class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ChatService _chatService = ChatService();
  Stream<List<Map<String, dynamic>>>? _usersStream;
  String _searchText = '';

  @override
  void initState() {
    super.initState();
    if (_chatService.currentUser != null) {
      _usersStream = _chatService.getUsersStream();
    }
  }

// Dispose method to clean up resources when the chat screen is removed from the widget tree
  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

// Build method to render the chat screen UI
  @override
  Widget build(BuildContext context) {
    if (_chatService.currentUser == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Messages')),
        body: const _ChatNotice(
          icon: Icons.lock_outline_rounded,
          title: 'Firebase sign-in required',
          message: 'Sign in with a Firebase account to message other users.',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Messages',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(18.w, 12.h, 18.w, 12.h),
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onChanged: (value) {
                  setState(() => _searchText = value.trim().toLowerCase());
                },
                //search bar decoration
                decoration: InputDecoration(
                  hintText: 'Search by name or email',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchText.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchText = '');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                  filled: true,
                  fillColor: Theme.of(
                    context,
                  ).colorScheme.surfaceContainerHighest,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18.r),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18.r),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Expanded(// Expanded widget to fill the remaining space with the user list
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: _usersStream,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator.adaptive(),
                    );
                  }
                  if (snapshot.hasError) {
                    final error = snapshot.error;
                    final denied =
                        error is FirebaseException &&
                        error.code == 'permission-denied';
                    return _ChatNotice(
                      icon: Icons.cloud_off_rounded,
                      title: 'Could not load users',
                      message: denied
                          ? 'Chat access is blocked by Firestore rules. Ask the app administrator to publish the updated rules.'
                          : 'Please check your connection and try again.',
                    );
                  }
                  // Filter the list of users based on the search text
                  final users = (snapshot.data ?? const [])
                      .where(_matchesSearch)
                      .toList();
                  if (users.isEmpty) {
                    return _ChatNotice(
                      icon: _searchText.isEmpty
                          ? Icons.people_outline_rounded
                          : Icons.person_search_rounded,
                      title: _searchText.isEmpty
                          ? 'No other users yet'
                          : 'No matching users',
                      message: _searchText.isEmpty
                          ? 'Ask another user to create and sign in to a Firebase account.'
                          : 'Try a different name or email address.',
                    );
                  }

                  // Display the list of users in a ListView with separators
                  return ListView.separated(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.fromLTRB(14.w, 2.h, 14.w, 24.h),
                    itemCount: users.length,
                    separatorBuilder: (_, _) => SizedBox(height: 6.h),
                    itemBuilder: (context, index) {
                      return _UserTile(
                        user: users[index],
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                ChatDetailScreen(tappedUser: users[index]),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

// Helper method to check if a user matches the search text
  bool _matchesSearch(Map<String, dynamic> user) {
    if (_searchText.isEmpty) return true;
    final searchable = [
      user['firstName'],
      user['lastName'],
      user['username'],
      user['email'],
      _displayName(user),
    ].whereType<Object>().join(' ').toLowerCase();
    return searchable.contains(_searchText);
  }
}


// Widget to display a single user in the chat screen
class _UserTile extends StatelessWidget {
  const _UserTile({required this.user, required this.onTap});

  final Map<String, dynamic> user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = _displayName(user);
    final email = (user['email'] ?? '').toString();
    final image = (user['image'] ?? '').toString();
    final colors = Theme.of(context).colorScheme;

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(18.r),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18.r),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 11.h),
          child: Row(
            children: [
              CircleAvatar(
                radius: 25.r,
                backgroundColor: colors.primaryContainer,
                foregroundImage: image.isEmpty ? null : NetworkImage(image),
                child: image.isEmpty
                    ? Text(
                        name.isEmpty ? '?' : name[0].toUpperCase(),
                        style: TextStyle(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                          fontSize: 18.sp,
                        ),
                      )
                    : null,
              ),
              SizedBox(width: 13.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 12.sp,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

// Widget to display a notice in the chat screen when there are no users or an error occurs
class _ChatNotice extends StatelessWidget {
  const _ChatNotice({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(28.r),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 52.sp, color: colors.primary),
            SizedBox(height: 14.h),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 6.h),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

// Function to display the user's display name based on available information
String _displayName(Map<String, dynamic> user) {
  final fullName = '${user['firstName'] ?? ''} ${user['lastName'] ?? ''}'
      .trim();
  if (fullName.isNotEmpty) return fullName;
  final username = (user['username'] ?? '').toString().trim();
  if (username.isNotEmpty) return username;
  return (user['email'] ?? 'Unknown user').toString();
}
