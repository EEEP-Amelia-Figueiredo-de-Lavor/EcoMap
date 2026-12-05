<?php

namespace App\Http\Requests\Points;

use App\Http\Requests\ApiRequest;
use Illuminate\Validation\Validator;

/**
 * Busca pública de pontos ativos. Exige a área visível (bbox = sul,oeste,norte,leste)
 * ou a posição + raio, para impedir a extração em massa.
 */
class SearchPointsRequest extends ApiRequest
{
    public function rules(): array
    {
        return [
            'category' => ['sometimes', 'nullable', 'string', 'max:140'],
            'bbox' => ['required_without_all:lat,lng', 'nullable', 'string', 'regex:/^-?\d+(\.\d+)?(,-?\d+(\.\d+)?){3}$/'],
            'lat' => ['required_without:bbox', 'nullable', 'numeric', 'between:-90,90', 'required_with:lng'],
            'lng' => ['required_without:bbox', 'nullable', 'numeric', 'between:-180,180', 'required_with:lat'],
            'radius' => ['sometimes', 'nullable', 'integer', 'min:50', 'max:'.config('ecomap.points.max_search_radius_m')],
            'search' => ['sometimes', 'nullable', 'string', 'max:100'],
        ];
    }

    public function after(): array
    {
        return [function (Validator $validator) {
            if ($validator->errors()->isNotEmpty() || ! $this->filled('bbox')) {
                return;
            }
            [$south, $west, $north, $east] = array_map('floatval', explode(',', $this->input('bbox')));
            if ($south < -90 || $north > 90 || $west < -180 || $east > 180 || $south >= $north || $west >= $east) {
                $validator->errors()->add('bbox', 'Área do mapa inválida.');

                return;
            }
            // Área máxima (~1,5° por lado) para não devolver o país inteiro de uma vez.
            if (($north - $south) > 1.5 || ($east - $west) > 1.5) {
                $validator->errors()->add('bbox', 'Aproxime o mapa para ver os pontos.');
            }
        }];
    }

    /** @return array<string, mixed> */
    public function filters(): array
    {
        return [
            'category' => $this->input('category'),
            'bbox' => $this->filled('bbox') ? array_map('floatval', explode(',', $this->input('bbox'))) : null,
            'lat' => $this->filled('lat') ? (float) $this->input('lat') : null,
            'lng' => $this->filled('lng') ? (float) $this->input('lng') : null,
            'radius' => $this->filled('radius') ? (int) $this->input('radius') : null,
            'search' => $this->input('search'),
        ];
    }
}
