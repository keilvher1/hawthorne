import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/sao_theme.dart';
import '../widgets/sao_widgets.dart';
import '../providers/firestore_provider.dart';
import '../providers/config_provider.dart';
import '../models/game_config.dart';

class ChallengesPage extends ConsumerStatefulWidget {
  const ChallengesPage({super.key});

  @override
  ConsumerState<ChallengesPage> createState() => _ChallengePageState();
}

class _ChallengePageState extends ConsumerState<ChallengesPage>
    with TickerProviderStateMixin {
  late TabController _tabController;
  String _selectedType = '1v1';
  String _selectedSubject = 'Math';
  String _selectedDuration = '1D';
  String _selectedGoalType = 'Study Minutes';
  double _stakeAmount = 50;
  late TextEditingController _opponentController;
  late TextEditingController _goalValueController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _opponentController = TextEditingController();
    _goalValueController = TextEditingController(text: '120');
  }

  @override
  void dispose() {
    _tabController.dispose();
    _opponentController.dispose();
    _goalValueController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appUser = ref.watch(appUserProvider);
    final userCoins = appUser.maybeWhen(
      data: (user) => user?.coins ?? 0,
      orElse: () => 0,
    );

    return Scaffold(
      backgroundColor: SaoTheme.bgMain(context),
      appBar: AppBar(
        backgroundColor: SaoTheme.bgCard,
        elevation: 0,
        title: const Row(
          children: [
            Icon(Icons.sports_mma, color: SaoTheme.cyan, size: 24),
            SizedBox(width: 12),
            NeonText(
              'DUEL ARENA',
              glowColor: SaoTheme.cyan,
              fontSize: 20,
              fontFamily: 'Orbitron',
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Row(
                children: [
                  const Icon(Icons.monetization_on, color: SaoTheme.gold, size: 20),
                  const SizedBox(width: 8),
                  NeonText(
                    '$userCoins',
                    glowColor: SaoTheme.gold,
                    fontSize: 16,
                    fontFamily: 'Orbitron',
                  ),
                ],
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: GlassPanel(
            child: TabBar(
              controller: _tabController,
              indicatorColor: SaoTheme.cyan,
              indicatorWeight: 3,
              unselectedLabelColor: SaoTheme.textSecondary,
              labelColor: SaoTheme.cyan,
              labelStyle: const TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
              tabs: const [
                Tab(text: 'ACTIVE DUELS'),
                Tab(text: 'CREATE CHALLENGE'),
              ],
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildActiveChallengesTab(),
            _buildCreateChallengeTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveChallengesTab() {
    final appUser = ref.watch(appUserProvider);

    return appUser.when(
      data: (user) {
        if (user == null) {
          return const Center(
            child: NeonText(
              'LOGIN_REQUIRED',
              glowColor: SaoTheme.red,
            ),
          );
        }

        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('challenges')
              .where('status', whereIn: ['PENDING', 'IN_PROGRESS'])
              .orderBy('createdAt', descending: true)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: NeonText(
                  'LOADING...',
                  glowColor: SaoTheme.cyan,
                ),
              );
            }

            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return const Center(
                child: NeonText(
                  'NO_ACTIVE_CHALLENGES',
                  glowColor: SaoTheme.textSecondary,
                ),
              );
            }

            final challenges = snapshot.data!.docs;
            final userChallenges = challenges
                .where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  return data['creatorId'] == user.uid ||
                      data['opponentId'] == user.uid;
                })
                .toList();

            if (userChallenges.isEmpty) {
              return const Center(
                child: NeonText(
                  'NO_CHALLENGES_FOR_YOU',
                  glowColor: SaoTheme.textSecondary,
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: userChallenges.length,
              itemBuilder: (context, index) {
                return _buildChallengeCard(
                  userChallenges[index],
                  user.uid,
                  user.displayName ?? 'Unknown',
                );
              },
            );
          },
        );
      },
      loading: () => const Center(
        child: NeonText(
          'LOADING...',
          glowColor: SaoTheme.cyan,
        ),
      ),
      error: (err, stack) => const Center(
        child: NeonText(
          'ERROR',
          glowColor: SaoTheme.red,
        ),
      ),
    );
  }

  Widget _buildChallengeCard(DocumentSnapshot doc, String userId, String userName) {
    final data = doc.data() as Map<String, dynamic>;
    final title = data['subject'] ?? 'CHALLENGE';
    final creatorName = data['creatorName'] ?? 'PLAYER 1';
    final opponentName = data['opponentName'] ?? 'PLAYER 2';
    final status = data['status'] ?? 'PENDING';
    final stakeAmount = (data['stakeAmount'] ?? 0).toDouble();
    final creatorProgress = (data['creatorProgress'] ?? 0).toDouble();
    final opponentProgress = (data['opponentProgress'] ?? 0).toDouble();
    final endsAt = data['endsAt'] as Timestamp?;

    // Calculate remaining time
    String countdownTime = '--:--:--';
    if (endsAt != null) {
      final remaining = endsAt.toDate().difference(DateTime.now());
      if (remaining.isNegative) {
        countdownTime = '00:00:00';
      } else {
        final hours = remaining.inHours;
        final minutes = remaining.inMinutes.remainder(60);
        final seconds = remaining.inSeconds.remainder(60);
        countdownTime =
            '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GlassPanel(
        child: Column(
          children: [
            // Subject badge and timer row
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: SaoTheme.cyan, width: 1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      title.toUpperCase(),
                      style: const TextStyle(
                        color: SaoTheme.cyan,
                        fontSize: 10,
                        fontFamily: 'Orbitron',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      const Icon(Icons.timer, color: SaoTheme.orange, size: 14),
                      const SizedBox(width: 6),
                      Text(
                        countdownTime,
                        style: const TextStyle(
                          color: SaoTheme.textSecondary,
                          fontSize: 11,
                          fontFamily: 'Rajdhani',
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            // VS Layout: Player 1 | VS | Player 2
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // Player 1
                  Expanded(
                    child: Column(
                      children: [
                        Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: SaoTheme.cyan,
                              width: 2,
                            ),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                SaoTheme.cyan.withValues(alpha: 0.3),
                                SaoTheme.cyan.withValues(alpha: 0.1),
                              ],
                            ),
                          ),
                          child: Center(
                            child: Text(
                              creatorName.isNotEmpty
                                  ? creatorName[0].toUpperCase()
                                  : 'P',
                              style: const TextStyle(
                                color: SaoTheme.cyan,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Orbitron',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          creatorName.length > 10
                              ? '${creatorName.substring(0, 10)}...'
                              : creatorName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: SaoTheme.textPrimary,
                            fontSize: 11,
                            fontFamily: 'Rajdhani',
                          ),
                        ),
                      ],
                    ),
                  ),
                  // VS Center
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: SaoTheme.cyan.withValues(alpha: 0.6),
                                blurRadius: 12,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: const Text(
                            'VS',
                            style: TextStyle(
                              color: SaoTheme.cyan,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Orbitron',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Player 2
                  Expanded(
                    child: Column(
                      children: [
                        Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: SaoTheme.purple,
                              width: 2,
                            ),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                SaoTheme.purple.withValues(alpha: 0.3),
                                SaoTheme.purple.withValues(alpha: 0.1),
                              ],
                            ),
                          ),
                          child: Center(
                            child: Text(
                              opponentName.isNotEmpty
                                  ? opponentName[0].toUpperCase()
                                  : 'O',
                              style: const TextStyle(
                                color: SaoTheme.purple,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Orbitron',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          opponentName.length > 10
                              ? '${opponentName.substring(0, 10)}...'
                              : opponentName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: SaoTheme.textPrimary,
                            fontSize: 11,
                            fontFamily: 'Rajdhani',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            // Progress bars side by side
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${creatorProgress.toInt()}%',
                          style: const TextStyle(
                            color: SaoTheme.cyan,
                            fontSize: 9,
                            fontFamily: 'Rajdhani',
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        HudProgressBar(
                          value: creatorProgress / 100,
                          color: SaoTheme.cyan,
                          height: 6,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${opponentProgress.toInt()}%',
                          style: const TextStyle(
                            color: SaoTheme.purple,
                            fontSize: 9,
                            fontFamily: 'Rajdhani',
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        HudProgressBar(
                          value: opponentProgress / 100,
                          color: SaoTheme.purple,
                          height: 6,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Bottom row: Coin stake and action button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.monetization_on, color: SaoTheme.gold, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        '${stakeAmount.toInt()}',
                        style: const TextStyle(
                          color: SaoTheme.gold,
                          fontSize: 12,
                          fontFamily: 'Orbitron',
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(
                    height: 32,
                    child: NeonButton(
                      text: status == 'PENDING' ? 'ACCEPT' : 'VIEW',
                      color: SaoTheme.cyan,
                      onPressed: () {
                        _showChallengeDetails(data, doc.id, userId);
                      },
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showChallengeDetails(
    Map<String, dynamic> challengeData,
    String challengeId,
    String userId,
  ) {
    final status = challengeData['status'] ?? 'UNKNOWN';
    final creatorId = challengeData['creatorId'] ?? '';
    final isPending = status == 'PENDING';
    final isOpponent = creatorId != userId;
    final canAccept = isPending && isOpponent;

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: SaoTheme.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
          side: BorderSide(color: SaoTheme.cyan.withValues(alpha: 0.3), width: 1),
        ),
        title: const NeonText(
          'DUEL DETAILS',
          glowColor: SaoTheme.cyan,
          fontSize: 16,
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow(
                'Type',
                challengeData['type'] ?? 'UNKNOWN',
              ),
              _buildDetailRow(
                'Subject',
                challengeData['subject'] ?? 'UNKNOWN',
              ),
              _buildDetailRow(
                'Duration',
                challengeData['duration'] ?? 'UNKNOWN',
              ),
              _buildDetailRow(
                'Goal',
                '${challengeData['goalValue'] ?? 0} ${challengeData['goalType'] ?? 'UNITS'}',
              ),
              _buildDetailRow(
                'Stake',
                '${challengeData['stakeAmount']?.toInt() ?? 0} COINS',
              ),
              _buildDetailRow(
                'Status',
                status,
              ),
              if (status == 'IN_PROGRESS') ...[
                const SizedBox(height: 12),
                const Text(
                  'PROGRESS',
                  style: TextStyle(
                    color: SaoTheme.textSecondary,
                    fontSize: 10,
                    fontFamily: 'Orbitron',
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            challengeData['creatorName'] ?? 'P1',
                            style: const TextStyle(color: SaoTheme.cyan, fontSize: 10, fontFamily: 'Rajdhani'),
                          ),
                          const SizedBox(height: 4),
                          HudProgressBar(
                            value: (challengeData['creatorProgress'] ?? 0).toDouble() / 100,
                            color: SaoTheme.cyan,
                            height: 6,
                          ),
                          Text(
                            '${(challengeData['creatorProgress'] ?? 0).toInt()}%',
                            style: const TextStyle(color: SaoTheme.cyan, fontSize: 9, fontFamily: 'Rajdhani'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            challengeData['opponentName'] ?? 'P2',
                            style: const TextStyle(color: SaoTheme.purple, fontSize: 10, fontFamily: 'Rajdhani'),
                          ),
                          const SizedBox(height: 4),
                          HudProgressBar(
                            value: (challengeData['opponentProgress'] ?? 0).toDouble() / 100,
                            color: SaoTheme.purple,
                            height: 6,
                          ),
                          Text(
                            '${(challengeData['opponentProgress'] ?? 0).toInt()}%',
                            style: const TextStyle(color: SaoTheme.purple, fontSize: 9, fontFamily: 'Rajdhani'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(
              'CLOSE',
              style: TextStyle(
                color: SaoTheme.textSecondary,
                fontFamily: 'Orbitron',
                fontSize: 12,
              ),
            ),
          ),
          if (canAccept) ...[
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _declineChallenge(challengeId);
              },
              child: const Text(
                'DECLINE',
                style: TextStyle(
                  color: SaoTheme.red,
                  fontFamily: 'Orbitron',
                  fontSize: 12,
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _acceptChallenge(challengeId);
              },
              child: const Text(
                'ACCEPT',
                style: TextStyle(
                  color: SaoTheme.green,
                  fontFamily: 'Orbitron',
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _acceptChallenge(String challengeId) async {
    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      await firestoreService.acceptChallenge(challengeId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('DUEL ACCEPTED! FIGHT ON!'),
            backgroundColor: SaoTheme.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: SaoTheme.red,
          ),
        );
      }
    }
  }

  Future<void> _declineChallenge(String challengeId) async {
    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      await firestoreService.declineChallenge(challengeId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('DUEL DECLINED'),
            backgroundColor: SaoTheme.orange,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('챌린지 거절에 실패했습니다.'),
            backgroundColor: SaoTheme.red,
          ),
        );
      }
    }
  }

  Widget _buildDetailRow(String label, String value) {
    // Determine color based on label/value
    Color valueColor = SaoTheme.cyan;
    if (label.toLowerCase().contains('stake')) {
      valueColor = SaoTheme.gold;
    } else if (label.toLowerCase().contains('status')) {
      if (value.contains('PENDING')) {
        valueColor = SaoTheme.orange;
      } else if (value.contains('IN_PROGRESS')) {
        valueColor = SaoTheme.cyan;
      } else if (value.contains('COMPLETED')) {
        valueColor = SaoTheme.green;
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: SaoTheme.textSecondary,
              fontSize: 11,
              fontFamily: 'Rajdhani',
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: valueColor,
              fontSize: 12,
              fontFamily: 'Orbitron',
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCreateChallengeTab() {
    final challengeConfigAsync = ref.watch(challengeConfigProvider);

    return challengeConfigAsync.when(
      data: (challengeConfig) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Challenge Type Toggle
              const NeonText(
                'CHALLENGE TYPE',
                glowColor: SaoTheme.textSecondary,
                fontSize: 11,
                fontFamily: 'Orbitron',
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (int i = 0; i < challengeConfig.types.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    _buildPillButton(
                      text: challengeConfig.types[i],
                      isSelected: _selectedType == challengeConfig.types[i],
                      onPressed: () => setState(() => _selectedType = challengeConfig.types[i]),
                    ),
                  ]
                ],
              ),
          const SizedBox(height: 24),
          // Subject Input Field
          const NeonText(
            'SUBJECT',
            glowColor: SaoTheme.textSecondary,
            fontSize: 11,
            fontFamily: 'Orbitron',
          ),
          const SizedBox(height: 12),
          GlassPanel(
            child: TextField(
              textInputAction: TextInputAction.done,
              style: const TextStyle(
                color: SaoTheme.cyan,
                fontFamily: 'Rajdhani',
                fontSize: 14,
              ),
              decoration: InputDecoration(
                labelText: 'SUBJECT',
                labelStyle: TextStyle(
                  color: SaoTheme.cyan.withValues(alpha: 0.6),
                  fontFamily: 'Rajdhani',
                  fontSize: 12,
                ),
                hintText: 'MATH, SCIENCE, CODE\u2026',
                hintStyle: const TextStyle(
                  color: SaoTheme.textMuted,
                  fontFamily: 'Rajdhani',
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.all(12),
              ),
              onChanged: (value) {
                setState(() => _selectedSubject = value.isNotEmpty ? value : 'Math');
              },
            ),
          ),
              const SizedBox(height: 24),
              // Duration Selector
              const NeonText(
                'DURATION',
                glowColor: SaoTheme.textSecondary,
                fontSize: 11,
                fontFamily: 'Orbitron',
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (int i = 0; i < challengeConfig.durations.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    _buildPillButton(
                      text: challengeConfig.durations[i],
                      isSelected: _selectedDuration == challengeConfig.durations[i],
                      onPressed: () => setState(() => _selectedDuration = challengeConfig.durations[i]),
                    ),
                  ]
                ],
              ),
              const SizedBox(height: 24),
              // Goal Type & Value
              const NeonText(
                'GOAL',
                glowColor: SaoTheme.textSecondary,
                fontSize: 11,
                fontFamily: 'Orbitron',
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (int i = 0; i < challengeConfig.goalTypes.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    _buildPillButton(
                      text: challengeConfig.goalTypes[i].name.toUpperCase(),
                      isSelected: _selectedGoalType == challengeConfig.goalTypes[i].name,
                      onPressed: () {
                        setState(() {
                          _selectedGoalType = challengeConfig.goalTypes[i].name;
                          _goalValueController.text = challengeConfig.goalTypes[i].defaultValue;
                        });
                      },
                    ),
                  ]
                ],
              ),
          const SizedBox(height: 12),
          GlassPanel(
            child: TextField(
              controller: _goalValueController,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              style: const TextStyle(
                color: SaoTheme.cyan,
                fontFamily: 'Rajdhani',
                fontSize: 14,
              ),
              decoration: InputDecoration(
                labelText: 'GOAL VALUE',
                labelStyle: TextStyle(
                  color: SaoTheme.cyan.withValues(alpha: 0.6),
                  fontFamily: 'Rajdhani',
                  fontSize: 12,
                ),
                hintText: _selectedGoalType == 'Study Minutes' ? 'TARGET MINUTES' : 'TARGET SESSIONS',
                hintStyle: const TextStyle(
                  color: SaoTheme.textMuted,
                  fontFamily: 'Rajdhani',
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
          ),
              const SizedBox(height: 24),
              // Coin Stake Slider
              const NeonText(
                'COIN STAKE',
                glowColor: SaoTheme.textSecondary,
                fontSize: 11,
                fontFamily: 'Orbitron',
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Icon(Icons.monetization_on, color: SaoTheme.gold, size: 18),
                  Expanded(
                    child: GlassPanel(
                      child: Slider(
                        value: _stakeAmount,
                        min: challengeConfig.minStake.toDouble(),
                        max: challengeConfig.maxStake.toDouble(),
                        divisions: challengeConfig.stakeDivisions,
                        activeColor: SaoTheme.gold,
                        inactiveColor: SaoTheme.bgMain(context),
                        onChanged: (value) {
                          setState(() => _stakeAmount = value);
                        },
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text(
                      '${_stakeAmount.toInt()}',
                      style: const TextStyle(
                        color: SaoTheme.gold,
                        fontSize: 14,
                        fontFamily: 'Orbitron',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              // Opponent Field
              const NeonText(
                'OPPONENT',
                glowColor: SaoTheme.textSecondary,
                fontSize: 11,
                fontFamily: 'Orbitron',
              ),
              const SizedBox(height: 12),
              GlassPanel(
                child: TextField(
                  controller: _opponentController,
                  textInputAction: TextInputAction.done,
                  style: const TextStyle(
                    color: SaoTheme.cyan,
                    fontFamily: 'Rajdhani',
                    fontSize: 14,
                  ),
                  decoration: InputDecoration(
                    labelText: 'OPPONENT',
                    labelStyle: TextStyle(
                      color: SaoTheme.cyan.withValues(alpha: 0.6),
                      fontFamily: 'Rajdhani',
                      fontSize: 12,
                    ),
                    hintText: 'USERNAME OR CODE',
                    hintStyle: const TextStyle(
                      color: SaoTheme.textMuted,
                      fontFamily: 'Rajdhani',
                    ),
                    prefixIcon: const Icon(Icons.person_search, color: SaoTheme.cyan),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.all(12),
                  ),
                ),
              ),
              const SizedBox(height: 32),
              // Start Duel Button
              SizedBox(
                width: double.infinity,
                height: 48,
                child: NeonButton(
                  text: 'START DUEL',
                  color: SaoTheme.cyan,
                  onPressed: () => _initiateChallengeConfirm(),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 16),
              // Disclaimer
              const Center(
                child: Text(
                  'COINS LOCKED UNTIL DUEL ENDS',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: SaoTheme.textMuted,
                    fontSize: 10,
                    fontFamily: 'Rajdhani',
                  ),
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        );
      },
      loading: () => const SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Center(
          child: NeonText(
            'LOADING CONFIG...',
            glowColor: SaoTheme.cyan,
          ),
        ),
      ),
      error: (err, stack) => const SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Center(
          child: NeonText(
            'ERROR LOADING CONFIG',
            glowColor: SaoTheme.red,
          ),
        ),
      ),
    );
  }

  Widget _buildPillButton({
    required String text,
    required bool isSelected,
    required VoidCallback onPressed,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          decoration: BoxDecoration(
            border: Border.all(
              color: isSelected ? SaoTheme.cyan : SaoTheme.textSecondary,
              width: isSelected ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(20),
            gradient: isSelected
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      SaoTheme.cyan.withValues(alpha: 0.2),
                      SaoTheme.cyan.withValues(alpha: 0.05),
                    ],
                  )
                : null,
            color: isSelected ? null : SaoTheme.bgCard.withValues(alpha: 0.5),
          ),
          child: Center(
            child: Text(
              text,
              style: TextStyle(
                color: isSelected ? SaoTheme.cyan : SaoTheme.textSecondary,
                fontSize: 12,
                fontFamily: 'Orbitron',
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _initiateChallengeConfirm() {
    final opponentText = _opponentController.text.trim();

    if (opponentText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('OPPONENT REQUIRED'),
          backgroundColor: SaoTheme.red,
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: SaoTheme.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
          side: BorderSide(color: SaoTheme.cyan.withValues(alpha: 0.3), width: 1),
        ),
        title: const NeonText(
          'CONFIRM DUEL',
          glowColor: SaoTheme.cyan,
          fontSize: 16,
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Type', _selectedType.toUpperCase()),
              _buildDetailRow('Subject', _selectedSubject.toUpperCase()),
              _buildDetailRow('Duration', _selectedDuration),
              _buildDetailRow('Stake', '${_stakeAmount.toInt()} COINS'),
              _buildDetailRow('Opponent', opponentText.toUpperCase()),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'CANCEL',
              style: TextStyle(
                color: SaoTheme.textSecondary,
                fontFamily: 'Orbitron',
                fontSize: 12,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _submitChallenge();
            },
            child: const Text(
              'INITIATE',
              style: TextStyle(
                color: SaoTheme.cyan,
                fontFamily: 'Orbitron',
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _resetChallengeForm(ChallengeConfig config) {
    final defaultGoalType = config.goalTypes.isNotEmpty ? config.goalTypes[0] : null;
    final defaultStakeAmount = ((config.minStake + config.maxStake) / 2).toDouble();

    _opponentController.clear();
    _goalValueController.text = defaultGoalType?.defaultValue ?? '120';
    setState(() {
      _selectedType = config.types.isNotEmpty ? config.types[0] : '1v1';
      _selectedSubject = 'Math';
      _selectedDuration = config.durations.isNotEmpty ? config.durations[0] : '1D';
      _selectedGoalType = defaultGoalType?.name ?? 'Study Minutes';
      _stakeAmount = defaultStakeAmount;
    });
  }

  void _submitChallenge() async {
    final appUser = ref.read(appUserProvider);
    final challengeConfigAsync = ref.read(challengeConfigProvider);

    appUser.whenData((user) async {
      if (user == null) return;

      final goalValue = int.tryParse(_goalValueController.text) ??
          (int.parse(_goalValueController.text.isEmpty ? '120' : _goalValueController.text));

      try {
        final firestoreService = ref.read(firestoreServiceProvider);
        await firestoreService.createChallenge(
          type: _selectedType,
          subject: _selectedSubject,
          duration: _selectedDuration,
          goalType: _selectedGoalType,
          goalValue: goalValue,
          stakeAmount: _stakeAmount,
          opponentName: _opponentController.text.trim(),
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('DUEL INITIATED'),
              backgroundColor: SaoTheme.green,
            ),
          );
          // Reset form using config
          challengeConfigAsync.whenData((config) {
            if (mounted) {
              _resetChallengeForm(config);
            }
          });
          _tabController.animateTo(0);
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('챌린지 생성에 실패했습니다. 다시 시도해주세요.'),
              backgroundColor: SaoTheme.red,
            ),
          );
        }
      }
    });
  }
}
