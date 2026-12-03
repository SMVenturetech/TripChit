import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/chit.dart';
import '../state/auth_provider.dart';
import '../state/chit_provider.dart';
import '../state/theme_provider.dart';
import '../theme/app_palette.dart';
import '../utils/ledger_math.dart';
import '../widgets/status_badge.dart';
import 'chit_detail_screen.dart';
import 'create_join_chit_screen.dart';
import 'deals_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: p.emerald,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.flight_takeoff_rounded,
                  color: p.emeraldOn, size: 18),
            ),
            const SizedBox(width: 10),
            Text(_tabIndex == 0
                ? 'TripChit'
                : (_tabIndex == 1 ? 'Deals' : 'Profile')),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Toggle Theme',
            icon: Icon(p.brightness == Brightness.dark
                ? Icons.light_mode_rounded
                : Icons.dark_mode_rounded),
            onPressed: () => ref.read(themeProvider.notifier).toggle(),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: const [
          _ChitsDashboardTab(),
          DealsScreen(),
          ProfileScreen(),
        ],
      ),
      floatingActionButton: _tabIndex == 0
          ? FloatingActionButton.extended(
              backgroundColor: p.emerald,
              foregroundColor: p.emeraldOn,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Create / Join Trip Chit'),
              onPressed: () async {
                final created = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const CreateJoinChitScreen()),
                );
                if (created == true) {
                  ref.invalidate(chitsDashboardProvider);
                }
              },
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.savings_outlined),
            selectedIcon: Icon(Icons.savings_rounded),
            label: 'Trips',
          ),
          NavigationDestination(
            icon: Icon(Icons.hotel_outlined),
            selectedIcon: Icon(Icons.hotel_rounded),
            label: 'Deals',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _ChitsDashboardTab extends ConsumerWidget {
  const _ChitsDashboardTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final dashAsync = ref.watch(chitsDashboardProvider);
    final userName = ref.watch(authProvider).user?.name ?? 'Traveler';

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(chitsDashboardProvider),
      child: dashAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Icon(Icons.cloud_off_rounded, color: p.danger, size: 36),
                    const SizedBox(height: 10),
                    Text('Unable to load TripChits',
                        style: TextStyle(
                            color: p.ink, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(err.toString(),
                        style: TextStyle(color: p.muted, fontSize: 12.5)),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => ref.invalidate(chitsDashboardProvider),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        data: (dash) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              _PersonalDuesBanner(
                userName: userName,
                pastDuesCount: dash.pastDuesCount,
                currentPendingCount: dash.currentPendingCount,
                totalGroups: dash.chits.length,
              ),
              const SizedBox(height: 14),
              if (dash.chits.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(Icons.luggage_rounded, color: p.emerald, size: 46),
                        const SizedBox(height: 12),
                        Text(
                          'Start your first Trip Chit',
                          style: TextStyle(
                            color: p.ink,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Create a trip group, invite squad members by email, and track monthly installments toward your target pot.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: p.muted, fontSize: 13.5),
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'Your Trip Groups (${dash.chits.length})',
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                ...dash.chits.map(
                  (chit) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _ChitGroupCard(chit: chit),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _PersonalDuesBanner extends StatelessWidget {
  final String userName;
  final int pastDuesCount;
  final int currentPendingCount;
  final int totalGroups;

  const _PersonalDuesBanner({
    required this.userName,
    required this.pastDuesCount,
    required this.currentPendingCount,
    required this.totalGroups,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final hasPast = pastDuesCount > 0;
    final hasCurrent = currentPendingCount > 0;

    late Color accent;
    late Color soft;
    late IconData icon;
    late String title;
    late String subtitle;

    if (totalGroups == 0) {
      accent = p.emerald;
      soft = p.emeraldSoft;
      icon = Icons.waving_hand_rounded;
      title = 'Welcome, $userName';
      subtitle = 'Create a Trip Chit or join an invite code to get started.';
    } else if (!hasPast && !hasCurrent) {
      accent = p.emerald;
      soft = p.emeraldSoft;
      icon = Icons.verified_rounded;
      title = 'Hi $userName — No dues!';
      subtitle = 'All past months & current month installments are paid.';
    } else if (!hasPast && hasCurrent) {
      accent = p.info;
      soft = p.infoSoft;
      icon = Icons.schedule_rounded;
      title = 'Hi $userName — No past dues';
      subtitle =
          'Current month is pending in $currentPendingCount ${currentPendingCount == 1 ? "group" : "groups"}. Tap a group below to pay.';
    } else {
      accent = p.danger;
      soft = p.dangerSoft;
      icon = Icons.warning_amber_rounded;
      title = '$pastDuesCount past due(s) pending';
      subtitle = hasCurrent
          ? 'Plus $currentPendingCount current month installment(s) due.'
          : 'Current month is clear; settle past overdue installment(s).';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(color: p.muted, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChitGroupCard extends StatelessWidget {
  final TripChit chit;
  const _ChitGroupCard({required this.chit});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ratio = (chit.ledger.progressPercent / 100).clamp(0.0, 1.0);
    final monthLabel =
        LedgerMath.formatChitMonth(chit.startYearMonth, chit.currentMonth);

    BadgeTone myTone = BadgeTone.info;
    String myLabel = '$monthLabel Pending';
    if (!chit.planLocked) {
      myTone = BadgeTone.warning;
      myLabel = 'Plan Poll';
    } else if (chit.myCurrentMonthStatus == 'PAID') {
      myTone = BadgeTone.emerald;
      myLabel = '$monthLabel Paid';
    } else if (chit.myCurrentMonthStatus == 'PENDING_VERIFY') {
      myTone = BadgeTone.warning;
      myLabel = '$monthLabel Verify';
    }
    if (chit.planLocked && chit.myPastDuesCount > 0) {
      myTone = BadgeTone.danger;
      myLabel = '${chit.myPastDuesCount} Past Due + $monthLabel';
    }

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ChitDetailScreen(chitId: chit.id)),
        );
      },
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          chit.name,
                          style: TextStyle(
                            color: p.ink,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${chit.destination.isEmpty ? "Group Trip" : chit.destination} • ${chit.activeMembers} members • ${chit.totalMonths}M',
                          style: TextStyle(color: p.muted, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                  StatusBadge(label: myLabel, tone: myTone),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: LedgerMath.formatInr(chit.ledger.totalCollected),
                          style: TextStyle(
                            color: p.emerald,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        TextSpan(
                          text:
                              ' / ${LedgerMath.formatInr(chit.ledger.targetPot)}',
                          style: TextStyle(
                            color: p.muted,
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${chit.ledger.progressPercent.toStringAsFixed(1)}%',
                    style: TextStyle(
                      color: p.emerald,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 8,
                  backgroundColor: p.surfaceElevated,
                  valueColor: AlwaysStoppedAnimation(p.emerald),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    '${LedgerMath.formatInr(chit.monthlyAmount)}/mo',
                    style: TextStyle(color: p.muted, fontSize: 12),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Party Fund: ${LedgerMath.formatInr(chit.ledger.partyFund)}',
                    style: TextStyle(
                        color: p.warning,
                        fontSize: 12,
                        fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  Text(
                    'Available: ${LedgerMath.formatInr(chit.ledger.available)}',
                    style: TextStyle(
                        color: p.ink,
                        fontSize: 12,
                        fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
