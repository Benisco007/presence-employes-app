import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presence_employes/core/network/api_error.dart';
import 'package:presence_employes/core/theme/app_theme.dart';
import 'package:presence_employes/features/notifications/data/notifications_repository.dart';
import 'package:presence_employes/features/notifications/domain/app_notification.dart';
import 'package:presence_employes/features/notifications/presentation/notifications_page.dart';

AppNotification _notif(
  int id, {
  String type = 'request_approved',
  String title = 'Demande approuvée',
  String body = 'Votre demande de congé a été approuvée.',
  bool read = false,
}) {
  return AppNotification(
    id: id,
    type: type,
    title: title,
    body: body,
    readAt: read ? DateTime(2026, 12, 20, 9) : null,
    createdAt: DateTime(2026, 12, 20, 8, 30),
  );
}

class FakeNotificationsRepository implements NotificationsRepository {
  List<AppNotification> items = [];
  Object? fetchError;
  Object? markReadError;
  final List<int> markedRead = [];
  int fetchCalls = 0;

  @override
  Future<List<AppNotification>> fetch() async {
    fetchCalls++;
    if (fetchError != null) throw fetchError!;
    return items;
  }

  @override
  Future<void> markRead(int id) async {
    if (markReadError != null) throw markReadError!;
    markedRead.add(id);
  }
}

class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

Widget _app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

void main() {
  group('AppNotification', () {
    test('fromJson du contrat, lu / non lu', () {
      final unread = AppNotification.fromJson({
        'id': 1,
        'type': 'request_approved',
        'title': 'Demande approuvée',
        'body': 'Votre demande a été approuvée.',
        'read_at': null,
        'created_at': '2026-12-20T08:30:00+01:00',
      });
      expect(unread.id, 1);
      expect(unread.isRead, isFalse);
      expect(unread.createdAt, isNotNull);

      final read = AppNotification.fromJson({
        'id': 2,
        'type': 'reminder',
        'title': 'Rappel',
        'body': 'Pensez à marquer votre présence.',
        'read_at': '2026-12-20T09:00:00+01:00',
        'created_at': '2026-12-20T07:30:00+01:00',
      });
      expect(read.isRead, isTrue);
      expect(unread.markRead(DateTime(2026, 12, 20)).isRead, isTrue);
    });
  });

  group('ApiNotificationsRepository (adaptateur factice)', () {
    test('fetch et markRead suivent le contrat', () async {
      final adapter = FakeAdapter((options) async {
        if (options.path == '/notifications') {
          return ResponseBody.fromString(
            jsonEncode({
              'data': [
                {
                  'id': 7,
                  'type': 'request_rejected',
                  'title': 'Demande refusée',
                  'body': 'Motif indiqué par votre responsable.',
                  'read_at': null,
                  'created_at': '2026-12-20T08:30:00+01:00',
                },
              ],
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString(
          jsonEncode({'data': null}),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example/api/v1'))
        ..httpClientAdapter = adapter;
      final repository = ApiNotificationsRepository(dio: dio);

      final items = await repository.fetch();
      expect(items, hasLength(1));
      expect(items.single.type, 'request_rejected');
      expect(items.single.isRead, isFalse);

      await repository.markRead(7);
      expect(adapter.requests.last.method, 'POST');
      expect(adapter.requests.last.path, '/notifications/7/read');
    });
  });

  group('NotificationsPage', () {
    testWidgets('liste avec compteur de non lues', (tester) async {
      final repository = FakeNotificationsRepository()
        ..items = [
          _notif(1),
          _notif(
            2,
            type: 'reminder',
            title: 'Rappel de présence',
            body: "Pensez à marquer votre présence à l'arrivée.",
          ),
          _notif(3, title: 'Ancienne notification', read: true),
        ];
      await tester.pumpWidget(_app(NotificationsPage(repository: repository)));
      await tester.pumpAndSettle();

      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('2 non lues'), findsOneWidget);
      expect(find.text('Demande approuvée'), findsOneWidget);
      expect(find.text('Rappel de présence'), findsOneWidget);
      expect(find.text('Ancienne notification'), findsOneWidget);
      expect(find.text('Tout marquer comme lu'), findsOneWidget);
    });

    testWidgets('tap sur une non lue la marque comme lue', (tester) async {
      final repository = FakeNotificationsRepository()
        ..items = [_notif(1), _notif(2, title: 'Autre notification')];
      await tester.pumpWidget(_app(NotificationsPage(repository: repository)));
      await tester.pumpAndSettle();
      expect(find.text('2 non lues'), findsOneWidget);

      await tester.tap(find.text('Demande approuvée'));
      await tester.pumpAndSettle();

      expect(repository.markedRead, [1]);
      expect(find.text('1 non lue'), findsOneWidget);
    });

    testWidgets('échec serveur : la notification redevient non lue', (
      tester,
    ) async {
      final repository = FakeNotificationsRepository()
        ..items = [_notif(1)]
        ..markReadError = const ApiException(
          'Serveur injoignable. Vérifiez votre connexion puis réessayez.',
        );
      await tester.pumpWidget(_app(NotificationsPage(repository: repository)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Demande approuvée'));
      await tester.pumpAndSettle();

      expect(find.text('1 non lue'), findsOneWidget);
      expect(find.textContaining('Serveur injoignable'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });

    testWidgets('tout marquer comme lu boucle sur les non lues', (
      tester,
    ) async {
      final repository = FakeNotificationsRepository()
        ..items = [
          _notif(1),
          _notif(2, title: 'Deuxième'),
          _notif(3, title: 'Déjà lue', read: true),
        ];
      await tester.pumpWidget(_app(NotificationsPage(repository: repository)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tout marquer comme lu'));
      await tester.pumpAndSettle();

      expect(repository.markedRead, [1, 2]);
      expect(find.text('Tout est à jour'), findsOneWidget);
      expect(find.text('Tout marquer comme lu'), findsNothing);
    });

    testWidgets('filtre Non lues', (tester) async {
      final repository = FakeNotificationsRepository()
        ..items = [_notif(1), _notif(2, title: 'Déjà lue', read: true)];
      await tester.pumpWidget(_app(NotificationsPage(repository: repository)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Non lues'));
      await tester.pumpAndSettle();

      expect(find.text('Demande approuvée'), findsOneWidget);
      expect(find.text('Déjà lue'), findsNothing);
    });

    testWidgets('état vide', (tester) async {
      final repository = FakeNotificationsRepository()..items = [];
      await tester.pumpWidget(_app(NotificationsPage(repository: repository)));
      await tester.pumpAndSettle();

      expect(find.text('Aucune notification'), findsOneWidget);
      expect(find.text('Tout est à jour'), findsOneWidget);
      expect(find.text('Tout marquer comme lu'), findsNothing);
    });

    testWidgets('erreur puis réessayer', (tester) async {
      final repository = FakeNotificationsRepository()
        ..fetchError = const ApiException(
          'Serveur injoignable. Vérifiez votre connexion puis réessayez.',
        );
      await tester.pumpWidget(_app(NotificationsPage(repository: repository)));
      await tester.pumpAndSettle();

      expect(find.textContaining('Serveur injoignable'), findsOneWidget);
      expect(find.text('Réessayer'), findsOneWidget);

      repository
        ..fetchError = null
        ..items = [_notif(1)];
      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();

      expect(repository.fetchCalls, 2);
      expect(find.text('Demande approuvée'), findsOneWidget);
    });

    testWidgets('pull-to-refresh recharge la liste', (tester) async {
      final repository = FakeNotificationsRepository()..items = [_notif(1)];
      await tester.pumpWidget(_app(NotificationsPage(repository: repository)));
      await tester.pumpAndSettle();
      expect(repository.fetchCalls, 1);

      repository.items = [_notif(1), _notif(2, title: 'Nouvelle notification')];
      await tester.fling(find.byType(ListView), const Offset(0, 300), 1000);
      await tester.pumpAndSettle();

      expect(repository.fetchCalls, 2);
      expect(find.text('Nouvelle notification'), findsOneWidget);
    });
  });
}
