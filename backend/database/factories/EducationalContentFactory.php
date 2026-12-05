<?php

namespace Database\Factories;

use App\Enums\ContentStatus;
use App\Models\ContentCategory;
use App\Models\EducationalContent;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<EducationalContent> */
class EducationalContentFactory extends Factory
{
    public function definition(): array
    {
        $n = fake()->unique()->numberBetween(1, 999999);

        return [
            'content_category_id' => ContentCategory::factory(),
            'title' => "[EXEMPLO] Conteúdo {$n}",
            'slug' => "exemplo-conteudo-{$n}",
            'summary' => 'Resumo de exemplo.',
            'body' => 'Texto de exemplo sobre descarte correto de pilhas e baterias.',
            'source_reference' => '[EXEMPLO] Fonte fictícia',
            'reading_time_minutes' => 2,
        ];
    }

    public function configure(): static
    {
        return $this->afterMaking(fn (EducationalContent $c) => $c->status ??= ContentStatus::Draft);
    }

    public function published(): static
    {
        return $this->afterMaking(function (EducationalContent $c) {
            $c->status = ContentStatus::Published;
            $c->published_at = now()->subMinute();
        });
    }
}
