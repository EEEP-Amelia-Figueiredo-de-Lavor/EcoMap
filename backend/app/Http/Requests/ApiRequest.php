<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

/** Base dos Form Requests: a autorização é feita por middleware, Gates e Policies. */
abstract class ApiRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }
}
