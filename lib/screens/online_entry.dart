import 'package:flutter/material.dart';

import 'online_lobby_screen.dart' deferred as online;

/// Lazily loads the online/WebRTC code split so the home screen stays light.
Future<void> ensureOnlineLibraryLoaded() => online.loadLibrary();

Widget buildOnlineLobby({String? initialRoomCode}) {
  return online.OnlineLobbyScreen(initialRoomCode: initialRoomCode);
}

/// Shows a short spinner while the deferred online chunk downloads.
class DeferredOnlineLobby extends StatefulWidget {
  const DeferredOnlineLobby({super.key, this.initialRoomCode});

  final String? initialRoomCode;

  @override
  State<DeferredOnlineLobby> createState() => _DeferredOnlineLobbyState();
}

class _DeferredOnlineLobbyState extends State<DeferredOnlineLobby> {
  late final Future<void> _loading = ensureOnlineLibraryLoaded();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _loading,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('正在加载联机模块…'),
                ],
              ),
            ),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Text('联机模块加载失败：${snapshot.error}'),
            ),
          );
        }
        return buildOnlineLobby(initialRoomCode: widget.initialRoomCode);
      },
    );
  }
}
