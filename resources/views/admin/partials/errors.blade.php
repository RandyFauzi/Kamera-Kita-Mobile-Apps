@if($errors->any())
<div class="notice failure" role="alert">
    <strong>Periksa isian berikut.</strong>
    <ul>@foreach($errors->all() as $error)<li>{{ $error }}</li>@endforeach</ul>
</div>
@endif
