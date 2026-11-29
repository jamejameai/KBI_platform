@extends('errors.layout')
@section('code', '500')
@section('title', __('Something went wrong'))
@section('message', __('We ran into an unexpected error. Please try again in a moment.'))
@section('actions')
    <button type="button" onclick="window.location.reload()" class="btn btn-secondary">{{ __('Try again') }}</button>
@endsection
