import 'dart:convert';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presence_employes/core/network/api_error.dart';
import 'package:presence_employes/core/theme/app_theme.dart';
import 'package:presence_employes/core/widgets/app_widgets.dart';
import 'package:presence_employes/features/requests/data/requests_repository.dart';
import 'package:presence_employes/features/requests/domain/leave_request.dart';
import 'package:presence_employes/features/requests/presentation/my_requests_page.dart';
import 'package:presence_employes/features/requests/presentation/new_request_page.dart';
import 'package:presence_employes/features/requests/presentation/team_requests_page.dart';

// Tests demandes — Honoré — issue #14 (demandes et validation RH).

LeaveRequest sample({
  int id = 1,
  int userId = 7,
  RequestType type = RequestType.leave,
  RequestStatus status = RequestStatus.pending,
  String reason = 'Congé familial',
  String? reviewComment,
  String? requesterName,
}) => LeaveRequest(
  id: id,
  userId: userId,
  type: type,
  status: status,
  startDate: DateTime(2026, 12, 24),
  endDate: DateTime(2026, 12, 26),
  reason: reason,
  reviewComment: reviewComment,
  requesterName: requesterName,
);

class FakeRequestsRepository implements RequestsRepository {
  FakeRequestsRepository({List<LeaveRequest>? mine, List<LeaveRequest>? team})
    : mine = mine ?? [],
      team = team ?? [];

  List<LeaveRequest> mine;
  List<LeaveRequest> team;
  Object? createError;
  Object? uploadError;
  int createCalls = 0;
  int uploadCalls = 0;
  String? uploadedFileName;
  Uint8List? uploadedBytes;
  final approvedIds = <int>[];
  final rejected = <(int, String)>[];

  List<LeaveRequest> _filter(List<LeaveRequest> list, RequestStatus? status) =>
      status == null ? list : list.where((r) => r.status == status).toList();

  @override
  Future<List<LeaveRequest>> myRequests({RequestStatus? status}) async =>
      _filter(mine, status);

  @override
  Future<List<LeaveRequest>> teamRequests({RequestStatus? status}) async =>
      _filter(team, status);

  @override
  Future<LeaveRequest> create({
    required RequestType type,
    required DateTime startDate,
    required DateTime endDate,
    required String reason,
  }) async {
    createCalls++;
    if (createError != null) throw createError!;
    final created = sample(id: 99, type: type, reason: reason);
    mine = [created, ...mine];
    return created;
  }

  @override
  Future<LeaveRequest> uploadAttachment(
    int id, {
    required String fileName,
    required Uint8List bytes,
  }) async {
    uploadCalls++;
    uploadedFileName = fileName;
    uploadedBytes = bytes;
    if (uploadError != null) throw uploadError!;
    return sample(id: id);
  }

  @override
  Future<LeaveRequest> approve(int id) async {
    approvedIds.add(id);
    team = team
        .map(
          (r) => r.id == id
              ? sample(
                  id: r.id,
                  userId: r.userId,
                  status: RequestStatus.approved,
                  requesterName: r.requesterName,
                )
              : r,
        )
        .toList();
    return team.firstWhere((r) => r.id == id);
  }

  @override
  Future<LeaveRequest> reject(int id, String comment) async {
    rejected.add((id, comment));
    team = team
        .map(
          (r) => r.id == id
              ? sample(
                  id: r.id,
                  userId: r.userId,
                  status: RequestStatus.rejected,
                  reviewComment: comment,
                  requesterName: r.requesterName,
                )
              : r,
        )
        .toList();
    return team.firstWhere((r) => r.id == id);
  }
}

Widget app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

/// Écran haut pour que tout le formulaire soit construit d'un coup.
Future<void> pumpTall(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(900, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app(home));
  await tester.pumpAndSettle();
}

void main() {
  group('modèle LeaveRequest', () {
    test('fromJson complet avec utilisateur imbriqué', () {
      final r = LeaveRequest.fromJson({
        'id': 5,
        'user_id': 1,
        'type': 'absence',
        'start_date': '2026-12-24',
        'end_date': '2026-12-26',
        'reason': 'Rendez-vous médical',
        'attachment_url': 'https://exemple.test/justificatif.pdf',
        'status': 'rejected',
        'review_comment': 'Effectif insuffisant',
        'reviewed_by': 2,
        'user': {
          'id': 1,
          'name': 'Awa Diallo',
          'matricule': 'EMP-001',
          'department': {'id': 1, 'name': 'Comptabilité'},
        },
      });
      expect(r.type, RequestType.absence);
      expect(r.type.label, 'Absence');
      expect(r.status, RequestStatus.rejected);
      expect(r.status.label, 'Refusée');
      expect(r.status.tone, BadgeTone.red);
      expect(r.requesterLabel, 'Awa Diallo');
      expect(r.requesterMatricule, 'EMP-001');
      expect(r.requesterDepartment, 'Comptabilité');
      expect(r.hasAttachment, isTrue);
      expect(r.periodLabel, 'Du 24 déc. 2026 au 26 déc. 2026');
    });

    test('fromJson tolérant sans utilisateur : repli Employé #id', () {
      final r = LeaveRequest.fromJson({
        'id': 6,
        'user_id': 42,
        'type': 'inconnu',
        'start_date': '2026-12-24',
        'end_date': '2026-12-24',
        'status': 'pending',
      });
      expect(r.requesterLabel, 'Employé #42');
      expect(r.type, RequestType.leave);
      expect(r.status.tone, BadgeTone.orange);
      expect(r.periodLabel, '24 déc. 2026');
      expect(RequestStatus.approved.tone, BadgeTone.green);
      expect(RequestType.justification.label, 'Justification');
    });
  });

  group('repository API (contrat docs/api.md)', () {
    test('endpoints, filtre statut, corps de refus, multipart', () async {
      final captured = <RequestOptions>[];
      final dio = Dio(BaseOptions(baseUrl: 'https://exemple.test/api/v1'));
      dio.httpClientAdapter = _FakeAdapter(captured);
      final repo = ApiRequestsRepository(dio: dio);

      final mine = await repo.myRequests(status: RequestStatus.pending);
      expect(mine.single.requesterLabel, 'Employé #1');
      expect(captured.last.path, '/requests');
      expect(captured.last.queryParameters, {'status': 'pending'});

      await repo.teamRequests();
      expect(captured.last.path, '/requests/team');
      expect(captured.last.queryParameters, isEmpty);

      await repo.create(
        type: RequestType.leave,
        startDate: DateTime(2026, 12, 24),
        endDate: DateTime(2026, 12, 26),
        reason: 'Congé familial',
      );
      expect(captured.last.method, 'POST');
      expect(captured.last.path, '/requests');
      expect(captured.last.data, {
        'type': 'leave',
        'start_date': '2026-12-24',
        'end_date': '2026-12-26',
        'reason': 'Congé familial',
      });

      await repo.approve(5);
      expect(captured.last.path, '/requests/5/approve');

      await repo.reject(5, 'Effectif insuffisant');
      expect(captured.last.path, '/requests/5/reject');
      expect(captured.last.data, {'comment': 'Effectif insuffisant'});

      await repo.uploadAttachment(
        5,
        fileName: 'justificatif-test.pdf',
        bytes: Uint8List.fromList(utf8.encode('pdf')),
      );
      expect(captured.last.path, '/requests/5/attachment');
      final formData = captured.last.data as FormData;
      expect(formData.files.single.key, 'file');
      expect(formData.files.single.value.filename, 'justificatif-test.pdf');
      expect(formData.files.single.value.length, 3);

      await expectLater(
        repo.uploadAttachment(5, fileName: 'vide.pdf', bytes: Uint8List(0)),
        throwsA(isA<ApiException>()),
      );
    });
  });

  group('Mes demandes', () {
    testWidgets('liste, filtre par statut et motif de refus visible', (
      tester,
    ) async {
      final repo = FakeRequestsRepository(
        mine: [
          sample(id: 1, reason: 'Congé familial'),
          sample(
            id: 2,
            type: RequestType.absence,
            status: RequestStatus.rejected,
            reason: 'Rendez-vous médical',
            reviewComment: 'Effectif insuffisant ce jour-là',
          ),
        ],
      );
      await tester.pumpWidget(app(MyRequestsPage(repository: repo)));
      await tester.pumpAndSettle();

      expect(find.text('Mes demandes'), findsOneWidget);
      expect(find.text('Congé familial'), findsOneWidget);
      expect(find.text('En attente'), findsWidgets);
      expect(find.text('Motif du refus'), findsOneWidget);
      expect(find.text('Effectif insuffisant ce jour-là'), findsOneWidget);

      await tester.tap(find.text('Refusées'));
      await tester.pumpAndSettle();
      expect(find.text('Congé familial'), findsNothing);
      expect(find.text('Rendez-vous médical'), findsOneWidget);

      await tester.tap(find.text('Approuvées'));
      await tester.pumpAndSettle();
      expect(find.text('Aucun résultat'), findsOneWidget);
    });

    testWidgets('état vide sans demande', (tester) async {
      await tester.pumpWidget(
        app(MyRequestsPage(repository: FakeRequestsRepository())),
      );
      await tester.pumpAndSettle();
      expect(find.text('Aucune demande'), findsOneWidget);
      expect(find.text('Nouvelle demande'), findsOneWidget);
    });
  });

  group('Nouvelle demande', () {
    testWidgets('validation : fin avant début et motif vide bloquent', (
      tester,
    ) async {
      final repo = FakeRequestsRepository();
      await pumpTall(
        tester,
        NewRequestPage(
          repository: repo,
          initialStartDate: DateTime(2026, 12, 26),
          initialEndDate: DateTime(2026, 12, 24),
        ),
      );

      await tester.tap(find.text('Envoyer la demande'));
      await tester.pumpAndSettle();

      expect(
        find.text('La date de fin doit être après la date de début.'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.byType(TextFormField));
      await tester.pumpAndSettle();
      expect(find.textContaining('Expliquez le motif'), findsOneWidget);
      expect(repo.createCalls, 0);
    });

    testWidgets('envoi réussi : retour et liste rafraîchie', (tester) async {
      final repo = FakeRequestsRepository();
      await pumpTall(tester, MyRequestsPage(repository: repo));

      await tester.tap(find.text('Nouvelle demande'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField),
        'Congé pour raison familiale',
      );
      await tester.tap(find.text('Envoyer la demande'));
      await tester.pumpAndSettle();

      expect(repo.createCalls, 1);
      expect(find.text('Mes demandes'), findsOneWidget);
      expect(find.text('Congé pour raison familiale'), findsOneWidget);
      expect(find.text('Demande envoyée au responsable.'), findsOneWidget);
    });

    testWidgets('conflit 409 affiché, formulaire conservé', (tester) async {
      final repo = FakeRequestsRepository()
        ..createError = const ApiException(
          'Une demande existe déjà sur cette période.',
          statusCode: 409,
        );
      await pumpTall(tester, NewRequestPage(repository: repo));

      await tester.enterText(find.byType(TextFormField), 'Congé familial');
      await tester.tap(find.text('Envoyer la demande'));
      await tester.pumpAndSettle();

      expect(
        find.text('Une demande existe déjà sur cette période.'),
        findsOneWidget,
      );
      expect(find.text('Nouvelle demande'), findsOneWidget);
    });

    testWidgets('sélecteur : PDF choisi, nom affiché et envoyé', (
      tester,
    ) async {
      final repo = FakeRequestsRepository();
      await pumpTall(
        tester,
        NewRequestPage(
          repository: repo,
          attachmentPicker: () async => _FakePlatformFile(
            'justificatif.pdf',
            Uint8List.fromList(utf8.encode('pdf')),
          ),
        ),
      );

      await tester.enterText(find.byType(TextFormField), 'Justification');
      await tester.tap(find.text('Choisir un justificatif'));
      await tester.pumpAndSettle();
      expect(find.text('justificatif.pdf'), findsOneWidget);

      await tester.tap(find.text('Envoyer la demande'));
      await tester.pumpAndSettle();

      expect(repo.createCalls, 1);
      expect(repo.uploadCalls, 1);
      expect(repo.uploadedFileName, 'justificatif.pdf');
      expect(repo.uploadedBytes, utf8.encode('pdf'));
    });

    testWidgets("échec du justificatif signalé sans perdre la demande", (
      tester,
    ) async {
      final repo = FakeRequestsRepository()
        ..uploadError = const ApiException('Fichier trop volumineux.');
      await pumpTall(
        tester,
        MyRequestsPage(
          repository: repo,
          attachmentPicker: () async => _FakePlatformFile(
            'justificatif.pdf',
            Uint8List.fromList(utf8.encode('pdf')),
          ),
        ),
      );

      await tester.tap(find.text('Nouvelle demande'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Justification');
      await tester.tap(find.text('Choisir un justificatif'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Envoyer la demande'));
      await tester.pumpAndSettle();

      expect(repo.createCalls, 1);
      expect(repo.uploadCalls, 1);
      expect(find.text('Mes demandes'), findsOneWidget);
      expect(find.textContaining("n'a pas pu être joint"), findsOneWidget);
    });
  });

  group('Demandes à valider (RH / Directeur)', () {
    testWidgets('approbation avec confirmation, liste rafraîchie', (
      tester,
    ) async {
      final repo = FakeRequestsRepository(
        team: [sample(id: 3, userId: 7, requesterName: 'Awa Diallo')],
      );
      await tester.pumpWidget(
        app(TeamRequestsPage(repository: repo, currentUserId: 1)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Awa Diallo'), findsOneWidget);

      await tester.tap(find.text('Awa Diallo'));
      await tester.pumpAndSettle();
      expect(find.text('Approuver'), findsOneWidget);
      expect(find.text('Refuser'), findsOneWidget);

      await tester.tap(find.text('Approuver'));
      await tester.pumpAndSettle();
      expect(find.text('Approuver la demande'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Approuver'));
      await tester.pumpAndSettle();
      expect(repo.approvedIds, [3]);
      expect(find.text('Demande approuvée.'), findsOneWidget);
      // Filtre « En attente » actif : la demande traitée disparaît.
      expect(find.text('Aucune demande en attente'), findsOneWidget);
    });

    testWidgets('refus impossible sans commentaire, puis refus envoyé', (
      tester,
    ) async {
      final repo = FakeRequestsRepository(
        team: [sample(id: 4, userId: 8, requesterName: 'Jean Martin')],
      );
      await tester.pumpWidget(
        app(TeamRequestsPage(repository: repo, currentUserId: 1)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Jean Martin'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Refuser'));
      await tester.pumpAndSettle();

      final refuseButton = find.widgetWithText(FilledButton, 'Refuser');
      expect(tester.widget<FilledButton>(refuseButton).onPressed, isNull);

      await tester.enterText(
        find.byType(TextField),
        'Effectif insuffisant ce jour-là',
      );
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(refuseButton).onPressed, isNotNull);

      await tester.tap(refuseButton);
      await tester.pumpAndSettle();
      expect(repo.rejected, [(4, 'Effectif insuffisant ce jour-là')]);
      expect(find.text('Demande refusée.'), findsOneWidget);
    });

    testWidgets('propre demande : actions masquées avec mention', (
      tester,
    ) async {
      final repo = FakeRequestsRepository(
        team: [sample(id: 5, userId: 1, requesterName: 'Moi Même')],
      );
      await tester.pumpWidget(
        app(TeamRequestsPage(repository: repo, currentUserId: 1)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Moi Même'));
      await tester.pumpAndSettle();
      expect(find.textContaining('votre propre demande'), findsOneWidget);
      expect(find.text('Approuver'), findsNothing);
      expect(find.text('Refuser'), findsNothing);
    });
  });
}

/// Adaptateur Dio factice : capture les requêtes, répond selon le contrat.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.captured);

  final List<RequestOptions> captured;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    captured.add(options);
    await requestStream?.drain<void>();
    final isList = options.method == 'GET';
    final item = {
      'id': 5,
      'user_id': 1,
      'type': 'leave',
      'start_date': '2026-12-24',
      'end_date': '2026-12-26',
      'reason': 'Congé familial',
      'attachment_url': null,
      'status': 'pending',
      'review_comment': null,
    };
    final body = jsonEncode({
      'data': isList ? [item] : item,
    });
    return ResponseBody.fromString(
      body,
      isList ? 200 : 201,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

final class _FakePlatformFile extends PlatformFile {
  _FakePlatformFile(this.name, this.bytes);

  @override
  final String name;
  final Uint8List bytes;

  @override
  Uri get uri => Uri.file('/tmp/$name');

  @override
  XFile get xFile => XFile.fromData(bytes, name: name);

  @override
  int? lengthSync() => bytes.length;

  @override
  Future<int?> length() async => bytes.length;

  @override
  Future<Uint8List> readAsBytes() async => bytes;

  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(bytes);
}
