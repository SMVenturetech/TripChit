import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/deal.dart';
import '../services/upi_whatsapp_service.dart';
import '../state/chit_provider.dart';
import '../state/deals_provider.dart';
import '../theme/app_palette.dart';
import '../utils/ledger_math.dart';
import '../widgets/status_badge.dart';
import '../widgets/target_calculator_sheet.dart';
import 'create_join_chit_screen.dart';

class DealsScreen extends ConsumerStatefulWidget {
  final bool embeddedStandalone;
  const DealsScreen({super.key, this.embeddedStandalone = false});

  @override
  ConsumerState<DealsScreen> createState() => _DealsScreenState();
}

class _DealsScreenState extends ConsumerState<DealsScreen> {
  final _searchCtrl = TextEditingController();
  final _cityStopCtrl = TextEditingController();
  DateTime _checkIn = DateTime.now().add(const Duration(days: 30));
  DateTime _checkOut = DateTime.now().add(const Duration(days: 33));
  int _guests = 4;
  int _rooms = 2;

  final _fmt = DateFormat('yyyy-MM-dd');
  final _displayFmt = DateFormat('dd MMM');

  @override
  void initState() {
    super.initState();
    final q = ref.read(dealSearchQueryProvider);
    _searchCtrl.text = q.q;
    _guests = q.guests;
    _rooms = q.rooms;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _cityStopCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDates() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 540)),
      initialDateRange: DateTimeRange(start: _checkIn, end: _checkOut),
    );
    if (range != null) {
      setState(() {
        _checkIn = range.start;
        _checkOut = range.end;
      });
      _applySearch();
    }
  }

  void _applySearch([String? overrideQuery]) {
    if (overrideQuery != null) {
      _searchCtrl.text = overrideQuery;
    }
    ref.read(dealSearchQueryProvider.notifier).state = DealSearchQuery(
      q: _searchCtrl.text.trim(),
      checkIn: _fmt.format(_checkIn),
      checkOut: _fmt.format(_checkOut),
      guests: _guests,
      rooms: _rooms,
    );
  }

  void _addItineraryStop() {
    final city = _cityStopCtrl.text.trim();
    if (city.isEmpty) return;
    final current = ref.read(itineraryStopsProvider);
    final nextDay = current.length + 1;
    ref.read(itineraryStopsProvider.notifier).state = [
      ...current,
      ItineraryStop(day: nextDay, city: city),
    ];
    _cityStopCtrl.clear();
    _applySearch(city);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dealsAsync = ref.watch(dealsProvider);
    final tripCtx = ref.watch(activeTripDealsContextProvider);
    final stops = ref.watch(itineraryStopsProvider);
    final query = ref.watch(dealSearchQueryProvider);

    // Sync local controls if group context updated externally
    if (query.q != _searchCtrl.text && !_searchCtrl.selection.isValid) {
      _searchCtrl.text = query.q;
      _guests = query.guests;
      _rooms = query.rooms;
    }

    final nights = _checkOut.difference(_checkIn).inDays.clamp(1, 30);

    final body = RefreshIndicator(
      onRefresh: () async => ref.invalidate(dealsProvider),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          if (tripCtx != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.emeraldSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: p.emerald, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Synced from ${tripCtx.chitName}: ${tripCtx.destination} • ${tripCtx.membersCount} members (${(tripCtx.membersCount / 2).ceil()} rooms)',
                      style: TextStyle(
                        color: p.emerald,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      ref.read(activeTripDealsContextProvider.notifier).state =
                          null;
                      _applySearch('');
                    },
                    child: const Text('Clear'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Search Hotels & Stays',
                    style: TextStyle(
                      color: p.ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 15.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _searchCtrl,
                    onSubmitted: (_) => _applySearch(),
                    decoration: InputDecoration(
                      labelText: 'Destination or Hotel',
                      hintText: 'Goa, Mumbai, Punjab, Spiti...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                _applySearch();
                              },
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.date_range_rounded, size: 16),
                    label: Text(
                      '${_displayFmt.format(_checkIn)} - ${_displayFmt.format(_checkOut)} (${nights}N)',
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: _pickDates,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _CounterTile(
                          label: 'Guests',
                          value: _guests,
                          min: 1,
                          max: 24,
                          onChanged: (v) => setState(() => _guests = v),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _CounterTile(
                          label: 'Rooms',
                          value: _rooms,
                          min: 1,
                          max: 12,
                          onChanged: (v) => setState(() => _rooms = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    icon: const Icon(Icons.search_rounded, size: 18),
                    label: const Text('Search Deals'),
                    onPressed: () => _applySearch(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Optional Itinerary Add-on
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.route_rounded, color: p.info, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'Trip Itinerary Stops (Add-on)',
                        style: TextStyle(
                          color: p.ink,
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Add multi-city stops (e.g. Day 1: Mumbai, Day 2: Punjab) and tap a day to explore hotels there.',
                    style: TextStyle(color: p.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _cityStopCtrl,
                          onSubmitted: (_) => _addItineraryStop(),
                          decoration: InputDecoration(
                            labelText: 'Day ${stops.length + 1} City',
                            hintText: 'e.g. Mumbai or Punjab',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _addItineraryStop,
                        child: const Text('+ Add'),
                      ),
                    ],
                  ),
                  if (stops.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: stops.map((stop) {
                        final active =
                            query.q.toLowerCase() == stop.city.toLowerCase();
                        return InputChip(
                          selected: active,
                          label: Text('Day ${stop.day}: ${stop.city}'),
                          onPressed: () => _applySearch(stop.city),
                          onDeleted: () {
                            final updated = stops
                                .where((s) => s.day != stop.day)
                                .toList();
                            final renumbered = <ItineraryStop>[];
                            for (int i = 0; i < updated.length; i++) {
                              renumbered.add(ItineraryStop(
                                  day: i + 1, city: updated[i].city));
                            }
                            ref.read(itineraryStopsProvider.notifier).state =
                                renumbered;
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          dealsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (err, _) => Center(child: Text(err.toString())),
            data: (deals) {
              if (deals.isEmpty) {
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(Icons.hotel_class_outlined,
                            color: p.muted, size: 36),
                        const SizedBox(height: 8),
                        Text('No matching hotels/deals found.',
                            style: TextStyle(color: p.muted)),
                      ],
                    ),
                  ),
                );
              }
              return Column(
                children: deals.map((d) => _DealCard(deal: d)).toList(),
              );
            },
          ),
        ],
      ),
    );

    if (widget.embeddedStandalone) {
      return Scaffold(
        appBar: AppBar(title: const Text('Deals & Stays')),
        body: body,
      );
    }
    return body;
  }
}

class _CounterTile extends StatelessWidget {
  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  const _CounterTile({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Text(label,
              style: TextStyle(
                  color: p.muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
          const Spacer(),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.remove_circle_outline, size: 18),
            onPressed: value > min ? () => onChanged(value - 1) : null,
          ),
          Text('$value',
              style: TextStyle(
                  color: p.ink, fontWeight: FontWeight.w800, fontSize: 14)),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.add_circle_outline, size: 18),
            onPressed: value < max ? () => onChanged(value + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _DealCard extends ConsumerWidget {
  final TripDeal deal;
  const _DealCard({required this.deal});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                StatusBadge(label: deal.discountBadge, tone: BadgeTone.emerald),
                const SizedBox(width: 8),
                StatusBadge(
                  label:
                      '${deal.searchNights}N • ${deal.searchRooms} Rooms • ${deal.searchGuests} Guests',
                  tone: BadgeTone.info,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              deal.hotelName.isNotEmpty ? deal.hotelName : deal.title,
              style: TextStyle(
                color: p.ink,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${deal.destination} • ${deal.title}',
              style: TextStyle(color: p.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  LedgerMath.formatInr(deal.estimatedStayTotal),
                  style: TextStyle(
                    color: p.emerald,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'total (${LedgerMath.formatInr(deal.estimatedPerGuest)}/guest)',
                  style: TextStyle(color: p.muted, fontSize: 12.5),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...deal.highlights.map(
              (h) => Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(
                  children: [
                    Icon(Icons.check_circle_outline_rounded,
                        size: 14, color: p.emerald),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(h,
                          style: TextStyle(color: p.ink, fontSize: 12.5)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calculate_outlined, size: 17),
                    label: const Text('Target Calc'),
                    onPressed: () {
                      showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => TargetCalculatorSheet(
                          initialMembers: deal.searchGuests,
                          initialMonths: 13,
                          initialMonthlyAmount:
                              (deal.estimatedPerGuest / 13 / 100).ceil() * 100,
                          presetPerPersonGoal:
                              deal.estimatedPerGuest.toDouble(),
                          dealLabel: deal.hotelName,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: const Text('Book'),
                    onPressed: () => UpiWhatsappService.openExternalUrl(deal.url),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('Start Chit'),
                    onPressed: () async {
                      final created = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CreateJoinChitScreen(
                            presetDealId: deal.id,
                            presetDealTitle: deal.title,
                            presetDestination: deal.destination,
                            presetPerPersonPrice: deal.estimatedPerGuest,
                          ),
                        ),
                      );
                      if (created == true) {
                        ref.invalidate(chitsDashboardProvider);
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
