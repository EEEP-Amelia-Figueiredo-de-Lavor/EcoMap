<?php

namespace App\Http\Requests\Points;

use App\Enums\PointType;
use Illuminate\Validation\Rule;

/** Regras dos dados de um ponto de coleta (sugestão, cadastro, edição e correções). */
final class PointRules
{
    /** @return array<string, mixed> */
    public static function rules(bool $partial = false): array
    {
        $required = $partial ? 'sometimes' : 'required';

        return [
            'name' => [$required, 'string', 'min:3', 'max:150'],
            'description' => ['sometimes', 'nullable', 'string', 'max:2000'],
            'point_type' => [$required, Rule::enum(PointType::class)],
            'phone' => ['sometimes', 'nullable', 'string', 'max:20', 'regex:/^[0-9()+\-\s]{8,20}$/'],
            'email' => ['sometimes', 'nullable', 'email:rfc', 'max:190'],
            'website' => ['sometimes', 'nullable', 'url:http,https', 'max:255'],
            'street' => [$required, 'string', 'max:190'],
            'number' => ['sometimes', 'nullable', 'string', 'max:20'],
            'complement' => ['sometimes', 'nullable', 'string', 'max:120'],
            'neighborhood' => ['sometimes', 'nullable', 'string', 'max:120'],
            'city' => [$required, 'string', 'max:120'],
            'state' => [$required, 'string', 'size:2', 'alpha'],
            'postal_code' => ['sometimes', 'nullable', 'string', 'regex:/^\d{5}-?\d{3}$/'],
            'latitude' => [$required, 'numeric', 'between:-90,90'],
            'longitude' => [$required, 'numeric', 'between:-180,180'],
            'categories' => [$required, 'array', 'min:1', 'max:20'],
            'categories.*.uuid' => ['required', 'uuid'],
            'categories.*.conditions' => ['nullable', 'string', 'max:255'],
            'schedules' => ['sometimes', 'array', 'max:28'],
            'schedules.*.weekday' => ['required', 'integer', 'between:0,6'],
            'schedules.*.opens_at' => ['required', 'date_format:H:i'],
            'schedules.*.closes_at' => ['required', 'date_format:H:i'],
        ];
    }

    /** @return array<string, string> */
    public static function attributes(): array
    {
        return [
            'name' => 'nome do local', 'description' => 'descrição', 'point_type' => 'tipo de local',
            'phone' => 'telefone', 'email' => 'e-mail', 'website' => 'site', 'street' => 'rua',
            'number' => 'número', 'complement' => 'complemento', 'neighborhood' => 'bairro',
            'city' => 'cidade', 'state' => 'UF', 'postal_code' => 'CEP', 'latitude' => 'latitude',
            'longitude' => 'longitude', 'categories' => 'categorias aceitas',
            'categories.*.conditions' => 'condição', 'schedules' => 'horários',
            'schedules.*.opens_at' => 'abertura', 'schedules.*.closes_at' => 'fechamento',
        ];
    }
}
