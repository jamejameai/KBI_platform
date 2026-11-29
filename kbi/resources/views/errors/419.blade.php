@extends('errors.layout')
@section('code', '419')
@section('title', __('Session expired'))
@section('message', __('Your page session expired. Please refresh and try again.'))
@section('actions')
    <button type="button" onclick="window.location.reload()" class="btn btn-secondary">{{ __('Refresh page') }}</button>
@endsection
