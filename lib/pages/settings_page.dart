import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import '../utils/sao_theme.dart';
import '../widgets/sao_widgets.dart';
import '../models/app_user.dart';
import '../providers/auth_provider.dart';
import '../providers/firestore_provider.dart';
import '../providers/theme_provider.dart';

/// SAO-styled Settings page for the Hawthorne study app
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  // Local state for sliders (synchronized from user data)
  late double _dailyStudyGoal;
  late double _dailySessionGoal;
  late double _weeklyStudyGoal;

  // Notification preferences
  late bool _studyReminders;
  late bool _guildNotifications;
  late bool _achievementAlerts;

  // Loading state for save operation
  bool _isSaving = false;

  // Feedback state
  final _feedbackController = TextEditingController();
  String _feedbackCategory = 'BUG_REPORT';
  bool _isSendingFeedback = false;

  @override
  void initState() {
    super.initState();
    // Initialize with default values (will be overridden when appUserProvider loads)
    _dailyStudyGoal = 120;
    _dailySessionGoal = 3;
    _weeklyStudyGoal = 600;
    _studyReminders = true;
    _guildNotifications = true;
    _achievementAlerts = true;
    _loadNotificationPreferences();
  }

  @override
  void dispose() {
    _feedbackController.dispose();
    super.dispose();
  }

  Future<void> _loadNotificationPreferences() async {
    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      final prefs = await firestoreService.getNotificationPreferences();
      if (mounted) {
        setState(() {
          _studyReminders = prefs['studyReminders'] ?? true;
          _guildNotifications = prefs['guildNotifications'] ?? true;
          _achievementAlerts = prefs['achievementAlerts'] ?? true;
        });
      }
    } catch (e) {
      // Use defaults on error
    }
  }

  @override
  Widget build(BuildContext context) {
    final appUserAsync = ref.watch(appUserProvider);

    // Update local state when user data loads
    appUserAsync.whenData((user) {
      if (user != null && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() {
              _dailyStudyGoal = user.dailyStudyGoalMinutes.toDouble();
              _dailySessionGoal = user.dailySessionGoal.toDouble();
              _weeklyStudyGoal = user.weeklyStudyGoalMinutes.toDouble();
              // Note: notification prefs would typically be stored separately
              // For now, we'll use the defaults defined above
            });
          }
        });
      }
    });

    return Scaffold(
      backgroundColor: SaoTheme.bgMain(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: SaoTheme.cyan),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'SYSTEM SETTINGS',
          style: SaoTheme.labelLarge.copyWith(
            color: SaoTheme.cyan,
            fontSize: 18,
            letterSpacing: 3,
          ),
        ),
      ),
      body: appUserAsync.when(
        data: (user) {
          if (user == null) {
            return _buildNotAuthenticatedView();
          }
          return _buildSettingsContent(user);
        },
        loading: () => Center(
          child: NeonText(
            'LOADING_DATA',
            style: SaoTheme.labelLarge,
            glowColor: SaoTheme.cyan,
          ),
        ),
        error: (error, stack) => Center(
          child: NeonText(
            'ERROR_LOADING',
            style: SaoTheme.labelMedium,
            glowColor: SaoTheme.red,
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsContent(AppUser user) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // ═══════════════════════════════════════════════════════════
            // Profile Section
            // ═══════════════════════════════════════════════════════════
            _buildProfileSection(user),
            const SizedBox(height: 16),

            // ═══════════════════════════════════════════════════════════
            // Study Goals Section
            // ═══════════════════════════════════════════════════════════
            _buildStudyGoalsSection(user),
            const SizedBox(height: 16),

            // ═══════════════════════════════════════════════════════════
            // Notifications Section
            // ═══════════════════════════════════════════════════════════
            _buildNotificationsSection(),
            const SizedBox(height: 16),

            // ═══════════════════════════════════════════════════════════
            // App Settings Section
            // ═══════════════════════════════════════════════════════════
            _buildAppSettingsSection(),
            const SizedBox(height: 16),

            // ═══════════════════════════════════════════════════════════
            // Feedback Section
            // ═══════════════════════════════════════════════════════════
            _buildFeedbackSection(),
            const SizedBox(height: 16),

            // ═══════════════════════════════════════════════════════════
            // Account Section
            // ═══════════════════════════════════════════════════════════
            _buildAccountSection(),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileSection(AppUser user) {
    return GlassPanel(
      borderColor: SaoTheme.cyan,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Profile header with avatar
          Row(
            children: [
              // Avatar
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: SaoTheme.cyan, width: 2),
                  boxShadow: SaoTheme.cyanGlow(blur: 8),
                ),
                child: CircleAvatar(
                  radius: 32,
                  backgroundColor: SaoTheme.bgCardOf(context),
                  backgroundImage:
                      user.photoURL.isNotEmpty ? NetworkImage(user.photoURL) : null,
                  child: user.photoURL.isEmpty
                      ? const Icon(Icons.person, color: SaoTheme.cyan, size: 32)
                      : null,
                ),
              ),
              const SizedBox(width: 16),

              // User info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NeonText(
                      user.displayName,
                      style: SaoTheme.titleSmall,
                      glowColor: SaoTheme.green,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      user.email,
                      style: SaoTheme.bodyMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),

                    // Rank badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _getRankColor(user.rank).withValues(alpha: 0.3),
                        border: Border.all(
                          color: _getRankColor(user.rank),
                          width: 1,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'RANK: ${user.rank} | LV. ${user.level}',
                        style: SaoTheme.labelMedium.copyWith(
                          color: _getRankColor(user.rank),
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Edit Profile button
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: SaoTheme.cyan, width: 1.5),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
              onPressed: () => _showEditProfileDialog(user),
              child: Text(
                'EDIT',
                style: SaoTheme.labelMedium.copyWith(
                  color: SaoTheme.cyan,
                  fontSize: 11,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudyGoalsSection(AppUser user) {
    return GlassPanel(
      borderColor: SaoTheme.cyan,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          NeonText(
            '◆ STUDY GOALS',
            style: SaoTheme.titleSmall.copyWith(
              color: SaoTheme.cyan.withValues(alpha: 0.8),
            ),
            glowColor: SaoTheme.cyan.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),

          // Daily study goal slider
          _buildGoalSlider(
            label: 'DAILY STUDY GOAL',
            value: _dailyStudyGoal,
            min: 30,
            max: 300,
            divisions: 9,
            onChanged: (value) => setState(() => _dailyStudyGoal = value),
            unit: 'MIN',
          ),
          const SizedBox(height: 16),

          // Daily session goal slider
          _buildGoalSlider(
            label: 'DAILY SESSION GOAL',
            value: _dailySessionGoal,
            min: 1,
            max: 10,
            divisions: 9,
            onChanged: (value) => setState(() => _dailySessionGoal = value),
            unit: 'SESSIONS',
          ),
          const SizedBox(height: 16),

          // Weekly study goal slider
          _buildGoalSlider(
            label: 'WEEKLY STUDY GOAL',
            value: _weeklyStudyGoal / 60,
            min: 1,
            max: 30,
            divisions: 29,
            onChanged: (value) => setState(() => _weeklyStudyGoal = value * 60),
            unit: 'HOURS',
          ),
          const SizedBox(height: 16),

          // Save button
          SizedBox(
            width: double.infinity,
            child: _isSaving
                ? Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: SaoTheme.cyan.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: SaoTheme.cyan, width: 1.5),
                    ),
                    child: Center(
                      child: Text(
                        'SAVING...',
                        style: SaoTheme.labelMedium.copyWith(
                          color: SaoTheme.cyan,
                        ),
                      ),
                    ),
                  )
                : NeonButton(
                    text: 'SAVE GOALS',
                    filled: true,
                    color: SaoTheme.green,
                    onPressed: () => _saveStudyGoals(user.uid),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildGoalSlider({
    required String label,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
    required String unit,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: SaoTheme.labelMedium.copyWith(
                color: SaoTheme.cyan,
                fontSize: 10,
              ),
            ),
            NeonText(
              '${value.toInt()} $unit',
              style: SaoTheme.labelMedium.copyWith(fontSize: 12),
              glowColor: SaoTheme.cyan,
            ),
          ],
        ),
        const SizedBox(height: 8),
        SliderTheme(
          data: SliderThemeData(
            trackHeight: 6,
            thumbShape: const RoundSliderThumbShape(
              enabledThumbRadius: 8,
              elevation: 4,
            ),
            activeTrackColor: SaoTheme.cyan,
            inactiveTrackColor: SaoTheme.cyan.withValues(alpha: 0.2),
            thumbColor: SaoTheme.cyan,
            overlayColor: SaoTheme.cyan.withValues(alpha: 0.3),
          ),
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _buildNotificationsSection() {
    return GlassPanel(
      borderColor: SaoTheme.cyan,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          NeonText(
            '◆ NOTIFICATIONS',
            style: SaoTheme.titleSmall.copyWith(
              color: SaoTheme.cyan.withValues(alpha: 0.8),
            ),
            glowColor: SaoTheme.cyan.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),

          // Study Reminders toggle
          _buildNotificationTile(
            label: 'STUDY REMINDERS',
            value: _studyReminders,
            onChanged: (value) {
              setState(() => _studyReminders = value);
              _saveNotificationPreferences();
            },
          ),
          const SizedBox(height: 12),

          // Guild Notifications toggle
          _buildNotificationTile(
            label: 'GUILD NOTIFICATIONS',
            value: _guildNotifications,
            onChanged: (value) {
              setState(() => _guildNotifications = value);
              _saveNotificationPreferences();
            },
          ),
          const SizedBox(height: 12),

          // Achievement Alerts toggle
          _buildNotificationTile(
            label: 'ACHIEVEMENT ALERTS',
            value: _achievementAlerts,
            onChanged: (value) {
              setState(() => _achievementAlerts = value);
              _saveNotificationPreferences();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationTile({
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: SaoTheme.bgMain(context).withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: SaoTheme.cyan.withValues(alpha: 0.2),
          width: 0.5,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: SaoTheme.labelMedium.copyWith(
              color: SaoTheme.textPrimaryOf(context),
              fontSize: 12,
            ),
          ),
          _buildCustomSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _buildCustomSwitch({
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Semantics(
      toggled: value,
      label: value ? 'On' : 'Off',
      child: GestureDetector(
        onTap: () => onChanged(!value),
        child: SizedBox(
          height: 48,
          child: Center(
            child: Container(
              width: 50,
              height: 28,
        decoration: BoxDecoration(
          color: value ? SaoTheme.cyan.withValues(alpha: 0.3) : SaoTheme.bgMain(context),
          border: Border.all(
            color: value ? SaoTheme.cyan : SaoTheme.textMuted,
            width: 1.5,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Stack(
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: value ? SaoTheme.cyan : SaoTheme.textMuted,
                  shape: BoxShape.circle,
                  boxShadow: value
                      ? SaoTheme.cyanGlow(blur: 6)
                      : [
                          BoxShadow(
                            color: SaoTheme.textMuted.withValues(alpha: 0.3),
                            blurRadius: 4,
                          ),
                        ],
                ),
              ),
            ),
          ],
        ),
      ),
      ),
      ),
      ),
    );
  }

  Widget _buildAppSettingsSection() {
    return GlassPanel(
      borderColor: SaoTheme.cyan,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          NeonText(
            '◆ APP CONFIGURATION',
            style: SaoTheme.titleSmall.copyWith(
              color: SaoTheme.cyan.withValues(alpha: 0.8),
            ),
            glowColor: SaoTheme.cyan.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),

          // Theme toggle (Light/Dark)
          Container(
            decoration: BoxDecoration(
              color: SaoTheme.bgMain(context).withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: SaoTheme.cyan.withValues(alpha: 0.2),
                width: 0.5,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'THEME',
                  style: SaoTheme.labelMedium.copyWith(
                    color: SaoTheme.cyan,
                    fontSize: 12,
                  ),
                ),
                Row(
                  children: [
                    Text(
                      ref.watch(themeProvider) == SaoThemeMode.dark
                          ? 'DARK MODE'
                          : 'LIGHT MODE',
                      style: SaoTheme.labelMedium.copyWith(
                        color: SaoTheme.textPrimaryOf(context),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Switch.adaptive(
                      value: ref.watch(themeProvider) == SaoThemeMode.dark,
                      activeThumbColor: SaoTheme.cyan,
                      onChanged: (_) {
                        ref.read(themeProvider.notifier).toggle();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Language display
          _buildConfigTile(
            label: 'LANGUAGE',
            value: '한국어',
            icon: Icons.language,
          ),
          const SizedBox(height: 12),

          // App version display
          _buildConfigTile(
            label: 'APP VERSION',
            value: 'v1.0.0',
            icon: Icons.info_outline,
          ),
        ],
      ),
    );
  }

  Widget _buildConfigTile({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: SaoTheme.bgMain(context).withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: SaoTheme.cyan.withValues(alpha: 0.2),
          width: 0.5,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: SaoTheme.cyan, size: 18),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: SaoTheme.labelMedium.copyWith(
                  color: SaoTheme.textMuted,
                  fontSize: 10,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: SaoTheme.labelMedium.copyWith(
                  color: SaoTheme.cyan,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const Spacer(),
          Icon(Icons.chevron_right, color: SaoTheme.cyan.withValues(alpha: 0.5)),
        ],
      ),
    );
  }

  Widget _buildFeedbackSection() {
    return GlassPanel(
      borderColor: SaoTheme.purple,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          NeonText(
            '◆ FEEDBACK TERMINAL',
            style: SaoTheme.titleSmall.copyWith(
              color: SaoTheme.purple.withValues(alpha: 0.8),
            ),
            glowColor: SaoTheme.purple.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 6),
          Text(
            '오류 신고 및 개선 제안을 보내주세요',
            style: SaoTheme.bodyMedium.copyWith(
              color: SaoTheme.textSecondaryOf(context),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 16),

          // Category selector
          Text(
            'CATEGORY',
            style: SaoTheme.labelMedium.copyWith(
              color: SaoTheme.purple,
              fontSize: 10,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildCategoryChip(
                label: 'BUG',
                icon: Icons.bug_report_outlined,
                value: 'BUG_REPORT',
              ),
              const SizedBox(width: 8),
              _buildCategoryChip(
                label: 'SUGGEST',
                icon: Icons.lightbulb_outline,
                value: 'SUGGESTION',
              ),
              const SizedBox(width: 8),
              _buildCategoryChip(
                label: 'OTHER',
                icon: Icons.help_outline,
                value: 'OTHER',
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Message input
          Text(
            'MESSAGE',
            style: SaoTheme.labelMedium.copyWith(
              color: SaoTheme.purple,
              fontSize: 10,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: SaoTheme.bgMain(context).withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: SaoTheme.purple.withValues(alpha: 0.3),
                width: 1,
              ),
            ),
            child: TextField(
              controller: _feedbackController,
              maxLines: 4,
              maxLength: 500,
              textInputAction: TextInputAction.done,
              keyboardType: TextInputType.multiline,
              style: SaoTheme.bodyMedium.copyWith(
                color: SaoTheme.textPrimaryOf(context),
                fontSize: 13,
              ),
              decoration: InputDecoration(
                labelText: '피드백 내용',
                labelStyle: SaoTheme.labelMedium.copyWith(
                  color: SaoTheme.purple.withValues(alpha: 0.6),
                  fontSize: 11,
                ),
                hintText: '내용을 입력해주세요…',
                hintStyle: SaoTheme.bodyMedium.copyWith(
                  color: SaoTheme.textMutedOf(context),
                  fontSize: 13,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.all(12),
                counterStyle: SaoTheme.labelSmall.copyWith(
                  color: SaoTheme.textMutedOf(context),
                  fontSize: 10,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Send button
          SizedBox(
            width: double.infinity,
            child: _isSendingFeedback
                ? Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: SaoTheme.purple.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: SaoTheme.purple,
                        width: 1.5,
                      ),
                    ),
                    child: Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: SaoTheme.purple,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'TRANSMITTING...',
                            style: SaoTheme.labelMedium.copyWith(
                              color: SaoTheme.purple,
                              letterSpacing: 2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : NeonButton(
                    text: 'SEND_FEEDBACK',
                    filled: true,
                    color: SaoTheme.purple,
                    icon: Icons.send_rounded,
                    onPressed: _submitFeedback,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChip({
    required String label,
    required IconData icon,
    required String value,
  }) {
    final isSelected = _feedbackCategory == value;
    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        label: label,
        child: GestureDetector(
          onTap: () => setState(() => _feedbackCategory = value),
          child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? SaoTheme.purple.withValues(alpha: 0.25)
                : SaoTheme.bgMain(context).withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected
                  ? SaoTheme.purple
                  : SaoTheme.purple.withValues(alpha: 0.2),
              width: isSelected ? 1.5 : 0.5,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: SaoTheme.purple.withValues(alpha: 0.2),
                      blurRadius: 8,
                    ),
                  ]
                : [],
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: isSelected
                    ? SaoTheme.purple
                    : SaoTheme.textMutedOf(context),
                size: 20,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: SaoTheme.labelMedium.copyWith(
                  color: isSelected
                      ? SaoTheme.purple
                      : SaoTheme.textMutedOf(context),
                  fontSize: 9,
                  letterSpacing: 1,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Future<void> _submitFeedback() async {
    final message = _feedbackController.text.trim();
    if (message.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '내용을 입력해주세요',
            style: SaoTheme.bodyMedium,
          ),
          backgroundColor: SaoTheme.red.withValues(alpha: 0.8),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() => _isSendingFeedback = true);

    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      await firestoreService.submitFeedback(
        category: _feedbackCategory,
        message: message,
      );

      if (mounted) {
        _feedbackController.clear();
        setState(() => _feedbackCategory = 'BUG_REPORT');

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '피드백이 전송되었습니다. 감사합니다!',
              style: SaoTheme.bodyMedium,
            ),
            backgroundColor: SaoTheme.green.withValues(alpha: 0.8),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '전송에 실패했습니다. 다시 시도해주세요.',
              style: SaoTheme.bodyMedium,
            ),
            backgroundColor: SaoTheme.red.withValues(alpha: 0.8),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSendingFeedback = false);
      }
    }
  }

  Widget _buildAccountSection() {
    return GlassPanel(
      borderColor: SaoTheme.red,
      child: Column(
        children: [
          // Logout button
          SizedBox(
            width: double.infinity,
            child: NeonButton(
              text: 'LOGOUT TERMINAL',
              filled: true,
              color: SaoTheme.red,
              icon: Icons.exit_to_app,
              onPressed: () => _handleLogout(),
            ),
          ),
          const SizedBox(height: 12),

          // Delete account button
          Semantics(
            button: true,
            label: 'Delete account',
            child: GestureDetector(
              onTap: () => _showDeleteAccountDialog(),
              child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'DELETE_ACCOUNT',
                style: SaoTheme.labelMedium.copyWith(
                  color: SaoTheme.red,
                  decoration: TextDecoration.underline,
                  fontSize: 11,
                ),
              ),
            ),
          ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotAuthenticatedView() {
    return Center(
      child: GlassPanel(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            NeonText(
              'NOT_AUTHENTICATED',
              style: SaoTheme.titleSmall,
              glowColor: SaoTheme.red,
            ),
            const SizedBox(height: 8),
            Text(
              'Please log in to access settings',
              style: SaoTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // Helper methods
  // ═══════════════════════════════════════════════════════════

  Color _getRankColor(String rank) {
    switch (rank.toUpperCase()) {
      case 'S':
        return SaoTheme.gold;
      case 'A':
        return SaoTheme.cyan;
      case 'B':
        return SaoTheme.green;
      case 'C':
        return SaoTheme.purple;
      default:
        return SaoTheme.textSecondary;
    }
  }

  Future<void> _saveStudyGoals(String uid) async {
    setState(() => _isSaving = true);

    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'dailyStudyGoalMinutes': _dailyStudyGoal.toInt(),
        'dailySessionGoal': _dailySessionGoal.toInt(),
        'weeklyStudyGoalMinutes': _weeklyStudyGoal.toInt(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Study goals updated',
              style: SaoTheme.bodyMedium,
            ),
            backgroundColor: SaoTheme.green.withValues(alpha: 0.8),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '목표 저장에 실패했습니다. 다시 시도해주세요.',
              style: SaoTheme.bodyMedium,
            ),
            backgroundColor: SaoTheme.red.withValues(alpha: 0.8),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _saveNotificationPreferences() async {
    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      await firestoreService.saveNotificationPreferences(
        studyReminders: _studyReminders,
        guildNotifications: _guildNotifications,
        achievementAlerts: _achievementAlerts,
      );
    } catch (e) {
      // Silently fail - local state is still updated
    }
  }

  Future<void> _handleLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: SaoTheme.bgCardOf(context),
          title: NeonText(
            'CONFIRM_LOGOUT',
            style: SaoTheme.titleSmall,
            glowColor: SaoTheme.cyan,
          ),
          content: Text(
            'Are you sure you want to log out?',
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
                'LOGOUT',
                style: SaoTheme.labelMedium.copyWith(color: SaoTheme.red),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      try {
        final authService = ref.read(authServiceProvider);
        await authService.signOut();
        // signOut 후 authStateProvider가 null을 감지 → MainShell이 자동으로 LoginPage 표시
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '로그아웃에 실패했습니다. 다시 시도해주세요.',
                style: SaoTheme.bodyMedium,
              ),
              backgroundColor: SaoTheme.red.withValues(alpha: 0.8),
            ),
          );
        }
      }
    }
  }

  Future<void> _showEditProfileDialog(AppUser user) async {
    final nameController = TextEditingController(text: user.displayName);
    String? newPhotoURL;
    XFile? pickedXFile;
    bool isUploading = false;

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: SaoTheme.bgCardOf(context),
              title: NeonText(
                'EDIT_PROFILE',
                style: SaoTheme.titleSmall,
                glowColor: SaoTheme.cyan,
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Avatar with pick button
                    GestureDetector(
                      onTap: () async {
                        final picker = ImagePicker();
                        final picked = await picker.pickImage(
                          source: ImageSource.gallery,
                          maxWidth: 512,
                          maxHeight: 512,
                          imageQuality: 80,
                        );
                        if (picked != null) {
                          setDialogState(() {
                            pickedXFile = picked;
                          });
                        }
                      },
                      child: Stack(
                        children: [
                          FutureBuilder<ImageProvider?>(
                            future: pickedXFile != null
                                ? pickedXFile!.readAsBytes().then((bytes) => MemoryImage(bytes) as ImageProvider)
                                : Future.value(null),
                            builder: (ctx, snap) {
                              final pickedImage = snap.data;
                              return CircleAvatar(
                                radius: 40,
                                backgroundColor: SaoTheme.bgSurface,
                                backgroundImage: pickedImage ??
                                    (user.photoURL.isNotEmpty
                                        ? NetworkImage(user.photoURL) as ImageProvider
                                        : null),
                                child: (pickedImage == null && user.photoURL.isEmpty)
                                    ? const Icon(Icons.person, color: SaoTheme.cyan, size: 40)
                                    : null,
                              );
                            },
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: SaoTheme.cyan,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.camera_alt, size: 16, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Display name field
                    TextField(
                      controller: nameController,
                      style: SaoTheme.bodyMedium.copyWith(
                        color: SaoTheme.textPrimaryOf(context),
                      ),
                      decoration: InputDecoration(
                        labelText: 'Display Name',
                        labelStyle: SaoTheme.labelMedium.copyWith(color: SaoTheme.cyan),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: SaoTheme.cyan.withValues(alpha: 0.3)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: const BorderSide(color: SaoTheme.cyan),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    'CANCEL',
                    style: SaoTheme.labelMedium.copyWith(color: SaoTheme.textMuted),
                  ),
                ),
                TextButton(
                  onPressed: isUploading
                      ? null
                      : () async {
                          setDialogState(() => isUploading = true);
                          try {
                            // Upload photo if picked (웹/모바일 호환)
                            if (pickedXFile != null) {
                              final storageRef = FirebaseStorage.instance
                                  .ref()
                                  .child('profile_photos')
                                  .child('${user.uid}.jpg');
                              if (kIsWeb) {
                                final bytes = await pickedXFile!.readAsBytes();
                                await storageRef.putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
                              } else {
                                await storageRef.putFile(File(pickedXFile!.path));
                              }
                              newPhotoURL = await storageRef.getDownloadURL();
                            }

                            final firestoreService = ref.read(firestoreServiceProvider);
                            final newName = nameController.text.trim();
                            await firestoreService.updateUserProfile(
                              displayName: newName.isNotEmpty ? newName : null,
                              photoURL: newPhotoURL,
                            );

                            if (dialogContext.mounted) Navigator.of(dialogContext).pop();
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Profile updated', style: SaoTheme.bodyMedium),
                                  backgroundColor: SaoTheme.green.withValues(alpha: 0.8),
                                ),
                              );
                            }
                          } catch (e) {
                            setDialogState(() => isUploading = false);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('프로필 업데이트에 실패했습니다. 다시 시도해주세요.', style: SaoTheme.bodyMedium),
                                  backgroundColor: SaoTheme.red.withValues(alpha: 0.8),
                                ),
                              );
                            }
                          }
                        },
                  child: isUploading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: SaoTheme.cyan),
                        )
                      : Text(
                          'SAVE',
                          style: SaoTheme.labelMedium.copyWith(color: SaoTheme.cyan),
                        ),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
  }

  Future<void> _executeAccountDeletion() async {
    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      final authService = ref.read(authServiceProvider);

      // Firestore 문서 삭제 → Auth 계정 삭제
      await firestoreService.deleteUserAccount();
      await authService.deleteAccount();
      // authStateProvider가 null 감지 → LoginPage 자동 전환
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '계정 삭제에 실패했습니다. 다시 시도해주세요.',
              style: SaoTheme.bodyMedium,
            ),
            backgroundColor: SaoTheme.red.withValues(alpha: 0.8),
          ),
        );
      }
    }
  }

  void _showDeleteAccountDialog() {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: SaoTheme.bgCardOf(context),
          title: NeonText(
            'DELETE_ACCOUNT',
            style: SaoTheme.titleSmall,
            glowColor: SaoTheme.red,
          ),
          content: Text(
            'This action cannot be undone. All your data will be permanently deleted.',
            style: SaoTheme.bodyMedium,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                'CANCEL',
                style: SaoTheme.labelMedium.copyWith(color: SaoTheme.cyan),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _executeAccountDeletion();
              },
              child: Text(
                'DELETE',
                style: SaoTheme.labelMedium.copyWith(color: SaoTheme.red),
              ),
            ),
          ],
        );
      },
    );
  }
}
