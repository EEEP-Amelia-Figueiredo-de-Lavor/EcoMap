<?php

namespace App\Http\Requests\Me;

use App\Http\Requests\ApiRequest;
use App\Models\User;
use App\Rules\ValidCpf;
use App\Support\Cpf;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Validator;

class UpdateProfileRequest extends ApiRequest
{
    public function rules(): array
    {
        return [
            'name' => ['sometimes', 'string', 'min:2', 'max:150'],
            'email' => ['sometimes', 'string', 'email:rfc', 'max:190',
                Rule::unique('users', 'email')->ignore($this->user()->id)],
            'phone' => ['sometimes', 'nullable', 'string', 'max:20', 'regex:/^[0-9()+\-\s]{8,20}$/'],
            'cpf' => ['sometimes', 'nullable', 'string', 'max:14', new ValidCpf],
        ];
    }

    public function after(): array
    {
        return [function (Validator $validator) {
            if ($this->filled('cpf') && ! $validator->errors()->has('cpf')
                && User::withTrashed()->where('cpf_hash', Cpf::hash($this->input('cpf')))->whereKeyNot($this->user()->id)->exists()) {
                $validator->errors()->add('cpf', 'Este CPF já está cadastrado em outra conta.');
            }
        }];
    }

    public function attributes(): array
    {
        return ['name' => 'nome', 'email' => 'e-mail', 'phone' => 'telefone', 'cpf' => 'CPF'];
    }

    protected function prepareForValidation(): void
    {
        if ($this->has('email')) {
            $this->merge(['email' => mb_strtolower(trim((string) $this->input('email')))]);
        }
    }
}
