import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/sao_theme.dart';
import '../widgets/sao_widgets.dart';
import '../providers/firestore_provider.dart';
import 'challenges_page.dart';
import 'guild_chat_page.dart';

class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  late String _selectedFilter;

  @override
  void initState() {
    super.initState();
    _selectedFilter = 'All';
  }

  @override
  Widget build(BuildContext context) {
    final appUserAsync = ref.watch(appUserProvider);
    final firestore = FirebaseFirestore.instance;

    return Scaffold(
      backgroundColor: SaoTheme.bgMain(context),
      appBar: AppBar(
        backgroundColor: SaoTheme.bgMain(context),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: SaoTheme.cyan),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            const Icon(Icons.notifications, color: SaoTheme.cyan, size: 20),
            const SizedBox(width: 8),
            NeonText(
              'SYSTEM LOG',
              style: SaoTheme.titleMedium.copyWith(fontSize: 16),
              glowColor: SaoTheme.cyan,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _markAllRead,
            child: Text(
              'MARK ALL READ',
              style: SaoTheme.labelMedium.copyWith(
                color: SaoTheme.cyan,
                fontSize: 11,
                letterSpacing: 1.5,
              ),
            ),
          ),
        ],
      ),
      body: appUserAsync.when(
        data: (user) {
          if (user == null) {
            return _buildEmptyState();
          }
          return Column(
            children: [
              _buildFilterChips(),
              Expanded(
                child: _buildNotificationsList(user.uid, firestore),
              ),
            ],
          );
        },
        loading: () => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(SaoTheme.cyan),
              ),
              const SizedBox(height: 16),
              NeonText(
                'LOADING NOTIFICATIONS',
                style: SaoTheme.labelMedium,
                glowColor: SaoTheme.cyan,
              ),
            ],
          ),
        ),
        error: (err, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error, color: SaoTheme.red, size: 48),
              const SizedBox(height: 16),
              Text(
                'ERROR LOADING NOTIFICATIONS',
                style: SaoTheme.labelMedium.copyWith(color: SaoTheme.red),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChips() {
    final filters = ['All', 'Achievements', 'Guild', 'Challenge', 'Streak'];
    final filterColors = {
      'All': SaoTheme.cyan,
      'Achievements': SaoTheme.gold,
      'Guild': SaoTheme.purple,
      'Challenge': SaoTheme.cyan,
      'Streak': SaoTheme.orange,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: List.generate(
            filters.length,
            (index) {
              final filter = filters[index];
              final isSelected = _selectedFilter == filter;
              final chipColor = filterColors[filter] ?? SaoTheme.cyan;

              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedFilter = filter;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? chipColor
                            : chipColor.withValues(alpha: 0.4),
                        width: isSelected ? 2 : 1.5,
                      ),
                      color: isSelected
                          ? chipColor.withValues(alpha: 0.2)
                          : Colors.transparent,
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: chipColor.withValues(alpha: 0.4),
                                blurRadius: 8,
                                spreadRadius: 0,
                              ),
                            ]
                          : [],
                    ),
                    child: Text(
                      filter,
                      style: SaoTheme.labelMedium.copyWith(
                        color: chipColor,
                        fontSize: 12,
                        letterSpacing: 0.5,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationsList(String userId, FirebaseFirestore firestore) {
    return StreamBuilder<QuerySnapshot>(
      stream: firestore
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .limit(50)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(SaoTheme.cyan),
                ),
                const SizedBox(height: 16),
                NeonText(
                  'FETCHING DATA',
                  style: SaoTheme.labelMedium,
                  glowColor: SaoTheme.cyan,
                ),
              ],
            ),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error, color: SaoTheme.red, size: 48),
                const SizedBox(height: 16),
                Text(
                  '알림을 불러올 수 없습니다. 새로고침해주세요.',
                  style: SaoTheme.labelMedium.copyWith(color: SaoTheme.red),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }

        var notifications = snapshot.data?.docs ?? [];

        // Filter notifications based on selected filter
        if (_selectedFilter != 'All') {
          final filterTypeMap = {
            'Achievements': 'achievement',
            'Guild': 'guild',
            'Challenge': 'challenge',
            'Streak': 'streak',
          };
          final filterType = filterTypeMap[_selectedFilter];
          if (filterType != null) {
            notifications = notifications
                .where((doc) {
                  final type = (doc.data() as Map<String, dynamic>)['type']
                          as String? ??
                      'system';
                  return type.toLowerCase() == filterType;
                })
                .toList();
          }
        }

        if (notifications.isEmpty) {
          return _buildEmptyState();
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          itemCount: notifications.length + 1,
          itemBuilder: (context, index) {
            if (index == notifications.length) {
              return Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 24),
                child: NeonButton(
                  text: 'CLEAR ALL',
                  onPressed: () => _confirmClearAll(userId),
                  color: SaoTheme.red,
                  filled: false,
                ),
              );
            }

            final doc = notifications[index];
            final data = doc.data() as Map<String, dynamic>;
            final notifId = doc.id;

            return _buildNotificationCard(
              notifId: notifId,
              data: data,
              onRead: () => _markAsRead(notifId),
            );
          },
        );
      },
    );
  }

  Widget _buildNotificationCard({
    required String notifId,
    required Map<String, dynamic> data,
    required VoidCallback onRead,
  }) {
    final type = data['type'] as String? ?? 'system';
    final title = data['title'] as String? ?? 'Notification';
    final body = (data['message'] ?? data['body'] ?? '') as String;
    final isRead = data['isRead'] as bool? ?? false;
    final createdAt = (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();

    final (icon, glowColor) = _getIconAndColor(type);
    final timeAgo = _formatTimeAgo(createdAt);

    return InkWell(
      onTap: () {
        if (!isRead) {
          onRead();
        }
        _navigateToNotificationTarget(type, data);
      },
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border(
              left: BorderSide(
                color: isRead ? Colors.transparent : SaoTheme.cyan,
                width: isRead ? 0 : 4,
              ),
            ),
            boxShadow: isRead
                ? []
                : [
                    BoxShadow(
                      color: SaoTheme.cyan.withValues(alpha: 0.4),
                      blurRadius: 16,
                      spreadRadius: 2,
                    ),
                  ],
          ),
          child: GlassPanel(
            borderColor: isRead ? SaoTheme.glassBorder : glowColor.withValues(alpha: 0.6),
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Icon with glow background
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: glowColor.withValues(alpha: 0.15),
                    border: Border.all(
                      color: glowColor.withValues(alpha: 0.4),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: glowColor.withValues(alpha: 0.3),
                        blurRadius: 12,
                        spreadRadius: 0,
                      ),
                    ],
                  ),
                  child: Icon(
                    icon,
                    color: glowColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                // Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: SaoTheme.labelLarge.copyWith(
                                color: SaoTheme.textPrimary,
                                fontSize: 14,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (!isRead)
                            Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: SaoTheme.cyan,
                                  boxShadow: [
                                    BoxShadow(
                                      color: SaoTheme.cyan.withValues(alpha: 0.6),
                                      blurRadius: 6,
                                      spreadRadius: 0,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      if (body.isNotEmpty)
                        Text(
                          body,
                          style: SaoTheme.bodyMedium,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      const SizedBox(height: 6),
                      Text(
                        timeAgo,
                        style: SaoTheme.labelMedium.copyWith(
                          color: SaoTheme.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: SaoTheme.cyan.withValues(alpha: 0.1),
              border: Border.all(
                color: SaoTheme.cyan.withValues(alpha: 0.3),
                width: 2,
              ),
            ),
            child: const Icon(
              Icons.notifications_off_rounded,
              color: SaoTheme.cyan,
              size: 40,
            ),
          ),
          const SizedBox(height: 24),
          NeonText(
            'NO NOTIFICATIONS',
            style: SaoTheme.titleSmall.copyWith(letterSpacing: 2.5),
            glowColor: SaoTheme.cyan,
          ),
          const SizedBox(height: 8),
          Text(
            'YOUR NOTIFICATION PANEL IS CLEAR',
            style: SaoTheme.labelMedium.copyWith(
              color: SaoTheme.textMuted,
              letterSpacing: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  (IconData, Color) _getIconAndColor(String type) {
    switch (type.toLowerCase()) {
      case 'achievement':
        return (Icons.emoji_events, SaoTheme.gold);
      case 'guild':
        return (Icons.shield, SaoTheme.purple);
      case 'challenge':
        return (Icons.sports_mma, SaoTheme.cyan);
      case 'streak':
        return (Icons.local_fire_department, SaoTheme.orange);
      case 'level':
        return (Icons.star, SaoTheme.green);
      case 'system':
      default:
        return (Icons.info_rounded, SaoTheme.textPrimary);
    }
  }

  String _formatTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'JUST NOW';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}분 전';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}시간 전';
    } else if (difference.inDays == 1) {
      return '어제';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}일 전';
    } else if (difference.inDays < 30) {
      final weeks = (difference.inDays / 7).floor();
      return '$weeks주 전';
    } else {
      final months = (difference.inDays / 30).floor();
      return '$months개월 전';
    }
  }

  void _navigateToNotificationTarget(String type, Map<String, dynamic> data) {
    switch (type.toLowerCase()) {
      case 'challenge':
        Navigator.pop(context); // 알림 페이지 닫기
        // ChallengesPage 열기
        Navigator.push(context, MaterialPageRoute(builder: (_) => const ChallengesPage()));
        break;
      case 'guild':
        final guildId = data['guildId'] as String?;
        if (guildId != null) {
          Navigator.pop(context);
          Navigator.push(context, MaterialPageRoute(
            builder: (_) => GuildChatPage(guildId: guildId, guildName: 'Guild'),
          ));
        }
        break;
      case 'achievement':
      case 'level':
        // 스테이터스 페이지로 이동 (탭 인덱스 2)
        Navigator.pop(context);
        break;
      case 'streak':
        // 대시보드로 이동
        Navigator.pop(context);
        break;
    }
  }

  Future<void> _markAsRead(String notifId) async {
    try {
      await FirebaseFirestore.instance
          .collection('notifications')
          .doc(notifId)
          .update({'isRead': true});
    } catch (e) {
      print('Error marking notification as read: $e');
    }
  }

  Future<void> _markAllRead() async {
    try {
      final appUser = ref.read(appUserProvider).value;
      if (appUser == null) return;

      final snapshot = await FirebaseFirestore.instance
          .collection('notifications')
          .where('userId', isEqualTo: appUser.uid)
          .where('isRead', isEqualTo: false)
          .get();

      for (final doc in snapshot.docs) {
        await doc.reference.update({'isRead': true});
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'ALL NOTIFICATIONS MARKED AS READ',
              style: SaoTheme.labelMedium.copyWith(
                color: SaoTheme.bgMain(context),
              ),
            ),
            backgroundColor: SaoTheme.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '알림 읽기 처리에 실패했습니다. 다시 시도해주세요.',
              style: SaoTheme.labelMedium.copyWith(
                color: SaoTheme.bgMain(context),
              ),
            ),
            backgroundColor: SaoTheme.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _confirmClearAll(String userId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: SaoTheme.bgMain(context),
        title: NeonText(
          'CLEAR ALL',
          style: SaoTheme.titleSmall,
          glowColor: SaoTheme.red,
        ),
        content: Text(
          '모든 알림을 삭제하시겠습니까? 이 작업은 되돌릴 수 없습니다.',
          style: SaoTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'CANCEL',
              style: SaoTheme.labelMedium.copyWith(color: SaoTheme.cyan),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'DELETE ALL',
              style: SaoTheme.labelMedium.copyWith(color: SaoTheme.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      _clearAllNotifications(userId);
    }
  }

  Future<void> _clearAllNotifications(String userId) async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .get();

      for (final doc in snapshot.docs) {
        await doc.reference.delete();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'ALL NOTIFICATIONS CLEARED',
              style: SaoTheme.labelMedium.copyWith(
                color: SaoTheme.bgMain(context),
              ),
            ),
            backgroundColor: SaoTheme.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '알림 삭제에 실패했습니다. 다시 시도해주세요.',
              style: SaoTheme.labelMedium.copyWith(
                color: SaoTheme.bgMain(context),
              ),
            ),
            backgroundColor: SaoTheme.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }
}
