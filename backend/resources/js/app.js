const POLL_MS = Number(document.body.dataset.pollSeconds || 30) * 1000;
const COLORS = { normal: '#15803d', clear: '#15803d', alert: '#b45309', potentially_unsafe: '#b45309', critical: '#b91c1c', impassable: '#b91c1c', unknown: '#475569', unclassified: '#475569' };

const time = (iso) => iso
    ? new Intl.DateTimeFormat('en-PH', { dateStyle: 'medium', timeStyle: 'short', timeZone: 'Asia/Manila' }).format(new Date(iso)) + ' PHT'
    : 'No data';

function el(tag, text, className) {
    const node = document.createElement(tag);
    if (text) node.textContent = text;
    if (className) node.className = className;
    return node;
}

document.addEventListener('submit', (event) => {
    const message = event.target.dataset?.confirm;
    if (message && !window.confirm(message)) event.preventDefault();
});

// Show or hide a typed password. The button stays hidden without JavaScript.
document.querySelectorAll('[data-reveal]').forEach((button) => {
    const input = document.getElementById(button.dataset.reveal);
    button.hidden = false;
    button.addEventListener('click', () => {
        const show = input.type === 'password';
        input.type = show ? 'text' : 'password';
        button.textContent = show ? 'Hide' : 'Show';
        button.setAttribute('aria-pressed', show);
        input.focus();
    });
});

document.querySelectorAll('form[data-busy]').forEach((form) => {
    const button = form.querySelector('button:not([type=button])');
    const label = button.textContent;
    form.addEventListener('submit', () => { button.disabled = true; button.textContent = form.dataset.busy; });
    // The back button can restore the page exactly as it was left.
    window.addEventListener('pageshow', () => { button.disabled = false; button.textContent = label; });
});

document.querySelectorAll('[data-menu]').forEach((menu) => {
    document.addEventListener('click', (event) => { if (!menu.contains(event.target)) menu.open = false; });
    menu.addEventListener('keydown', (event) => {
        if (event.key !== 'Escape' || !menu.open) return;
        menu.open = false;
        menu.querySelector('summary').focus();
    });
});

document.querySelectorAll('[data-levels]').forEach((box) => {
    const buttons = box.querySelectorAll('[data-show]');
    buttons.forEach((button) => button.addEventListener('click', () => {
        buttons.forEach((other) => other.setAttribute('aria-pressed', other === button));
        box.querySelectorAll('[data-level]').forEach((panel) => { panel.hidden = panel.dataset.level !== button.dataset.show; });
    }));
});

/** Runs fn now-ish and on an interval, but only while the page is visible. */
function poll(fn) {
    setInterval(() => { if (!document.hidden) fn(); }, POLL_MS);
    document.addEventListener('visibilitychange', () => { if (!document.hidden) fn(); });
}

function connection(ok) {
    const banner = document.getElementById('connection');
    if (banner) banner.hidden = ok;
}

// Server-rendered pages refresh their live regions in place.
if (document.querySelector('#live, [data-live]')) {
    const regions = () => document.querySelectorAll('#live, [data-live]');
    poll(async () => {
        try {
            const response = await fetch(location.href, { headers: { Accept: 'text/html' } });
            if (!response.ok) throw new Error(response.status);
            const page = new DOMParser().parseFromString(await response.text(), 'text/html');
            regions().forEach((live) => {
                const next = page.getElementById(live.id);
                if (next && !live.contains(document.activeElement)) live.replaceChildren(...next.childNodes);
            });
            connection(true);
        } catch {
            connection(false);
        }
    });
}

const mapNodes = document.querySelectorAll('[data-map]');
if (mapNodes.length) {
    const [{ default: L }] = await Promise.all([import('leaflet'), import('leaflet/dist/leaflet.css')]);

    const createMap = (node) => {
        const map = L.map(node).setView(JSON.parse(node.dataset.center), 14);
        L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
            maxZoom: 19, attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors',
        }).addTo(map);
        return map;
    };
    const popup = (item, detail, href) => {
        const box = el('div');
        if (item.is_demo) box.append(el('p', 'DEMO DATA, not a live reading', 'font-bold text-purple-800'));
        box.append(el('p', item.name, 'font-bold'), el('p', `Status: ${item.status_label}`), el('p', detail));
        const link = el('a', 'View details');
        link.href = href;
        box.append(link);
        return box;
    };
    const GLYPHS = { normal: 'M12 18l4 4 8-9', alert: 'M18 10v9M18 25v.01', critical: 'M13 13l10 10M23 13L13 23' };
    const pin = (status) => L.divIcon({
        className: 'pin', iconSize: [36, 46], iconAnchor: [18, 45], popupAnchor: [0, -40],
        html: `<svg aria-hidden="true" width="36" height="46" viewBox="0 0 36 46"><path fill="${COLORS[status]}" stroke="#fff" stroke-width="2.5" d="M18 44C12 36 2 28 2 18a16 16 0 0 1 32 0c0 10-10 18-16 26z"/><path fill="none" stroke="#fff" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round" d="${GLYPHS[status] ?? 'M14 14a4 4 0 1 1 5 4c-1 .5-1 1-1 2M18 25v.01'}"/></svg>`,
    });
    // A white edge keeps lines readable over the map and separates the dashes.
    const casing = (geometry, weight) => L.polyline(geometry, { color: '#fff', weight: weight + 5, opacity: 0.95, interactive: false });
    const roadLine = (road) => L.featureGroup([casing(road.geometry, 7), L.polyline(road.geometry, {
        color: COLORS[road.status], weight: 7,
        // Dashes mean "affected", so colour is not the only signal.
        dashArray: ['potentially_unsafe', 'impassable'].includes(road.status) ? '10 12' : null,
    })]);

    const modes = {
        live(map) {
            const layer = L.layerGroup().addTo(map);
            const show = (id, visible) => { const node = document.getElementById(id); if (node) node.hidden = !visible; };
            const updated = document.getElementById('map-updated');
            const list = document.getElementById('map-list');
            const targets = new Map();
            const focus = (key) => {
                const target = targets.get(key);
                if (!target) return;
                map.fitBounds(target.bounds, { maxZoom: 16, padding: [60, 60] });
                target.layer.openPopup();
                map.getContainer().scrollIntoView({ block: 'nearest' });
            };
            const fillList = (data) => {
                if (!list || list.contains(document.activeElement)) return;
                const section = (title, items, kind) => {
                    const rows = el('ul', '', '-mx-2 mb-4');
                    items.forEach((item) => {
                        const row = el('button', '', 'flex min-h-12 w-full cursor-pointer items-center gap-3 rounded-lg px-2 py-1 text-left hover:bg-mist');
                        const dot = el('span', '', 'size-3.5 shrink-0 rounded-full');
                        dot.style.background = COLORS[item.status];
                        const text = el('span');
                        text.append(el('span', item.name, 'font-semibold'), el('span', `${item.is_demo ? 'DEMO DATA. ' : ''}${item.status_label}`, 'block text-sm text-slate-600'));
                        row.append(dot, text);
                        row.addEventListener('click', () => focus(kind + item.id));
                        const li = el('li');
                        li.append(row);
                        rows.append(li);
                    });
                    return items.length ? [el('h2', title, 'mb-1 font-bold text-navy'), rows] : [];
                };
                list.replaceChildren(...section('Sensors', data.sensors, 's'), ...section('Roads', data.roads, 'r'));
            };
            let fitted = false;
            const load = async () => {
                try {
                    const response = await fetch('/api/v1/dashboard', { headers: { Accept: 'application/json' } });
                    if (!response.ok) throw new Error(response.status);
                    const { data, meta } = await response.json();
                    // Refreshing must not close what the person is reading.
                    const open = [...targets].find(([, target]) => target.layer.isPopupOpen())?.[0];
                    layer.clearLayers();
                    targets.clear();
                    const points = [];
                    data.roads.forEach((road) => {
                        points.push(...road.geometry);
                        const line = roadLine(road).bindPopup(popup(road, road.reason, `/roads/${road.id}`)).addTo(layer);
                        targets.set(`r${road.id}`, { layer: line, bounds: line.getBounds() });
                    });
                    data.sensors.forEach((sensor) => {
                        points.push([sensor.latitude, sensor.longitude]);
                        const reading = sensor.latest_reading;
                        const position = [sensor.latitude, sensor.longitude];
                        const marker = L.marker(position, { icon: pin(sensor.status), title: `${sensor.name}, ${sensor.status_label}`, alt: `${sensor.name}, ${sensor.status_label}` })
                            .bindPopup(popup(sensor, reading ? `${reading.level_label} at ${time(reading.recorded_at)}` : 'No readings yet', `/sensors/${sensor.id}`))
                            .addTo(layer);
                        targets.set(`s${sensor.id}`, { layer: marker, bounds: L.latLngBounds([position, position]) });
                    });
                    targets.get(open)?.layer.openPopup();
                    fillList(data);
                    if (!fitted && points.length) { map.fitBounds(points, { padding: [40, 40], maxZoom: 16 }); fitted = true; }
                    show('map-empty', points.length === 0);
                    show('map-demo', [...data.sensors, ...data.roads].some((item) => item.is_demo));
                    if (updated) updated.textContent = `Last updated ${time(meta.server_time)}`;
                    connection(true);
                } catch {
                    connection(false);
                }
            };
            load();
            poll(load);
        },
        road(map, node) {
            const { road, routes } = JSON.parse(document.getElementById(node.dataset.source).textContent);
            const group = L.featureGroup();
            routes.forEach((route) => {
                group.addLayer(casing(route.geometry, 7));
                group.addLayer(L.polyline(route.geometry, { color: '#0f62c4', weight: 7 }).bindPopup(el('b', `Alternative: ${route.name}`)));
            });
            group.addLayer(roadLine(road)).addTo(map);
            if (routes.length) {
                // Where the detour leaves and rejoins the affected road.
                [road.geometry[0], road.geometry[road.geometry.length - 1]].forEach((point) => L.circleMarker(point, { radius: 8, color: '#012a4c', weight: 4, fillColor: '#fff', fillOpacity: 1 })
                    .bindPopup(el('b', 'The detour joins the affected road here')).addTo(map));
            }
            map.fitBounds(group.getBounds(), { padding: [30, 30], maxZoom: 16 });
        },
        point(map) {
            const lat = document.getElementById('latitude');
            const lng = document.getElementById('longitude');
            const marker = L.circleMarker([0, 0], { radius: 10, color: '#0f62c4' });
            const draw = (center) => {
                if (lat.value === '' || lng.value === '' || Math.abs(lat.value) > 90) return;
                marker.setLatLng([lat.value, lng.value]).addTo(map);
                if (center) map.setView([lat.value, lng.value], 16);
            };
            map.on('click', ({ latlng }) => { lat.value = latlng.lat.toFixed(6); lng.value = latlng.lng.toFixed(6); draw(); });
            [lat, lng].forEach((input) => input.addEventListener('change', () => draw(true)));
            draw(true);
        },
        line(map) {
            const input = document.getElementById('geometry');
            const line = L.polyline([], { color: '#0f62c4', weight: 6 }).addTo(map);
            const dots = L.layerGroup().addTo(map);
            const draw = (fit) => {
                const points = input.value.split('\n').map((row) => row.split(',').map(Number)).filter((p) => p.length === 2 && p.every(Number.isFinite));
                line.setLatLngs(points);
                dots.clearLayers();
                points.forEach((point) => L.circleMarker(point, { radius: 4, color: '#071a3d' }).addTo(dots));
                if (fit && points.length) map.fitBounds(line.getBounds(), { padding: [30, 30], maxZoom: 17 });
            };
            map.on('click', ({ latlng }) => { input.value = `${input.value.trim()}\n${latlng.lat.toFixed(6)}, ${latlng.lng.toFixed(6)}`.trim(); draw(); });
            input.addEventListener('input', () => draw());
            const status = document.getElementById('line-status');
            const follow = document.getElementById('follow-streets');
            let beforeFollow = null;
            document.getElementById('undo-point').addEventListener('click', () => {
                // Undo a street match as one step, then point by point.
                input.value = beforeFollow ?? input.value.trim().split('\n').slice(0, -1).join('\n');
                beforeFollow = null;
                status.textContent = '';
                draw();
            });
            const forget = () => { beforeFollow = null; status.textContent = ''; };
            map.on('click', forget);
            input.addEventListener('input', forget);
            follow.addEventListener('click', async () => {
                const original = input.value;
                follow.disabled = true;
                status.textContent = 'Finding streets…';
                try {
                    const response = await fetch(follow.dataset.url, {
                        method: 'POST',
                        headers: { Accept: 'application/json', 'Content-Type': 'application/json', 'X-CSRF-TOKEN': input.form.elements._token.value },
                        body: JSON.stringify({ points: line.getLatLngs().map(({ lat, lng }) => [lat, lng]) }),
                    });
                    const json = await response.json();
                    if (!response.ok) throw new Error(json.message);
                    // Keep anything the administrator changed while waiting.
                    if (input.value !== original) { status.textContent = 'The points changed. Select Follow streets again.'; return; }
                    beforeFollow = original;
                    input.value = json.data.geometry.map((point) => point.join(', ')).join('\n');
                    draw(true);
                    const moved = json.data.furthest_move_m > 30 ? ` A point was moved ${json.data.furthest_move_m} m to reach a street.` : '';
                    status.textContent = `The line now follows streets for ${json.data.distance_m} m.${moved} Check it on the map before saving.`;
                } catch (error) {
                    status.textContent = error.message || 'The street service could not be reached.';
                } finally {
                    follow.disabled = false;
                }
            });
            draw(true);
        },
    };
    mapNodes.forEach((node) => modes[node.dataset.map](createMap(node), node));
}
