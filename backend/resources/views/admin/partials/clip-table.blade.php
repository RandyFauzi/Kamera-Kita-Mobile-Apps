@if($clips->isEmpty())
    <p class="empty">{{ $empty }}</p>
@else
<table class="data">
    <thead><tr><th scope="col">Tugas</th><th scope="col">Kontributor</th><th scope="col">Masuk (WITA)</th><th scope="col">QC</th><th scope="col">CSV IMU</th></tr></thead>
    <tbody>
    @foreach($clips as $item)
        <tr>
            <th scope="row">
                <a class="record-link" href="{{ route('admin.clips.show', $item) }}">{{ $item->task_name }}</a>
                <div class="row-meta">{{ $item->narrated ? 'Bernarasi' : 'Asli' }}
                    @if($item->synthetic)<span class="badge pending">Data tes</span>@endif
                </div>
            </th>
            <td><span class="mobile-label">Kontributor</span>{{ $item->owner->name }}</td>
            <td><span class="mobile-label">Masuk (WITA)</span><time datetime="{{ $item->received_at->toAtomString() }}">{{ $item->received_at->setTimezone('Asia/Makassar')->format('d/m/Y H:i') }}</time></td>
            <td><span class="mobile-label">QC</span><span class="badge {{ $item->qc_status }}">{{ App\Models\QcReview::LABELS[$item->qc_status] }}</span></td>
            <td><span class="mobile-label">CSV IMU</span>@include('admin.partials.imu', ['imuStatus' => $item->imu_status])</td>
        </tr>
    @endforeach
    </tbody>
</table>
@endif
