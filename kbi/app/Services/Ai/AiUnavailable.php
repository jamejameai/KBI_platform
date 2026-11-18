<?php

namespace App\Services\Ai;

/** The AI provider could not answer (not configured, timeout, HTTP error). */
class AiUnavailable extends \RuntimeException {}
