import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/deal.dart';
import 'auth_provider.dart';

class TripDealsContext {
  final String chitId;
  final String chitName;
  final String destination;
  final int membersCount;

  const TripDealsContext({
    required this.chitId,
    required this.chitName,
    required this.destination,
    required this.membersCount,
  });
}

class ItineraryStop {
  final int day;
  final String city;

  const ItineraryStop({required this.day, required this.city});
}

class DealSearchQuery {
  final String q;
  final String checkIn;
  final String checkOut;
  final int guests;
  final int rooms;

  const DealSearchQuery({
    this.q = '',
    this.checkIn = '',
    this.checkOut = '',
    this.guests = 4,
    this.rooms = 2,
  });

  int get nights {
    if (checkIn.isNotEmpty && checkOut.isNotEmpty) {
      final a = DateTime.tryParse(checkIn);
      final b = DateTime.tryParse(checkOut);
      if (a != null && b != null && b.isAfter(a)) {
        return b.difference(a).inDays.clamp(1, 30);
      }
    }
    return 3;
  }

  DealSearchQuery copyWith({
    String? q,
    String? checkIn,
    String? checkOut,
    int? guests,
    int? rooms,
  }) {
    return DealSearchQuery(
      q: q ?? this.q,
      checkIn: checkIn ?? this.checkIn,
      checkOut: checkOut ?? this.checkOut,
      guests: guests ?? this.guests,
      rooms: rooms ?? this.rooms,
    );
  }
}

final activeTripDealsContextProvider =
    StateProvider<TripDealsContext?>((ref) => null);

final itineraryStopsProvider =
    StateProvider<List<ItineraryStop>>((ref) => const []);

final dealSearchQueryProvider =
    StateProvider<DealSearchQuery>((ref) => const DealSearchQuery());

void syncDealsFromGroup(
  WidgetRef ref, {
  required String chitId,
  required String chitName,
  required String destination,
  required int membersCount,
}) {
  final guests = membersCount < 1 ? 2 : membersCount;
  final rooms = (guests / 2).ceil().clamp(1, 12);
  final primaryDest = destination.split(RegExp(r'[,&/]')).first.trim();

  ref.read(activeTripDealsContextProvider.notifier).state = TripDealsContext(
    chitId: chitId,
    chitName: chitName,
    destination: destination,
    membersCount: guests,
  );
  ref.read(dealSearchQueryProvider.notifier).state =
      ref.read(dealSearchQueryProvider).copyWith(
            q: primaryDest,
            guests: guests,
            rooms: rooms,
          );
}

const fallbackDealsCatalog = <TripDeal>[
  TripDeal(
    id: 'smv-goa-villa-01',
    title: 'Palolem Beachfront Villa & Yacht Retreat',
    hotelName: 'Palolem Palms Beach Resort & Villas',
    destination: 'Goa',
    duration: '4N / 5D',
    pricePerNightPerRoom: 5400,
    pricePerPerson: 18500,
    originalPricePerPerson: 24000,
    discountBadge: '23% SQUAD DEAL',
    maxGuestsPerRoom: 3,
    minMembers: 4,
    highlights: [
      'Private pool villa near Palolem',
      'Breakfast & airport pickup',
      'Sunset catamaran pass',
    ],
    url: 'https://smventuretech.com/trip-deals#smv-goa-villa-01',
  ),
  TripDeal(
    id: 'smv-mumbai-stay-02',
    title: 'South Mumbai & Alibaug Coastal Weekend',
    hotelName: 'Marine Drive Boutique Suites',
    destination: 'Mumbai',
    duration: '2N / 3D',
    pricePerNightPerRoom: 4800,
    pricePerPerson: 9200,
    originalPricePerPerson: 12000,
    discountBadge: '23% GROUP RATE',
    maxGuestsPerRoom: 2,
    minMembers: 4,
    highlights: [
      'Sea-facing twin rooms',
      'Mandwa jetty speed-ferry',
      'Breakfast included',
    ],
    url: 'https://smventuretech.com/trip-deals#smv-mumbai-stay-02',
  ),
  TripDeal(
    id: 'smv-punjab-05',
    title: 'Amritsar Heritage & Farmstay Retreat',
    hotelName: 'Golden Haveli & Punjab Farm Villas',
    destination: 'Punjab',
    duration: '2N / 3D',
    pricePerNightPerRoom: 3600,
    pricePerPerson: 7800,
    originalPricePerPerson: 10200,
    discountBadge: '24% SQUAD STAY',
    maxGuestsPerRoom: 3,
    minMembers: 4,
    highlights: [
      'Near Golden Temple & Wagah',
      'Traditional Punjabi breakfast',
      'Private courtyard suites',
    ],
    url: 'https://smventuretech.com/trip-deals#smv-punjab-05',
  ),
  TripDeal(
    id: 'smv-spiti-03',
    title: 'Spiti & Chandratal Overland Expedition',
    hotelName: 'Kaza Ridge Stays & Camps',
    destination: 'Himachal Pradesh',
    duration: '6N / 7D',
    pricePerNightPerRoom: 3900,
    pricePerPerson: 22900,
    originalPricePerPerson: 28500,
    discountBadge: '20% EARLY CHIT',
    maxGuestsPerRoom: 2,
    minMembers: 6,
    highlights: [
      '4x4 Tempo Traveller',
      'Boutique homestays & camps',
      'Oxygen & guide support',
    ],
    url: 'https://smventuretech.com/trip-deals#smv-spiti-03',
  ),
  TripDeal(
    id: 'smv-munnar-04',
    title: 'Munnar Tea Estate + Alleppey Houseboat',
    hotelName: 'Munnar Canopy Estate Resort',
    destination: 'Kerala',
    duration: '3N / 4D',
    pricePerNightPerRoom: 4200,
    pricePerPerson: 12400,
    originalPricePerPerson: 15900,
    discountBadge: '22% WEEKEND POT',
    maxGuestsPerRoom: 3,
    minMembers: 4,
    highlights: [
      'Private luxury houseboat',
      'Kolukkumalai sunrise jeep',
      'All breakfasts included',
    ],
    url: 'https://smventuretech.com/trip-deals#smv-munnar-04',
  ),
];

final dealsProvider = FutureProvider<List<TripDeal>>((ref) async {
  final auth = ref.watch(authProvider);
  final query = ref.watch(dealSearchQueryProvider);

  final qp = Uri(queryParameters: {
    if (query.q.trim().isNotEmpty) 'q': query.q.trim(),
    if (query.checkIn.isNotEmpty) 'checkIn': query.checkIn,
    if (query.checkOut.isNotEmpty) 'checkOut': query.checkOut,
    'guests': query.guests.toString(),
    'rooms': query.rooms.toString(),
  }).query;

  try {
    final res = await auth.client.get('/api/deals?$qp');
    final raw = res['deals'] as List<dynamic>? ?? [];
    return raw
        .map((e) => TripDeal.fromJson(e as Map<String, dynamic>))
        .toList();
  } catch (_) {
    final qLower = query.q.trim().toLowerCase();
    final qTokens = qLower
        .split(RegExp(r'[\s,&/+-]+'))
        .where((t) => t.length >= 3)
        .toList();
    final nights = query.nights;
    return fallbackDealsCatalog.where((d) {
      if (qLower.isEmpty) return true;
      final hay = '${d.destination} ${d.hotelName} ${d.title}'.toLowerCase();
      return hay.contains(qLower) || qTokens.any((tok) => hay.includes(tok));
    }).map((d) {
      final total = d.pricePerNightPerRoom * query.rooms * nights;
      final perGuest = (total / (query.guests < 1 ? 1 : query.guests)).round();
      return TripDeal(
        id: d.id,
        title: d.title,
        hotelName: d.hotelName,
        destination: d.destination,
        duration: d.duration,
        pricePerNightPerRoom: d.pricePerNightPerRoom,
        pricePerPerson: d.pricePerPerson,
        originalPricePerPerson: d.originalPricePerPerson,
        discountBadge: d.discountBadge,
        maxGuestsPerRoom: d.maxGuestsPerRoom,
        minMembers: d.minMembers,
        highlights: d.highlights,
        url: d.url,
        searchNights: nights,
        searchRooms: query.rooms,
        searchGuests: query.guests,
        estimatedStayTotal: total,
        estimatedPerGuest: perGuest,
      );
    }).toList();
  }
});

extension on String {
  bool includes(String sub) => contains(sub);
}
