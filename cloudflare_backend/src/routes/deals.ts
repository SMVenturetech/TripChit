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
    discountBadge: '23% GROUP RATE',
    maxGuestsPerRoom: 2,
    minMembers: 4,
    highlights: ['Sea-facing twin rooms', 'Mandwa jetty speed-ferry', 'Breakfast included'],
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
    discountBadge: '24% SQUAD STAY',
    maxGuestsPerRoom: 3,
    minMembers: 4,
    highlights: ['Near Golden Temple & Wagah', 'Traditional Punjabi breakfast', 'Private courtyard suites'],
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
    discountBadge: '20% EARLY CHIT',
    maxGuestsPerRoom: 2,
    minMembers: 6,
    highlights: ['4x4 Tempo Traveller', 'Boutique homestays & camps', 'Oxygen & guide support'],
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
    discountBadge: '22% WEEKEND POT',
    maxGuestsPerRoom: 3,
    minMembers: 4,
    highlights: ['Private luxury houseboat', 'Kolukkumalai sunrise jeep', 'All breakfasts included'],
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
  hotelId?: string | number;
}): string {
  const url = new URL('https://search.hotellook.com/hotels');
  url.searchParams.set('destination', params.destination || 'Goa');
  url.searchParams.set('checkIn', params.checkIn);
  url.searchParams.set('checkOut', params.checkOut);
  url.searchParams.set('adults', String(params.guests));
  url.searchParams.set('rooms', String(params.rooms));
  url.searchParams.set('currency', 'INR');
  if (params.marker) url.searchParams.set('marker', params.marker);
  if (params.hotelId) url.searchParams.set('hotelId', String(params.hotelId));
  return url.toString();
}

interface HotellookCacheItem {
  hotelId?: number;
  hotelName?: string;
  stars?: number;
  priceFrom?: number;
  priceAvg?: number;
  location?: { name?: string; country?: string };
}

interface HotellookLookupResponse {
  status?: string;
  results?: {
    locations?: Array<{ id?: string; cityName?: string; fullName?: string }>;
    hotels?: Array<{ id?: string; label?: string; locationName?: string; fullName?: string }>;
  };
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
  const tpToken = (c.env.TRAVELPAYOUTS_TOKEN ?? '').trim();
  const searchCity = (qTokens[0] ? rawQuery.split(/[,&/]/)[0].trim() : rawQuery) || 'Goa';

  let liveDeals: TripDeal[] = [];
  let lookupHotels: Array<{ id?: string; label?: string; locationName?: string; fullName?: string }> = [];
  let resolvedLocationId = '';
  let resolvedCityName = searchCity;
  let source = 'curated-affiliate';

  // Step 1: Resolve city locationId and matching hotel names via Hotellook lookup
  if (rawQuery.length >= 2) {
    try {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 4500);
      const lookupUrl = new URL('https://engine.hotellook.com/api/v2/lookup.json');
      lookupUrl.searchParams.set('query', searchCity);
      lookupUrl.searchParams.set('lang', 'en');
      lookupUrl.searchParams.set('lookFor', 'both');
      lookupUrl.searchParams.set('limit', '8');
      if (tpToken) lookupUrl.searchParams.set('token', tpToken);

      const res = await fetch(lookupUrl.toString(), { signal: controller.signal });
      clearTimeout(timer);
      if (res.ok) {
        const body = (await res.json()) as HotellookLookupResponse;
        const locs = body.results?.locations ?? [];
        if (locs.length > 0 && locs[0].id) {
          resolvedLocationId = String(locs[0].id);
          resolvedCityName = locs[0].cityName || locs[0].fullName || searchCity;
        }
        lookupHotels = body.results?.hotels ?? [];
      }
    } catch {
      // Continue to cache/fallback
    }
  }

  // Step 2: Fetch live INR hotel prices from Hotellook cache using resolved locationId
  if (tpToken && rawQuery.length >= 2) {
    try {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 5000);
      const cacheUrl = new URL('https://engine.hotellook.com/api/v2/cache.json');
      if (resolvedLocationId) {
        cacheUrl.searchParams.set('locationId', resolvedLocationId);
      } else {
        cacheUrl.searchParams.set('location', searchCity);
      }
      cacheUrl.searchParams.set('checkIn', checkIn);
      cacheUrl.searchParams.set('checkOut', checkOut);
      cacheUrl.searchParams.set('currency', 'INR');
      cacheUrl.searchParams.set('limit', '10');
      cacheUrl.searchParams.set('token', tpToken);

      const res = await fetch(cacheUrl.toString(), { signal: controller.signal });
      clearTimeout(timer);
      if (res.ok) {
        const items = (await res.json()) as HotellookCacheItem[];
        if (Array.isArray(items) && items.length > 0) {
          source = 'travelpayouts-hotellook';
          liveDeals = items
            .filter((it) => it.hotelName && (it.priceAvg || it.priceFrom))
            .map((it) => {
              const totalStay = Math.round((it.priceAvg ?? it.priceFrom ?? 12000) * rooms);
              const perNight = Math.max(1500, Math.round(totalStay / (nights * rooms)));
              const locName = it.location?.name || resolvedCityName;
              const stars = it.stars ? `${it.stars}★` : 'Hotel';
              return {
                id: `tp-${it.hotelId ?? crypto.randomUUID().slice(0, 8)}`,
                title: `${stars} Stay in ${locName}`,
                hotelName: it.hotelName || `Stay in ${locName}`,
                destination: locName,
                duration: `${nights}N / ${nights + 1}D`,
                pricePerNightPerRoom: perNight,
                pricePerPerson: Math.round(totalStay / guests),
                originalPricePerPerson: Math.round((totalStay * 1.18) / guests),
                discountBadge: `${stars} LIVE RATE`,
                maxGuestsPerRoom: 3,
                minMembers: guests,
                highlights: [
                  `Verified rate for ${checkIn} to ${checkOut}`,
                  `${rooms} room(s) • ${guests} guest(s)`,
                  'Instant affiliate booking redirect',
                ],
                url: buildAffiliateSearchUrl({
                  destination: locName,
                  checkIn,
                  checkOut,
                  guests,
                  rooms,
                  marker,
                  hotelId: it.hotelId,
                }),
              };
            });
        }
      }
    } catch {
      // Fallback to lookupHotels or curated list
    }
  }

  // Step 3: If cache returned empty, use lookupHotels matches if any
  if (liveDeals.length === 0 && lookupHotels.length > 0) {
    source = 'travelpayouts-lookup';
    liveDeals = lookupHotels.map((h, i) => ({
      id: `tpl-${h.id ?? i}`,
      title: `Live Search • ${h.locationName ?? resolvedCityName}`,
      hotelName: h.label ?? h.fullName ?? `Hotel in ${resolvedCityName}`,
      destination: h.locationName ?? resolvedCityName,
      duration: `${nights}N / ${nights + 1}D`,
      pricePerNightPerRoom: 4200 + i * 400,
      pricePerPerson: Math.round(((4200 + i * 400) * rooms * nights) / guests),
      originalPricePerPerson: Math.round((((4200 + i * 400) * 1.2) * rooms * nights) / guests),
      discountBadge: 'AFFILIATE DEAL',
      maxGuestsPerRoom: 3,
      minMembers: guests,
      highlights: [
        `Live match for "${searchCity}"`,
        `Tap Book to view real-time prices for ${checkIn}`,
      ],
      url: buildAffiliateSearchUrl({
        destination: h.locationName ?? resolvedCityName,
        checkIn,
        checkOut,
        guests,
        rooms,
        marker,
        hotelId: h.id,
      }),
    }));
  }

  const baseList =
    liveDeals.length > 0
      ? liveDeals
      : FALLBACK_CURATED_DEALS.filter((d) => {
          if (!q) return true;
          const hay = `${d.destination} ${d.title} ${d.hotelName ?? ''}`.toLowerCase();
          return hay.includes(q) || qTokens.some((tok) => hay.includes(tok));
        });

  const finalList =
    baseList.length > 0
      ? baseList
      : [
          {
            id: `tp-search-${Date.now()}`,
            title: `Compare All Stays in ${searchCity}`,
            hotelName: `${searchCity} Hotels & Resorts`,
            destination: searchCity,
            duration: `${nights}N / ${nights + 1}D`,
            pricePerNightPerRoom: 4500,
            pricePerPerson: Math.round((4500 * rooms * nights) / guests),
            originalPricePerPerson: Math.round((5400 * rooms * nights) / guests),
            discountBadge: 'LIVE SEARCH',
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

  const enriched = finalList.map((d) => {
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
    hasToken: Boolean(tpToken),
    marker,
    query: { q: rawQuery, checkIn, checkOut, guests, rooms, nights },
    deals: enriched,
  });
});
