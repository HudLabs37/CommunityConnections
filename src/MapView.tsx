import { useEffect, useState } from 'react'
import { MapContainer, TileLayer, Circle, CircleMarker, Popup, useMap } from 'react-leaflet'
import 'leaflet/dist/leaflet.css'
import { supabase } from './supabase'

type Pin = { id: number; name: string; category: string; lat: number; lng: number; phone: string | null; website: string | null }
const DOWNTOWN: [number, number] = [43.6532, -79.3832]

function km(a: [number, number], b: [number, number]) {
  const R = 6371, dLat = (b[0] - a[0]) * Math.PI / 180, dLng = (b[1] - a[1]) * Math.PI / 180
  const x = Math.sin(dLat / 2) ** 2 + Math.cos(a[0] * Math.PI / 180) * Math.cos(b[0] * Math.PI / 180) * Math.sin(dLng / 2) ** 2
  return 2 * R * Math.asin(Math.sqrt(x))
}

function Recenter({ at }: { at: [number, number] }) {
  const map = useMap()
  useEffect(() => { map.setView(at) }, [at, map])
  return null
}

export default function MapView() {
  const [me, setMe] = useState<[number, number]>(DOWNTOWN)
  const [located, setLocated] = useState(false)
  const [radius, setRadius] = useState(5)
  const [pins, setPins] = useState<Pin[]>([])

  useEffect(() => {
    supabase.from('resources').select('id, name, category, lat, lng, phone, website').not('lat', 'is', null)
      .then(({ data }) => setPins((data ?? []) as Pin[]))
  }, [])

  function locate() {
    navigator.geolocation?.getCurrentPosition(p => { setMe([p.coords.latitude, p.coords.longitude]); setLocated(true) })
  }

  const inside = pins.filter(p => km(me, [p.lat, p.lng]) <= radius)
    .sort((a, b) => km(me, [a.lat, a.lng]) - km(me, [b.lat, b.lng]))

  return (
    <section className="map-card">
      <div className="map-controls">
        <button className="chip active" onClick={locate}>📍 {located ? 'Update my location' : 'Use my location'}</button>
        <label>Radius: <strong>{radius} km</strong>
          <input type="range" min={1} max={30} value={radius} onChange={e => setRadius(Number(e.target.value))} />
        </label>
      </div>
      <MapContainer center={me} zoom={11} style={{ height: 340, borderRadius: 16 }} scrollWheelZoom={false}>
        <TileLayer attribution='&copy; OpenStreetMap contributors' url="https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png" />
        <Recenter at={me} />
        <Circle center={me} radius={radius * 1000} pathOptions={{ color: '#16a36b', fillOpacity: 0.08 }} />
        <CircleMarker center={me} radius={8} pathOptions={{ color: '#fff', fillColor: '#2563eb', fillOpacity: 1, weight: 3 }}>
          <Popup>You are here{located ? '' : ' (downtown Toronto until you share your location)'}</Popup>
        </CircleMarker>
        {pins.map(p => {
          const isIn = km(me, [p.lat, p.lng]) <= radius
          return (
            <CircleMarker key={p.id} center={[p.lat, p.lng]} radius={9}
              pathOptions={{ color: '#fff', weight: 2, fillColor: isIn ? '#16a36b' : '#9ca3af', fillOpacity: 1 }}>
              <Popup><strong>{p.name}</strong><br />{p.category}<br />{p.phone && <a href={`tel:${p.phone.replace(/[^0-9]/g, '')}`}>Call {p.phone}</a>}</Popup>
            </CircleMarker>
          )
        })}
      </MapContainer>
      <p className="small">{inside.length} place{inside.length === 1 ? '' : 's'} within {radius} km{inside.length ? ': ' + inside.map(p => `${p.name} (${km(me, [p.lat, p.lng]).toFixed(1)} km)`).join(' · ') : '. Try a bigger radius.'}</p>
      <p className="small muted">Phone and online services work from anywhere and aren't pinned. Locations are approximate.</p>
    </section>
  )
}
