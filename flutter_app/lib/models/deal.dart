class TripDeal {
  final String id;
  final String title;
  final String hotelName;
  final String destination;
  final String duration;
  final int pricePerNightPerRoom;
  final int pricePerPerson;
  final int originalPricePerPerson;
  final String discountBadge;
  final int maxGuestsPerRoom;
  final int minMembers;
  final List<String> highlights;
  final String url;
  final int searchNights;
  final int searchRooms;
  final int searchGuests;
  final int estimatedStayTotal;
  final int estimatedPerGuest;

  const TripDeal({
    required this.id,
    required this.title,
    this.hotelName = '',
    required this.destination,
    required this.duration,
    this.pricePerNightPerRoom = 4500,
    required this.pricePerPerson,
    required this.originalPricePerPerson,
    required this.discountBadge,
    this.maxGuestsPerRoom = 2,
    required this.minMembers,
    required this.highlights,
    required this.url,
    this.searchNights = 3,
    this.searchRooms = 1,
    this.searchGuests = 2,
    this.estimatedStayTotal = 0,
    this.estimatedPerGuest = 0,
  });

  factory TripDeal.fromJson(Map<String, dynamic> json) {
    final perPerson = (json['pricePerPerson'] as num?)?.toInt() ?? 0;
    final perNight = (json['pricePerNightPerRoom'] as num?)?.toInt() ??
        (perPerson > 0 ? (perPerson / 3).round() : 4500);
    final rooms = (json['searchRooms'] as num?)?.toInt() ?? 1;
    final nights = (json['searchNights'] as num?)?.toInt() ?? 3;
    final guests = (json['searchGuests'] as num?)?.toInt() ?? 2;
    final estTotal =
        (json['estimatedStayTotal'] as num?)?.toInt() ?? (perNight * rooms * nights);
    final estGuest = (json['estimatedPerGuest'] as num?)?.toInt() ??
        (estTotal / (guests < 1 ? 1 : guests)).round();

    return TripDeal(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      hotelName: (json['hotelName'] ?? json['title'] ?? '').toString(),
      destination: (json['destination'] ?? '').toString(),
      duration: (json['duration'] ?? '').toString(),
      pricePerNightPerRoom: perNight,
      pricePerPerson: perPerson,
      originalPricePerPerson:
          (json['originalPricePerPerson'] as num?)?.toInt() ?? 0,
      discountBadge: (json['discountBadge'] ?? '').toString(),
      maxGuestsPerRoom: (json['maxGuestsPerRoom'] as num?)?.toInt() ?? 2,
      minMembers: (json['minMembers'] as num?)?.toInt() ?? 4,
      highlights: (json['highlights'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      url: (json['url'] ?? 'https://smventuretech.com/trip-deals').toString(),
      searchNights: nights,
      searchRooms: rooms,
      searchGuests: guests,
      estimatedStayTotal: estTotal,
      estimatedPerGuest: estGuest,
    );
  }
}
