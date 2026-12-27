<x-layout title="Live map">
    <p id="map-empty" hidden class="card mb-3">No sensors or roads have been added yet.</p>
    <p id="map-demo" hidden class="mb-3 rounded-xl bg-purple-50 px-4 py-2 text-purple-950"><x-demo /> Simulated sensors and roads. They are not real conditions.</p>
    <div class="grid gap-4 lg:grid-cols-[1fr_20rem]">
        <div>
            <div data-map="live" data-center="{{ json_encode(config('agoowatch.map_center')) }}" class="isolate h-[60vh] min-h-96 rounded-2xl shadow-sm lg:h-[70vh]" role="region" aria-label="Map of sensors and roads"></div>
            <ul aria-label="Map key" class="mt-3 flex flex-wrap items-center gap-x-5 gap-y-2 text-sm">
                <li class="flex items-center gap-1.5"><x-icon name="drop" class="text-slate-600" />Pin: sensor</li>
                <li class="flex items-center gap-1.5"><svg aria-hidden="true" width="34" height="8"><path d="M2 4h30" stroke="#15803d" stroke-width="6" stroke-linecap="round"/></svg>No hazard detected</li>
                <li class="flex items-center gap-1.5"><svg aria-hidden="true" width="34" height="8"><path d="M2 4h30" stroke="#b45309" stroke-width="6" stroke-dasharray="7 5"/></svg>Potentially unsafe</li>
                <li class="flex items-center gap-1.5"><svg aria-hidden="true" width="34" height="8"><path d="M2 4h30" stroke="#b91c1c" stroke-width="6" stroke-dasharray="7 5"/></svg>Impassable</li>
                <li class="flex items-center gap-1.5"><svg aria-hidden="true" width="34" height="8"><path d="M2 4h30" stroke="#475569" stroke-width="6" stroke-linecap="round"/></svg>No current status</li>
            </ul>
        </div>
        <section class="card lg:max-h-[70vh] lg:overflow-y-auto" aria-label="Places on the map">
            <p id="map-updated" role="status" class="mb-2 text-sm text-slate-600">Loading map data…</p>
            <div id="map-list"></div>
        </section>
    </div>
</x-layout>
