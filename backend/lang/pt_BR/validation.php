<?php

/*
| Mensagens de validação em português do Brasil, exibidas no app embaixo
| do campo correspondente.
*/

return [
    'accepted' => 'Aceite :attribute para continuar.',
    'accepted_if' => 'Aceite :attribute para continuar.',
    'alpha' => 'O campo :attribute deve conter apenas letras.',
    'alpha_dash' => 'O campo :attribute deve conter apenas letras, números, hífens e sublinhados.',
    'array' => 'O campo :attribute é inválido.',
    'between' => [
        'numeric' => 'O campo :attribute deve estar entre :min e :max.',
        'string' => 'O campo :attribute deve ter entre :min e :max caracteres.',
        'array' => 'O campo :attribute deve ter entre :min e :max itens.',
        'file' => 'O arquivo :attribute deve ter entre :min e :max kilobytes.',
    ],
    'boolean' => 'O campo :attribute deve ser verdadeiro ou falso.',
    'confirmed' => 'As senhas não conferem.',
    'date' => 'O campo :attribute não é uma data válida.',
    'date_format' => 'Use o formato :format em :attribute.',
    'dimensions' => 'A imagem :attribute tem dimensões inválidas.',
    'distinct' => 'O campo :attribute tem um valor repetido.',
    'email' => 'Informe um e-mail válido.',
    'enum' => 'O valor de :attribute é inválido.',
    'exists' => 'O valor de :attribute não foi encontrado.',
    'file' => 'O campo :attribute deve ser um arquivo.',
    'in' => 'O valor de :attribute é inválido.',
    'integer' => 'O campo :attribute deve ser um número inteiro.',
    'max' => [
        'numeric' => 'O campo :attribute não pode ser maior que :max.',
        'string' => 'O campo :attribute não pode ter mais de :max caracteres.',
        'array' => 'O campo :attribute não pode ter mais de :max itens.',
        'file' => 'O arquivo :attribute não pode ter mais de :max kilobytes.',
    ],
    'mimes' => 'O arquivo :attribute deve ser do tipo: :values.',
    'mimetypes' => 'Envie uma imagem JPEG, PNG ou WebP.',
    'min' => [
        'numeric' => 'O campo :attribute deve ser no mínimo :min.',
        'string' => 'O campo :attribute deve ter pelo menos :min caracteres.',
        'array' => 'Escolha pelo menos :min item em :attribute.',
        'file' => 'O arquivo :attribute deve ter pelo menos :min kilobytes.',
    ],
    'numeric' => 'O campo :attribute deve ser um número.',
    'password' => [
        'letters' => 'A senha precisa ter letras.',
        'mixed' => 'A senha precisa ter letras maiúsculas e minúsculas.',
        'numbers' => 'A senha precisa ter números.',
        'symbols' => 'A senha precisa ter símbolos.',
        'uncompromised' => 'Esta senha apareceu em vazamentos de dados. Escolha outra.',
    ],
    'regex' => 'O formato de :attribute é inválido.',
    'required' => 'Preencha :attribute.',
    'required_if' => 'Preencha :attribute.',
    'required_with' => 'Preencha :attribute.',
    'required_without' => 'Preencha :attribute.',
    'required_without_all' => 'Preencha :attribute.',
    'size' => [
        'numeric' => 'O campo :attribute deve ser :size.',
        'string' => 'O campo :attribute deve ter :size caracteres.',
        'array' => 'O campo :attribute deve ter :size itens.',
        'file' => 'O arquivo :attribute deve ter :size kilobytes.',
    ],
    'string' => 'O campo :attribute deve ser um texto.',
    'unique' => 'Este :attribute já está em uso.',
    'uploaded' => 'Não foi possível enviar :attribute.',
    'url' => 'Informe um endereço válido em :attribute (começando com http:// ou https://).',
    'uuid' => 'O campo :attribute é inválido.',

    'custom' => [
        'password' => [
            'min' => 'A senha precisa ter :min caracteres ou mais.',
        ],
    ],

    'attributes' => [
        'password' => 'senha',
        'password_confirmation' => 'confirmação da senha',
        'email' => 'e-mail',
        'name' => 'nome',
        'lat' => 'latitude',
        'lng' => 'longitude',
        'q' => 'busca',
        'settings' => 'configurações',
        'order' => 'ordem',
        'status' => 'situação',
        'granted' => 'consentimento',
    ],
];
