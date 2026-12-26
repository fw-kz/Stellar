import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/pages/player/controller/player_models.dart';
import 'package:kazumi/pages/player/controller/player_syncplay_controller.dart';
import 'package:kazumi/pages/player/syncplay_chat.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:logger/logger.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

void main() {
  Widget overlay(Stream<SyncPlayChatMessage> messages, {double height = 390}) =>
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 844,
              height: height,
              child: SyncPlayChatOverlay(
                messages: messages,
                controlsVisible: true,
              ),
            ),
          ),
        ),
      );

  testWidgets('messages appear with a name, then clear by themselves',
      (tester) async {
    final messages = StreamController<SyncPlayChatMessage>.broadcast();
    addTearDown(messages.close);
    await tester.pumpWidget(overlay(messages.stream));

    messages.add(SyncPlayChatMessage(username: 'Mina', message: 'Ready?'));
    messages.add(SyncPlayChatMessage(
        username: 'Sam', message: 'Go', fromRemote: false));
    await tester.pumpAndSettle();
    expect(find.text('Mina  Ready?', findRichText: true), findsOneWidget);
    expect(find.text('You  Go', findRichText: true), findsOneWidget);

    await tester.pump(SyncPlayChatOverlay.visibleFor);
    await tester.pumpAndSettle();
    expect(find.textContaining('Ready?', findRichText: true), findsNothing);
    expect(find.textContaining('Go', findRichText: true), findsNothing);
  });

  testWidgets('a busy room keeps only the newest, even in a short player',
      (tester) async {
    final messages = StreamController<SyncPlayChatMessage>.broadcast();
    addTearDown(messages.close);
    await tester.pumpWidget(overlay(messages.stream, height: 160));

    for (var i = 1; i <= 6; i++) {
      messages.add(SyncPlayChatMessage(username: 'Mina', message: 'No $i'));
    }
    await tester.pumpAndSettle();
    expect(find.textContaining('No 2', findRichText: true), findsNothing);
    expect(find.textContaining('No 6', findRichText: true), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(SyncPlayChatOverlay.visibleFor);
    await tester.pumpAndSettle();
  });

  testWidgets('sending trims, clears the box and hands the keyboard back',
      (tester) async {
    final sent = <String>[];
    var done = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SyncPlayChatField(
          onVideo: true,
          onDone: () => done++,
          onSend: (message) async {
            sent.add(message);
            return true;
          },
        ),
      ),
    ));

    final send = find.widgetWithIcon(IconButton, SF.arrowUp);
    expect(tester.widget<IconButton>(send).onPressed, isNull);
    await tester.enterText(find.byType(TextField), '  Hello  ');
    await tester.pump();
    await tester.tap(send);
    await tester.pump();
    expect(sent, ['Hello']);
    expect(done, 1);
    expect(find.text('Hello'), findsNothing);

    await tester.enterText(find.byType(TextField), '   ');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    expect(sent, ['Hello']);
  });

  test('a room carries messages both ways and shows our own only once',
      () async {
    Logger.level = Level.off;
    final directory = await Directory.systemTemp.createTemp('starumi_chat_');
    final originalPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _TestPaths(directory.path);
    Hive.init(directory.path);
    await GStorage.init();
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final heard = <String>[];
    server.listen((socket) {
      void send(Object message) => socket.write('${jsonEncode(message)}\r\n');
      socket
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
        final json = jsonDecode(line) as Map<String, dynamic>;
        if (json.containsKey('Hello')) {
          // A server renames someone whose name is taken.
          send({
            'Hello': {
              'username': '${json['Hello']['username']}_',
              'room': json['Hello']['room'],
            }
          });
        }
        if (json['Chat'] case final String message) {
          heard.add(message);
          send({
            'Chat': {'username': 'Sam_', 'message': message}
          });
          send({
            'Chat': {'username': 'Mina', 'message': 'Hi Sam'}
          });
        }
      }, onError: (_) {});
    });
    final controller = PlayerSyncPlayController(
      bangumiId: () => 1,
      currentEpisode: () => 1,
      currentRoad: () => 0,
      playing: () => false,
      currentPosition: () => Duration.zero,
      playerPosition: () => Duration.zero,
      duration: () => Duration.zero,
      pause: ({bool enableSync = true}) async {},
      play: ({bool enableSync = true}) async {},
      seek: (_, {bool enableSync = true}) async {},
    );
    addTearDown(() async {
      await controller.dispose();
      await server.close();
      await Hive.close();
      PathProviderPlatform.instance = originalPaths;
      await directory.delete(recursive: true);
    });

    expect(await controller.sendChatMessage('Too early'), isFalse);
    await GStorage.putSetting(
        SettingsKeys.syncPlayEndPoint, '127.0.0.1:${server.port}');
    await controller.createRoom('1234', 'Sam', (_, {currentRoad = 0, offset = 0}) async {});
    expect(controller.syncplayRoom, '1234');
    Future<void> until(bool Function() ready) async {
      for (var i = 0; i < 200 && !ready(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }

    await until(() => controller.syncplayController?.username == 'Sam_');

    final shown = <String>[];
    controller.chatStream.listen((message) => shown.add(
        '${message.fromRemote ? message.username : 'You'}: ${message.message}'));
    expect(await controller.sendChatMessage('Hello'), isTrue);
    await until(() => shown.length >= 2);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(heard, ['Hello']);
    expect(shown, ['You: Hello', 'Mina: Hi Sam']);

    await controller.exitRoom();
    expect(await controller.sendChatMessage('Too late'), isFalse);
  });
}

class _TestPaths extends PathProviderPlatform {
  _TestPaths(this.path);
  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
}
