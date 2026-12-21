import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../auth/presentation/auth_widgets.dart' show authBackground;
import '../data/notifications_repository.dart';
import '../domain/app_notification.dart';

/// Notifications (Mindy, issue #10), fidèle à la maquette de référence :
/// filtres Toutes / Non lues, cartes avec icône par type, point vert et
/// titre en gras pour les non lues, « Tout marquer comme lu ».
///
/// Tap sur une notification : POST /notifications/{id}/read puis
/// marquage local. Pull-to-refresh, états chargement / vide / erreur.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, this.repository});

  final NotificationsRepository? repository;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late final NotificationsRepository _repository =
      widget.repository ?? ApiNotificationsRepository();

  bool _loading = true;
  String? _error;
  List<AppNotification> _notifications = const [];
  bool _unreadOnly = false;
  bool _markingAll = false;

  int get _unreadCount => _notifications.where((n) => !n.isRead).length;

  List<AppNotification> get _visible => _unreadOnly
      ? _notifications.where((n) => !n.isRead).toList()
      : _notifications;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final notifications = await _repository.fetch();
      if (!mounted) return;
      setState(() => _notifications = notifications);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = toApiException(e).message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refresh() async {
    try {
      final notifications = await _repository.fetch();
      if (!mounted) return;
      setState(() {
        _notifications = notifications;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, toApiException(e).message, error: true);
    }
  }

  Future<void> _open(AppNotification notification) async {
    if (notification.isRead) return;
    // Marquage local immédiat, retour arrière si le serveur refuse.
    setState(() {
      _notifications = [
        for (final n in _notifications)
          if (n.id == notification.id) n.markRead(DateTime.now()) else n,
      ];
    });
    try {
      await _repository.markRead(notification.id);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _notifications = [
          for (final n in _notifications)
            if (n.id == notification.id) notification else n,
        ];
      });
      showAppSnackBar(context, toApiException(e).message, error: true);
    }
  }

  Future<void> _markAllRead() async {
    final unread = _notifications.where((n) => !n.isRead).toList();
    if (unread.isEmpty || _markingAll) return;
    setState(() => _markingAll = true);
    var failures = 0;
    for (final notification in unread) {
      try {
        await _repository.markRead(notification.id);
        if (!mounted) return;
        setState(() {
          _notifications = [
            for (final n in _notifications)
              if (n.id == notification.id) n.markRead(DateTime.now()) else n,
          ];
        });
      } catch (_) {
        failures++;
      }
    }
    if (!mounted) return;
    setState(() => _markingAll = false);
    if (failures > 0) {
      showAppSnackBar(
        context,
        failures == 1
            ? "Une notification n'a pas pu être marquée comme lue."
            : "$failures notifications n'ont pas pu être marquées comme lues.",
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final unread = _unreadCount;
    return Scaffold(
      backgroundColor: authBackground,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Notifications'),
            Text(
              unread > 0
                  ? '$unread non lue${unread > 1 ? 's' : ''}'
                  : 'Tout est à jour',
              style: const TextStyle(fontSize: 13, color: Colors.white70),
            ),
          ],
        ),
      ),
      body: _buildBody(unread),
    );
  }

  Widget _buildBody(int unread) {
    if (_loading) return const LoadingState();
    if (_error != null) {
      return ErrorState(message: _error!, onRetry: _load);
    }
    final visible = _visible;
    return RefreshIndicator(
      color: AppTheme.primary,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Row(
            children: [
              ChoiceChip(
                label: const Text('Toutes'),
                selected: !_unreadOnly,
                onSelected: (_) => setState(() => _unreadOnly = false),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Non lues'),
                selected: _unreadOnly,
                onSelected: (_) => setState(() => _unreadOnly = true),
              ),
              const Spacer(),
              if (unread > 0)
                TextButton(
                  onPressed: _markingAll ? null : _markAllRead,
                  child: _markingAll
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : const Text('Tout marquer comme lu'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 64),
              child: EmptyState(
                icon: Icons.notifications_none_outlined,
                title: 'Aucune notification',
                message: _unreadOnly
                    ? 'Vous avez tout lu. Les nouvelles alertes '
                          'apparaîtront ici.'
                    : 'Les rappels et réponses apparaîtront ici.',
              ),
            )
          else
            for (final notification in visible) ...[
              _NotificationCard(
                notification: notification,
                onTap: () => _open(notification),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, bg, fg) = _styleForType(notification.type);
    final read = notification.isRead;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Icon(icon, size: 21, color: fg),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: read
                                  ? FontWeight.w500
                                  : FontWeight.bold,
                            ),
                          ),
                        ),
                        if (!read) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 10,
                            height: 10,
                            margin: const EdgeInsets.only(top: 5),
                            decoration: const BoxDecoration(
                              color: AppTheme.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (notification.body.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        notification.body,
                        style: const TextStyle(
                          fontSize: 14.5,
                          color: Color(0xFF5B625E),
                        ),
                      ),
                    ],
                    if (notification.createdAt != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        formatDateTimeFr(notification.createdAt!.toLocal()),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF7B837F),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Icône et teinte sobres selon le type renvoyé par l'API
  /// (request_approved, request_rejected, rappel de présence…).
  (IconData, Color, Color) _styleForType(String type) {
    final t = type.toLowerCase();
    if (t.contains('approved') || t.contains('approuve')) {
      return (
        Icons.check_circle_outline,
        const Color(0xFFE3F1E7),
        AppTheme.primary,
      );
    }
    if (t.contains('rejected') || t.contains('refus')) {
      return (
        Icons.cancel_outlined,
        const Color(0xFFFBE5E3),
        const Color(0xFFA3261D),
      );
    }
    if (t.contains('request') || t.contains('demande')) {
      return (
        Icons.description_outlined,
        const Color(0xFFE4EDF7),
        const Color(0xFF1F4E80),
      );
    }
    if (t.contains('late') ||
        t.contains('retard') ||
        t.contains('reminder') ||
        t.contains('rappel') ||
        t.contains('alert') ||
        t.contains('alerte')) {
      return (
        Icons.notifications_outlined,
        const Color(0xFFFDEFD9),
        const Color(0xFF8F4B00),
      );
    }
    if (t.contains('attendance') || t.contains('presence')) {
      return (Icons.fingerprint, const Color(0xFFE3F1E7), AppTheme.primary);
    }
    return (
      Icons.info_outline,
      const Color(0xFFECEBE6),
      const Color(0xFF4B5450),
    );
  }
}
