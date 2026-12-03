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
    discountBadge: '23% SQUAD DEAL',
    maxGuestsPerRoom: 3,
    minMembers: 4,
    highlights: ['Private pool villa near Palolem', 'Breakfast & airport pickup', 'Sunset catamaran pass'],
    url: 'https://smventuretech.com/trip-deals#smv-goa-villa-01',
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
    discountBadge: '23% GROUP RATE',
    maxGuestsPerRoom: 2,
    minMembers: 4,
    highlights: ['Sea-facing twin rooms', 'Mandwa jetty speed-ferry', 'Breakfast included'],
    url: 'https://smventuretech.com/trip-deals#smv-mumbai-stay-02',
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
    discountBadge: '20% EARLY CHIT',
    maxGuestsPerRoom: 2,
    minMembers: 6,
    highlights: ['4x4 Tempo Traveller', 'Boutique homestays & camps', 'Oxygen & guide support'],
    url: 'https://smventuretech.com/trip-deals#smv-spiti-03',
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
    discountBadge: '22% WEEKEND POT',
    maxGuestsPerRoom: 3,
    minMembers: 4,
    highlights: ['Private luxury houseboat', 'Kolukkumalai sunrise jeep', 'All breakfasts included'],
    url: 'https://smventuretech.com/trip-deals#smv-munnar-04',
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
    discountBadge: '24% SQUAD STAY',
    maxGuestsPerRoom: 3,
    minMembers: 4,
    highlights: ['Near Golden Temple & Wagah', 'Traditional Punjabi breakfast', 'Private courtyard suites'],
    url: 'https://smventuretech.com/trip-deals#smv-punjab-05',
  },
];

export const dealsRoutes = new Hono<{ Bindings: AppBindings; Variables: AppVariables }>();

dealsRoutes.get('/', async (c) => {
  const q = (c.req.query('q') ?? '').trim().toLowerCase();
  const qTokens = q.split(/[\s,&/+-]+/).filter((t) => t.length >= 3);
  const checkIn = (c.req.query('checkIn') ?? '').trim();
  const checkOut = (c.req.query('checkOut') ?? '').trim();
  const guests = Math.max(1, Number(c.req.query('guests') ?? 2));
  const rooms = Math.max(1, Number(c.req.query('rooms') ?? 1));

  let nights = 3;
  if (checkIn && checkOut) {
    const startMs = Date.parse(checkIn);
    const endMs = Date.parse(checkOut);
    if (!Number.isNaN(startMs) && !Number.isNaN(endMs) && endMs > startMs) {
      nights = Math.max(1, Math.min(30, Math.round((endMs - startMs) / 86_400_000)));
    }
  }

  const sourceUrl = c.env.DEALS_SOURCE_URL || 'https://smventuretech.com/trip-deals';
  let liveDeals: TripDeal[] | null = null;
  let source = 'curated-fallback';

  try {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 5000);
    const baseJsonUrl = sourceUrl.endsWith('.json')
      ? sourceUrl
      : `${sourceUrl.replace(/\/$/, '')}/deals.json`;
    const upstream = new URL(baseJsonUrl);
    if (q) upstream.searchParams.set('q', q);
    if (checkIn) upstream.searchParams.set('checkIn', checkIn);
    if (checkOut) upstream.searchParams.set('checkOut', checkOut);
    upstream.searchParams.set('guests', String(guests));
    upstream.searchParams.set('rooms', String(rooms));

    const res = await fetch(upstream.toString(), {
      signal: controller.signal,
      headers: { Accept: 'application/json' },
    });
    clearTimeout(timeout);

    if (res.ok && res.headers.get('content-type')?.includes('application/json')) {
      const payload = (await res.json()) as { deals?: TripDeal[] } | TripDeal[];
      const list = Array.isArray(payload) ? payload : payload.deals;
      if (Array.isArray(list) && list.length > 0) {
        liveDeals = list;
        source = 'smventuretech.com';
      }
    }
  } catch {
    // Upstream unreachable or returned HTML; serve resilient fallback
  }

  const baseList = liveDeals ?? FALLBACK_CURATED_DEALS;
  const filtered = baseList
    .filter((d) => {
      if (!q) return true;
      const hay = `${d.destination} ${d.title} ${d.hotelName ?? ''}`.toLowerCase();
      return hay.includes(q) || qTokens.some((tok) => hay.includes(tok));
    })
    .map((d) => {
      const roomRate = d.pricePerNightPerRoom || Math.round(d.pricePerPerson / 3);
      const estimatedStayTotal = roomRate * rooms * nights;
      const estimatedPerGuest = Math.round(estimatedStayTotal / guests);
      return {
        ...d,
        searchNights: nights,
        searchRooms: rooms,
        searchGuests: guests,
        estimatedStayTotal,
        estimatedPerGuest,
      };
    });

  return c.json({
    source,
    query: { q, checkIn, checkOut, guests, rooms, nights },
    deals: filtered,
  });
});
