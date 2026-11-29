@extends('errors.layout')
@section('code', '503')
@section('title', __('Temporarily unavailable'))
@section('message', __('KBI is updating right now. Please check back in a moment.'))
@section('actions')
    <button type="button" onclick="window.location.reload()" class="btn btn-secondary">{{ __('Try again') }}</button>
@endsection
