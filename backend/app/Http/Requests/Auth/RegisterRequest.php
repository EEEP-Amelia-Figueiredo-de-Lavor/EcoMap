<?php

namespace App\Http\Requests\Auth;

use App\Http\Requests\ApiRequest;
use App\Models\User;
use App\Rules\ValidCpf;
use App\Support\Cpf;
use App\Support\PasswordRules;
use Illuminate\Validation\Validator;

class RegisterRequest extends ApiRequest
{
    public function rules(): array
    {
        return [
            'name' => ['required', 'string', 'min:2', 'max:150'],
            'email' => ['required', 'string', 'email:rfc', 'max:190'],
            'cpf' => ['nullable', 'string', 'max:14', new ValidCpf],
            'phone' => ['nullable', 'string', 'max:20', 'regex:/^[0-9()+\-\s]{8,20}$/'],
            'password' => ['required', 'string', 'max:255', 'confirmed', PasswordRules::citizen()],
            'accept_terms' => ['accepted'],
            'accept_privacy' => ['accepted'],
            'communications' => ['sometimes', 'boolean'],
            'device_name' => ['required', 'string', 'max:120'],
        ];
    }

    public function after(): array
    {
        return [function (Validator $validator) {
            if (! $validator->errors()->has('email')
                && User::withTrashed()->where('email', mb_strtolower(trim((string) $this->input('email'))))->exists()) {
                $validator->errors()->add('email', 'Este e-mail já está cadastrado. Entre ou redefina sua senha.');
            }
            if ($this->filled('cpf') && ! $validator->errors()->has('cpf') && User::withTrashed()->where('cpf_hash', Cpf::hash($this->input('cpf')))->exists()) {
                $validator->errors()->add('cpf', 'Este CPF já está cadastrado. Entre ou redefina sua senha.');
            }
        }];
    }

    public function attributes(): array
    {
        return [
            'name' => 'nome', 'email' => 'e-mail', 'cpf' => 'CPF', 'phone' => 'telefone', 'password' => 'senha',
            'accept_terms' => 'Termos de uso', 'accept_privacy' => 'Política de privacidade', 'device_name' => 'nome do aparelho',
        ];
    }

    public function messages(): array
    {
        return [
            'accept_terms.accepted' => 'Para criar a conta, aceite os Termos de uso.',
            'accept_privacy.accepted' => 'Para criar a conta, aceite a Política de privacidade.',
        ];
    }
}
