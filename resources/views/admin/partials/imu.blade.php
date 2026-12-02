<span class="badge {{ $imuStatus }}">
    @if($imuStatus === 'valid')
        <svg viewBox="0 0 16 16" width="15" height="15" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><path d="m3 8 3 3 7-7"/></svg>
    @elseif($imuStatus === 'invalid' || $imuStatus === 'empty')
        <svg viewBox="0 0 16 16" width="15" height="15" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><path d="M8 2v7m0 2v2"/><circle cx="8" cy="8" r="7" stroke-width="1"/></svg>
    @else
        <svg viewBox="0 0 16 16" width="15" height="15" fill="none" stroke="currentColor" stroke-width="1.5" aria-hidden="true"><circle cx="8" cy="8" r="6"/><path d="M8 4v4l2 2"/></svg>
    @endif
    {{ App\Services\ImuCsv::LABELS[$imuStatus] }}
</span>
