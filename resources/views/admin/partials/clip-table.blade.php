@php $selectable = $selectable ?? false; @endphp
@if($clips->isEmpty())
    <p class="empty">{{ $empty }}</p>
@else
<table class="data">
    <thead>
        <tr>
            @if($selectable)
            <th scope="col" class="col-check">
                <input type="checkbox" data-select-all="clip_ids[]" aria-label="Pilih semua rekaman">
            </th>
            @endif
            <th scope="col">Tugas &amp; Klip</th>
            <th scope="col">Kontributor</th>
            <th scope="col">Masuk (WITA)</th>
            <th scope="col">QC</th>
            <th scope="col">CSV IMU</th>
            <th scope="col" class="col-action">Aksi</th>
        </tr>
    </thead>
    <tbody>
    @foreach($clips as $item)
        @php $ownerInitial = strtoupper(substr($item->owner->name ?? 'K', 0, 1)); @endphp
        <tr>
            @if($selectable)
            <td class="col-check">
                <input type="checkbox" form="bulk-qc-form" name="clip_ids[]" value="{{ $item->id }}" aria-label="Pilih {{ $item->task_name }}">
            </td>
            @endif
            <th scope="row">
                <a class="record-link" href="{{ route('admin.clips.show', $item) }}">{{ $item->task_name }}</a>
                <div class="row-meta">
                    <span class="mono">{{ substr($item->uuid, 0, 8) }}</span> · {{ $item->narrated ? 'Bernarasi' : 'Asli' }}
                    @if($item->synthetic)<span class="badge pending">Data tes</span>@endif
                </div>
            </th>
            <td>
                <span class="mobile-label">Kontributor</span>
                <div class="owner-cell">
                    <span class="owner-dot" aria-hidden="true">{{ $ownerInitial }}</span>
                    <div>
                        <div class="owner-name">{{ $item->owner->name }}</div>
                        <div class="row-meta">{{ $item->owner->email }}</div>
                    </div>
                </div>
            </td>
            <td>
                <span class="mobile-label">Masuk (WITA)</span>
                <time datetime="{{ $item->received_at->toAtomString() }}">{{ $item->received_at->setTimezone('Asia/Makassar')->format('d/m/Y H:i') }}</time>
            </td>
            <td>
                <span class="mobile-label">QC</span>
                <span class="badge {{ $item->qc_status }}">{{ App\Models\QcReview::LABELS[$item->qc_status] }}</span>
            </td>
            <td>
                <span class="mobile-label">CSV IMU</span>
                @include('admin.partials.imu', ['imuStatus' => $item->imu_status])
            </td>
            <td class="col-action nowrap">
                <a class="button btn-sm nowrap" href="{{ route('admin.clips.show', $item) }}">Tinjau &rarr;</a>
            </td>
        </tr>
    @endforeach
    </tbody>
</table>
@endif
