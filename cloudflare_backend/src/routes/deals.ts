import { Hono } from 'hono';
import { AppBindings, AppVariables } from '../types';

export interface TripDeal {
  id: string;
  title: string;
  hotelName: string;
  destination: string;
  duration: string;
  pricePerNightPerRoom: number;
  pricePerPerson: number;
  originalPricePerPerson: number;
  discountBadge: string;
  maxGuestsPerRoom: number;
  minMembers: number;
  highlights: string[];
  url: string;
}

const FALLBACK_CURATED_DEALS: TripDeal[] = [
  {
    id: 'smv-goa-villa-01',
    title: 'Palolem Beachfront Villa & Yacht Retreat',
    hotelName: 'Palolem Palms Beach Resort & Villas',
    destination: 'Goa',
    duration: '4N / 5D',
    pricePerNightPerRoom: 5400,
    pricePerPerson: 18500,
    originalPricePerPerson: 24000,
    discountBadge: 'SQUAD PICK',
    maxGuestsPerRoom: 3,
    minMembers: 4,
    highlights: ['Private pool villa near Palolem', 'Est. group budget • Tap Book for live rates'],
    url: 'https://search.hotellook.com/hotels?destination=Goa&currency=INR',
  },
  {
    id: 'smv-mumbai-stay-02',
    title: 'South Mumbai & Alibaug Coastal Weekend',
    hotelName: 'Marine Drive Boutique Suites',
    destination: 'Mumbai',
    duration: '2N / 3D',
    pricePerNightPerRoom: 4800,
    pricePerPerson: 9200,
    originalPricePerPerson: 12000,
    discountBadge: 'SQUAD PICK',
    maxGuestsPerRoom: 2,
    minMembers: 4,
    highlights: ['Sea-facing twin rooms', 'Est. group budget • Tap Book for live rates'],
    url: 'https://search.hotellook.com/hotels?destination=Mumbai&currency=INR',
  },
  {
    id: 'smv-punjab-05',
    title: 'Amritsar Heritage & Farmstay Retreat',
    hotelName: 'Golden Haveli & Punjab Farm Villas',
    destination: 'Punjab',
    duration: '2N / 3D',
    pricePerNightPerRoom: 3600,
    pricePerPerson: 7800,
    originalPricePerPerson: 10200,
    discountBadge: 'SQUAD PICK',
    maxGuestsPerRoom: 3,
    minMembers: 4,
    highlights: ['Near Golden Temple & Wagah', 'Est. group budget • Tap Book for live rates'],
    url: 'https://search.hotellook.com/hotels?destination=Amritsar&currency=INR',
  },
  {
    id: 'smv-spiti-03',
    title: 'Spiti & Chandratal Overland Expedition',
    hotelName: 'Kaza Ridge Stays & Camps',
    destination: 'Himachal Pradesh',
    duration: '6N / 7D',
    pricePerNightPerRoom: 3900,
    pricePerPerson: 22900,
    originalPricePerPerson: 28500,
    discountBadge: 'SQUAD PICK',
    maxGuestsPerRoom: 2,
    minMembers: 6,
    highlights: ['Boutique homestays & camps', 'Est. group budget • Tap Book for live rates'],
    url: 'https://search.hotellook.com/hotels?destination=Manali&currency=INR',
  },
  {
    id: 'smv-munnar-04',
    title: 'Munnar Tea Estate + Alleppey Houseboat',
    hotelName: 'Munnar Canopy Estate Resort',
    destination: 'Kerala',
    duration: '3N / 4D',
    pricePerNightPerRoom: 4200,
    pricePerPerson: 12400,
    originalPricePerPerson: 15900,
    discountBadge: 'SQUAD PICK',
    maxGuestsPerRoom: 3,
    minMembers: 4,
    highlights: ['Hill & backwater stays', 'Est. group budget • Tap Book for live rates'],
    url: 'https://search.hotellook.com/hotels?destination=Munnar&currency=INR',
  },
];

function buildAffiliateSearchUrl(params: {
  destination: string;
  checkIn: string;
  checkOut: string;
  guests: number;
  rooms: number;
  marker: string;
}): string {
  const url = new URL('https://search.hotellook.com/hotels');
  url.searchParams.set('destination', params.destination || 'Goa');
  url.searchParams.set('checkIn', params.checkIn);
  url.searchParams.set('checkOut', params.checkOut);
  url.searchParams.set('adults', String(params.guests));
  url.searchParams.set('rooms', String(params.rooms));
  url.searchParams.set('currency', 'INR');
  if (params.marker) url.searchParams.set('marker', params.marker);
  return url.toString();
}

interface NominatimPlace {
  lat?: string;
  lon?: string;
  name?: string;
  display_name?: string;
}

interface OverpassElement {
  id?: number;
  tags?: Record<string, string>;
}

const OSM_HEADERS = {
  'User-Agent': 'TripChit/1.0 (https://smventuretech.com)',
  Accept: 'application/json',
};

function formatTourismType(raw?: string): string {
  switch (raw) {
    case 'resort':
      return 'Resort';
    case 'guest_house':
      return 'Guest House';
    case 'hostel':
      return 'Hostel';
    default:
      return 'Hotel';
  }
}

function estimateNightlyByType(tourism?: string, starsRaw?: string): number {
  const stars = Number(starsRaw ?? 0);
  if (stars >= 5) return 7500;
  if (stars === 4) return 5200;
  if (stars === 3) return 3800;
  if (tourism === 'resort') return 4800;
  if (tourism === 'guest_house') return 2600;
  if (tourism === 'hostel') return 1500;
  return 3500;
}

export const dealsRoutes = new Hono<{ Bindings: AppBindings; Variables: AppVariables }>();

dealsRoutes.get('/', async (c) => {
  const rawQuery = (c.req.query('q') ?? '').trim();
  const q = rawQuery.toLowerCase();
  const qTokens = q.split(/[\s,&/+-]+/).filter((t) => t.length >= 3);

  const now = Date.now();
  const defaultIn = new Date(now + 30 * 86_400_000).toISOString().slice(0, 10);
  const defaultOut = new Date(now + 33 * 86_400_000).toISOString().slice(0, 10);
  const checkIn = (c.req.query('checkIn') ?? '').trim() || defaultIn;
  const checkOut = (c.req.query('checkOut') ?? '').trim() || defaultOut;
  const guests = Math.max(1, Number(c.req.query('guests') ?? 2));
  const rooms = Math.max(1, Number(c.req.query('rooms') ?? 1));

  let nights = 3;
  const startMs = Date.parse(checkIn);
  const endMs = Date.parse(checkOut);
  if (!Number.isNaN(startMs) && !Number.isNaN(endMs) && endMs > startMs) {
    nights = Math.max(1, Math.min(30, Math.round((endMs - startMs) / 86_400_000)));
  }

  const marker = (c.env.TRAVELPAYOUTS_MARKER ?? '822326').trim();
  const searchCity = (qTokens[0] ? rawQuery.split(/[,&/]/)[0].trim() : rawQuery) || 'Goa';

  let liveHotels: TripDeal[] = [];
  let source = 'curated-affiliate';
  let resolvedCity = searchCity;

  // Free-tier live hotel directory via OpenStreetMap Nominatim + Overpass
  if (rawQuery.length >= 2) {
    try {
      const nomCtrl = new AbortController();
      const nomTimer = setTimeout(() => nomCtrl.abort(), 3500);
      const nomUrl = new URL('https://nominatim.openstreetmap.org/search');
      nomUrl.searchParams.set('q', searchCity);
      nomUrl.searchParams.set('format', 'jsonv2');
      nomUrl.searchParams.set('limit', '1');

      const nomRes = await fetch(nomUrl.toString(), {
        signal: nomCtrl.signal,
        headers: OSM_HEADERS,
      });
      clearTimeout(nomTimer);

      if (nomRes.ok) {
        const places = (await nomRes.json()) as NominatimPlace[];
        const place = places[0];
        if (place?.lat && place?.lon) {
          resolvedCity = place.name || searchCity;
          const ovQuery = `[out:json][timeout:6];(node["tourism"~"hotel|resort|guest_house|hostel"]["name"](around:18000,${place.lat},${place.lon});way["tourism"~"hotel|resort|guest_house|hostel"]["name"](around:18000,${place.lat},${place.lon}););out center 12;`;
          const ovCtrl = new AbortController();
          const ovTimer = setTimeout(() => ovCtrl.abort(), 5000);
          const ovRes = await fetch('https://overpass-api.de/api/interpreter', {
            method: 'POST',
            signal: ovCtrl.signal,
            headers: {
              ...OSM_HEADERS,
              'Content-Type': 'application/x-www-form-urlencoded',
            },
            body: `data=${encodeURIComponent(ovQuery)}`,
          });
          clearTimeout(ovTimer);

          if (ovRes.ok) {
            const ovBody = (await ovRes.json()) as { elements?: OverpassElement[] };
            const seen = new Set<string>();
            const elements = ovBody.elements ?? [];
            for (const el of elements) {
              const tags = el.tags ?? {};
              const name = (tags.name ?? '').trim();
              if (!name) continue;
              const key = name.toLowerCase();
              if (seen.has(key)) continue;
              seen.add(key);

              const kind = formatTourismType(tags.tourism);
              const stars = tags.stars ? `${tags.stars}★ ` : '';
              const area = tags['addr:city'] || tags['addr:suburb'] || tags['addr:street'] || resolvedCity;
              const nightly = estimateNightlyByType(tags.tourism, tags.stars);
              const estTotal = nightly * rooms * nights;

              liveHotels.push({
                id: `osm-${el.id ?? seen.size}`,
                title: `${stars}${kind} in ${area}`,
                hotelName: name,
                destination: resolvedCity,
                duration: `${nights}N / ${nights + 1}D`,
                pricePerNightPerRoom: nightly,
                pricePerPerson: Math.round(estTotal / guests),
                originalPricePerPerson: Math.round((estTotal * 1.15) / guests),
                discountBadge: `${stars}${kind.toUpperCase()}`,
                maxGuestsPerRoom: 3,
                minMembers: guests,
                highlights: [
                  `Check live rates for ${checkIn} to ${checkOut}`,
                  `${rooms} room(s) • ${guests} guest(s) (est. budget)`,
                ],
                url: buildAffiliateSearchUrl({
                  destination: `${name}, ${resolvedCity}`,
                  checkIn,
                  checkOut,
                  guests,
                  rooms,
                  marker,
                }),
              });

              if (liveHotels.length >= 10) break;
            }
            if (liveHotels.length > 0) {
              source = 'osm-travelpayouts';
            }
          }
        }
      }
    } catch {
      // Fall back gracefully if OSM/Overpass is busy
    }
  }

  const curatedMatches = FALLBACK_CURATED_DEALS.filter((d) => {
    if (!q) return true;
    const hay = `${d.destination} ${d.title} ${d.hotelName ?? ''}`.toLowerCase();
    return hay.includes(q) || qTokens.some((tok) => hay.includes(tok));
  });

  const baseList =
    liveHotels.length > 0
      ? liveHotels
      : curatedMatches.length > 0
        ? curatedMatches
        : [
            {
              id: `tp-search-${Date.now()}`,
              title: `Compare All Stays in ${searchCity}`,
              hotelName: `${searchCity} Hotels & Resorts`,
              destination: searchCity,
              duration: `${nights}N / ${nights + 1}D`,
              pricePerNightPerRoom: 4000,
              pricePerPerson: Math.round((4000 * rooms * nights) / guests),
              originalPricePerPerson: Math.round((4800 * rooms * nights) / guests),
              discountBadge: 'AFFILIATE SEARCH',
              maxGuestsPerRoom: 3,
              minMembers: guests,
              highlights: [
                `Search live rates for ${checkIn} to ${checkOut}`,
                `${rooms} room(s) • ${guests} guest(s)`,
              ],
              url: buildAffiliateSearchUrl({
                destination: searchCity,
                checkIn,
                checkOut,
                guests,
                rooms,
                marker,
              }),
            },
          ];

  const enriched = baseList.map((d) => {
    const roomRate = d.pricePerNightPerRoom || Math.round(d.pricePerPerson / 3);
    const estimatedStayTotal = roomRate * rooms * nights;
    const estimatedPerGuest = Math.round(estimatedStayTotal / guests);
    const trackedUrl = d.url.includes('marker=')
      ? d.url
      : buildAffiliateSearchUrl({
          destination: d.destination,
          checkIn,
          checkOut,
          guests,
          rooms,
          marker,
        });
    return {
      ...d,
      url: trackedUrl,
      searchNights: nights,
      searchRooms: rooms,
      searchGuests: guests,
      estimatedStayTotal,
      estimatedPerGuest,
    };
  });

  return c.json({
    source,
    marker,
    query: { q: rawQuery, checkIn, checkOut, guests, rooms, nights },
    deals: enriched,
  });
});
