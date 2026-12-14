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

interface OpenMeteoGeoResponse {
  results?: Array<{
    name?: string;
    latitude?: number;
    longitude?: number;
    country?: string;
  }>;
}

interface PhotonFeature {
  geometry?: {
    coordinates?: number[];
  };
  properties?: {
    osm_id?: number;
    osm_key?: string;
    osm_value?: string;
    name?: string;
    city?: string;
    district?: string;
    county?: string;
    street?: string;
    state?: string;
    country?: string;
  };
}

interface PhotonResponse {
  features?: PhotonFeature[];
}

interface OverpassElement {
  id?: number;
  tags?: Record<string, string>;
}

interface FetchJsonResult<T> {
  ok: boolean;
  status: number;
  data: T | null;
}

const HTTP_HEADERS = {
  'User-Agent': 'TripChit/1.0 (+https://smventuretech.com)',
  Accept: 'application/json',
};

const TOURISM_HOTEL_VALUES = new Set(['hotel', 'resort', 'guest_house', 'hostel', 'motel', 'chalet', 'apartment']);
const HOTEL_NAME_HINT = /\b(hotel|resort|resorts|villa|villas|inn|lodge|residency|retreat|palace|suites|homestay|hostel|guest\s*house)\b/i;

async function fetchJsonWithTimeout<T>(
  url: string,
  init: RequestInit | undefined,
  timeoutMs: number
): Promise<FetchJsonResult<T>> {
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), timeoutMs);
  try {
    const res = await fetch(url, { ...(init ?? {}), signal: ctrl.signal });
    if (!res.ok) return { ok: false, status: res.status, data: null };
    const data = (await res.json()) as T;
    return { ok: true, status: res.status, data };
  } catch {
    return { ok: false, status: 0, data: null };
  } finally {
    clearTimeout(timer);
  }
}

function makeHotelDeal(params: {
  id: string;
  name: string;
  resolvedCity: string;
  area?: string;
  tourismType?: string;
  starsRaw?: string;
  nights: number;
  rooms: number;
  guests: number;
  checkIn: string;
  checkOut: string;
  marker: string;
}): TripDeal {
  const kind = formatTourismType(params.tourismType);
  const stars = params.starsRaw ? `${params.starsRaw}★ ` : '';
  const area = params.area || params.resolvedCity;
  const nightly = estimateNightlyByType(params.tourismType, params.starsRaw);
  const estTotal = nightly * params.rooms * params.nights;

  return {
    id: params.id,
    title: `${stars}${kind} in ${area}`,
    hotelName: params.name,
    destination: params.resolvedCity,
    duration: `${params.nights}N / ${params.nights + 1}D`,
    pricePerNightPerRoom: nightly,
    pricePerPerson: Math.round(estTotal / params.guests),
    originalPricePerPerson: Math.round((estTotal * 1.15) / params.guests),
    discountBadge: `${stars}${kind.toUpperCase()}`,
    maxGuestsPerRoom: 3,
    minMembers: params.guests,
    highlights: [
      `Check live rates for ${params.checkIn} to ${params.checkOut}`,
      `${params.rooms} room(s) • ${params.guests} guest(s) (est. budget)`,
    ],
    url: buildAffiliateSearchUrl({
      destination: `${params.name}, ${params.resolvedCity}`,
      checkIn: params.checkIn,
      checkOut: params.checkOut,
      guests: params.guests,
      rooms: params.rooms,
      marker: params.marker,
    }),
  };
}

function formatTourismType(raw?: string): string {
  switch (raw) {
    case 'resort':
      return 'Resort';
    case 'guest_house':
      return 'Guest House';
    case 'hostel':
      return 'Hostel';
    case 'motel':
      return 'Motel';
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
  const debug: Record<string, unknown> = { searchCity };

  // Free-tier live hotel directory via Open-Meteo Geocoding + Photon Komoot (+ Overpass Kumi fallback)
  if (rawQuery.length >= 2) {
    let lat: number | undefined;
    let lon: number | undefined;

    const geoUrl = `https://geocoding-api.open-meteo.com/v1/search?name=${encodeURIComponent(searchCity)}&count=1&language=en&format=json`;
    const geoRes = await fetchJsonWithTimeout<OpenMeteoGeoResponse>(geoUrl, { headers: HTTP_HEADERS }, 3500);
    debug.openMeteoStatus = geoRes.status;
    const firstPlace = geoRes.data?.results?.[0];
    if (typeof firstPlace?.latitude === 'number' && typeof firstPlace?.longitude === 'number') {
      lat = firstPlace.latitude;
      lon = firstPlace.longitude;
      resolvedCity = firstPlace.name || searchCity;
    } else {
      const photonGeoUrl = `https://photon.komoot.io/api?q=${encodeURIComponent(searchCity)}&limit=1&lang=en`;
      const photonGeoRes = await fetchJsonWithTimeout<PhotonResponse>(photonGeoUrl, { headers: HTTP_HEADERS }, 3500);
      debug.photonGeoStatus = photonGeoRes.status;
      const feat = photonGeoRes.data?.features?.[0];
      const coords = feat?.geometry?.coordinates;
      if (coords && coords.length >= 2) {
        lon = coords[0];
        lat = coords[1];
        resolvedCity = feat?.properties?.name || feat?.properties?.city || searchCity;
      }
    }

    debug.resolvedCity = resolvedCity;
    debug.lat = lat;
    debug.lon = lon;

    const seen = new Set<string>();
    const addDeal = (deal: TripDeal) => {
      const key = deal.hotelName.toLowerCase();
      if (!deal.hotelName || seen.has(key) || liveHotels.length >= 12) return;
      seen.add(key);
      liveHotels.push(deal);
    };

    if (typeof lat === 'number' && typeof lon === 'number') {
      const revUrl =
        `https://photon.komoot.io/reverse?lat=${lat}&lon=${lon}&radius=30&limit=15&lang=en` +
        '&osm_tag=tourism:hotel&osm_tag=tourism:resort&osm_tag=tourism:guest_house&osm_tag=tourism:hostel';
      const textUrl =
        `https://photon.komoot.io/api?q=${encodeURIComponent(`hotel ${searchCity}`)}` +
        `&lat=${lat}&lon=${lon}&limit=12&lang=en`;

      const [revRes, textRes] = await Promise.all([
        fetchJsonWithTimeout<PhotonResponse>(revUrl, { headers: HTTP_HEADERS }, 4000),
        fetchJsonWithTimeout<PhotonResponse>(textUrl, { headers: HTTP_HEADERS }, 4000),
      ]);
      debug.photonRevStatus = revRes.status;
      debug.photonTextStatus = textRes.status;

      for (const f of revRes.data?.features ?? []) {
        const p = f.properties ?? {};
        const name = (p.name ?? '').trim();
        if (!name) continue;
        addDeal(
          makeHotelDeal({
            id: `ph-rev-${p.osm_id ?? seen.size + 1}`,
            name,
            resolvedCity,
            area: p.city || p.district || p.street || p.county || resolvedCity,
            tourismType: p.osm_value,
            nights,
            rooms,
            guests,
            checkIn,
            checkOut,
            marker,
          })
        );
      }

      for (const f of textRes.data?.features ?? []) {
        const p = f.properties ?? {};
        const name = (p.name ?? '').trim();
        if (!name) continue;
        const isStay =
          (p.osm_key === 'tourism' && TOURISM_HOTEL_VALUES.has(p.osm_value ?? '')) ||
          HOTEL_NAME_HINT.test(name);
        if (!isStay) continue;
        addDeal(
          makeHotelDeal({
            id: `ph-txt-${p.osm_id ?? seen.size + 1}`,
            name,
            resolvedCity,
            area: p.city || p.district || p.street || p.county || resolvedCity,
            tourismType: TOURISM_HOTEL_VALUES.has(p.osm_value ?? '') ? p.osm_value : 'hotel',
            nights,
            rooms,
            guests,
            checkIn,
            checkOut,
            marker,
          })
        );
      }

      if (liveHotels.length > 0) {
        source = 'photon-travelpayouts';
      } else {
        const ovQuery = `[out:json][timeout:6];(node["tourism"~"hotel|resort|guest_house|hostel"]["name"](around:18000,${lat},${lon});way["tourism"~"hotel|resort|guest_house|hostel"]["name"](around:18000,${lat},${lon}););out center 12;`;
        const kumiRes = await fetchJsonWithTimeout<{ elements?: OverpassElement[] }>(
          'https://overpass.kumi.systems/api/interpreter',
          {
            method: 'POST',
            headers: {
              ...HTTP_HEADERS,
              'Content-Type': 'application/x-www-form-urlencoded',
            },
            body: `data=${encodeURIComponent(ovQuery)}`,
          },
          5000
        );
        debug.kumiStatus = kumiRes.status;

        for (const el of kumiRes.data?.elements ?? []) {
          const tags = el.tags ?? {};
          const name = (tags.name ?? '').trim();
          if (!name) continue;
          addDeal(
            makeHotelDeal({
              id: `osm-${el.id ?? seen.size + 1}`,
              name,
              resolvedCity,
              area: tags['addr:city'] || tags['addr:suburb'] || tags['addr:street'] || resolvedCity,
              tourismType: tags.tourism,
              starsRaw: tags.stars,
              nights,
              rooms,
              guests,
              checkIn,
              checkOut,
              marker,
            })
          );
        }
        if (liveHotels.length > 0) {
          source = 'overpass-travelpayouts';
        }
      }
    }
  }

  debug.liveCount = liveHotels.length;

  const curatedMatches = FALLBACK_CURATED_DEALS.filter((d) => {
    if (!q) return true;
    const hay = `${d.destination} ${d.title} ${d.hotelName ?? ''}`.toLowerCase();
    return hay.includes(q) || qTokens.some((tok) => hay.includes(tok));
  });

  const citySearchTiers: TripDeal[] =
    rawQuery.length >= 2
      ? [
          {
            id: `tp-all-${searchCity.toLowerCase().replace(/[^a-z0-9]+/g, '-')}`,
            title: `Resorts & Top-Rated Stays in ${resolvedCity}`,
            hotelName: `${resolvedCity} Resorts & Boutique Hotels`,
            destination: resolvedCity,
            duration: `${nights}N / ${nights + 1}D`,
            pricePerNightPerRoom: 4500,
            pricePerPerson: Math.round((4500 * rooms * nights) / guests),
            originalPricePerPerson: Math.round((5400 * rooms * nights) / guests),
            discountBadge: 'LIVE RATES',
            maxGuestsPerRoom: 3,
            minMembers: guests,
            highlights: [
              `Search live rates for ${checkIn} to ${checkOut}`,
              `${rooms} room(s) • ${guests} guest(s) (est. budget)`,
            ],
            url: buildAffiliateSearchUrl({
              destination: `${resolvedCity} resorts`,
              checkIn,
              checkOut,
              guests,
              rooms,
              marker,
            }),
          },
          {
            id: `tp-villas-${searchCity.toLowerCase().replace(/[^a-z0-9]+/g, '-')}`,
            title: `Group Villas & Homestays in ${resolvedCity}`,
            hotelName: `${resolvedCity} Group Villas & Homestays`,
            destination: resolvedCity,
            duration: `${nights}N / ${nights + 1}D`,
            pricePerNightPerRoom: 3200,
            pricePerPerson: Math.round((3200 * rooms * nights) / guests),
            originalPricePerPerson: Math.round((3900 * rooms * nights) / guests),
            discountBadge: 'GROUP STAYS',
            maxGuestsPerRoom: 4,
            minMembers: guests,
            highlights: [
              `Compare group stays for ${checkIn} to ${checkOut}`,
              `${rooms} room(s) • ${guests} guest(s) (est. budget)`,
            ],
            url: buildAffiliateSearchUrl({
              destination: resolvedCity,
              checkIn,
              checkOut,
              guests,
              rooms,
              marker,
            }),
          },
        ]
      : [];

  const baseList =
    liveHotels.length > 0
      ? liveHotels
      : curatedMatches.length > 0
        ? [...curatedMatches, ...citySearchTiers]
        : citySearchTiers;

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
    debug,
    query: { q: rawQuery, checkIn, checkOut, guests, rooms, nights },
    deals: enriched,
  });
});
