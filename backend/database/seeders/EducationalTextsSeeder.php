<?php

namespace Database\Seeders;

use App\Enums\ContentStatus;
use App\Models\ContentCategory;
use App\Models\EducationalContent;
use App\Models\WasteCategory;
use Illuminate\Database\Seeder;

/**
 * Textos das categorias de resíduos e conteúdos da área "Aprenda".
 * Cria o que não existe e substitui apenas textos ainda marcados como
 * provisórios: o que um administrador editou é preservado.
 */
class EducationalTextsSeeder extends Seeder
{
    private const PROVISIONAL = '[Texto provisório';

    public function run(): void
    {
        $this->seedWasteCategories();
        $this->seedContents();
    }

    public function seedWasteCategories(): void
    {
        foreach (self::categories() as $order => $data) {
            $category = WasteCategory::withTrashed()->firstOrNew(['slug' => $data['slug']]);
            $texts = [
                'description' => $data['description'],
                'disposal_guidance' => $data['guidance'],
                'health_risk_notes' => $data['risks'],
            ];

            if (! $category->exists) {
                $category->fill($texts + [
                    'name' => $data['name'],
                    'slug' => $data['slug'],
                    'color_hex' => $data['color'],
                    'icon_key' => $data['icon'],
                    'hazard_level' => $data['hazard'],
                    'is_active' => true,
                    'sort_order' => $order + 1,
                ])->save();
            } elseif (str_starts_with((string) $category->disposal_guidance, self::PROVISIONAL)) {
                $category->fill($texts)->save();
            }
        }
    }

    private function seedContents(): void
    {
        $categories = [];
        $names = ['descarte-correto' => 'Descarte correto', 'saude-e-meio-ambiente' => 'Saúde e meio ambiente', 'reciclagem' => 'Reciclagem', 'mitos-e-verdades' => 'Mitos e verdades'];
        foreach (array_keys($names) as $i => $slug) {
            $categories[$slug] = ContentCategory::query()->firstOrCreate(['slug' => $slug], ['name' => $names[$slug], 'sort_order' => $i + 1, 'is_active' => true]);
        }

        foreach (self::contents() as $data) {
            if (EducationalContent::withTrashed()->where('slug', $data['slug'])->exists()) {
                continue;
            }

            $content = new EducationalContent([
                'content_category_id' => $categories[$data['category']]->id,
                'title' => $data['title'],
                'slug' => $data['slug'],
                'summary' => $data['summary'],
                'body' => $data['body'],
                'source_reference' => $data['source'],
                'reading_time_minutes' => max(1, (int) ceil(count(preg_split('/\s+/u', $data['body'])) / 200)),
            ]);
            $content->status = ContentStatus::Published;
            $content->published_at = now();
            $content->save();
        }
    }

    /** Nome, slug, cor e ícone conforme docs/design/README.md (seção 2.2). */
    private static function categories(): array
    {
        return [
            [
                'name' => 'Papel', 'slug' => 'papel', 'color' => '#0596FF', 'icon' => 'paper', 'hazard' => 'none',
                'description' => 'Papéis e papelões limpos e secos. Na coleta seletiva, a cor do papel é o azul.',
                'guidance' => <<<'TXT'
O que entra:
• Folhas, cadernos sem espiral, envelopes e apostilas.
• Jornais, revistas, folhetos e livros que não podem ser doados.
• Caixas de papelão e embalagens de papel, desmontadas.
• Caixas de leite e de suco (embalagem longa vida), quando o ponto aceitar.

O que NÃO entra:
• Papel higiênico, guardanapos e toalhas de papel usados.
• Papel engordurado ou sujo de comida, como o fundo de caixa de pizza.
• Papel carbono, papel de fax, papel plastificado e etiquetas adesivas.
• Fotografias.

Como preparar:
• Mantenha o papel seco: molhado, ele mofa e perde valor.
• Desmonte as caixas para ocupar menos espaço.
• Retire fitas adesivas, plásticos e espirais quando for fácil.
• Não é preciso picar.

Antes de descartar:
• Use o outro lado da folha como rascunho.
• Livros e revistas em bom estado podem ser doados a escolas e bibliotecas.
TXT,
                'risks' => <<<'TXT'
No meio ambiente:
• Papel misturado ao lixo comum se suja, não pode mais ser reciclado e vai ocupar espaço no destino final.
• Reciclar papel reduz a necessidade de matéria-prima nova, além de água e energia na fabricação.

Na saúde:
• Pilhas de papel e papelão guardadas por muito tempo, principalmente úmidas, atraem baratas, cupins e roedores.

Na comunidade:
• Papel limpo e separado gera renda para catadores e associações de reciclagem.
TXT,
            ],
            [
                'name' => 'Metal', 'slug' => 'metal', 'color' => '#FFD600', 'icon' => 'metal', 'hazard' => 'low',
                'description' => 'Latas e objetos de alumínio, aço e ferro. Na coleta seletiva, a cor do metal é o amarelo.',
                'guidance' => <<<'TXT'
O que entra:
• Latas de bebida (alumínio) e latas de alimento (aço).
• Tampas, panelas sem cabo, arames e ferragens pequenas.
• Papel-alumínio limpo, quando o ponto aceitar.

O que precisa de cuidado:
• Latas de aerossol: só as completamente vazias, sem furar nem amassar, e apenas onde forem aceitas. Nunca coloque no fogo.
• Latas com resto de tinta, solvente ou veneno são resíduo perigoso e não vão com os recicláveis.
• Pilhas e baterias não são "metal": entregue na categoria Eletrônicos e recarregáveis.

Como preparar:
• Esvazie e enxágue rapidamente, aproveitando a água da louça.
• Amasse as latas de bebida para ocupar menos espaço.
• Empurre a tampa solta para dentro da lata de alimento, para ninguém se cortar.
TXT,
                'risks' => <<<'TXT'
Na saúde:
• Bordas cortantes ferem quem recolhe o lixo e quem separa os materiais. Cortes com metal enferrujado exigem atenção à vacina contra o tétano.
• Latas abertas acumulam água e podem virar criadouro do mosquito da dengue, da zika e da chikungunya.

No meio ambiente:
• O metal jogado fora leva muito tempo para se degradar.
• O metal pode ser reciclado muitas vezes, o que reduz a extração de minério.

Na comunidade:
• Latas de alumínio estão entre os materiais mais procurados pelos catadores.
TXT,
            ],
            [
                'name' => 'Vidro', 'slug' => 'vidro', 'color' => '#6CC823', 'icon' => 'glass', 'hazard' => 'low',
                'description' => 'Garrafas, potes e frascos de vidro. Na coleta seletiva, a cor do vidro é o verde.',
                'guidance' => <<<'TXT'
O que entra:
• Garrafas de bebida.
• Potes de conserva, geleia, molho e café.
• Frascos de perfume e de alimentos, vazios.

O que NÃO entra, mesmo parecendo vidro:
• Espelhos e vidros de janela ou de box.
• Louças, porcelanas, cerâmicas e refratários (tipo pirex).
• Lâmpadas, que têm coleta própria.
• Ampolas e frascos de remédio: veja a categoria Medicamentos vencidos e embalagens.
• Óculos e telas de aparelhos.

Como preparar:
• Esvazie e enxágue.
• Separe a tampa, que costuma ser de metal ou plástico.

Se quebrou:
• Recolha com pá e vassoura, nunca com a mão.
• Coloque em uma caixa ou garrafa PET cortada, ou embrulhe em bastante papel grosso.
• Escreva "CUIDADO: VIDRO QUEBRADO" por fora.

Antes de descartar:
• Potes de vidro servem muito bem para guardar alimentos. Garrafas retornáveis devem voltar à loja.
TXT,
                'risks' => <<<'TXT'
Na saúde:
• Cacos soltos no lixo estão entre as causas de ferimento de coletores e catadores.
• Garrafas e potes abertos acumulam água e favorecem o mosquito da dengue.

No meio ambiente:
• O vidro praticamente não se decompõe: o que vai para o lixo continua lá por muito tempo.
• Ele pode ser reciclado repetidas vezes sem perder qualidade.

Atenção:
• Em terrenos e matas, cacos podem ferir pessoas e animais.
TXT,
            ],
            [
                'name' => 'Plástico e derivados', 'slug' => 'plastico-e-derivados', 'color' => '#FF0000', 'icon' => 'plastic', 'hazard' => 'low',
                'description' => 'Garrafas, potes, sacolas e outras embalagens plásticas. Na coleta seletiva, a cor do plástico é o vermelho.',
                'guidance' => <<<'TXT'
O que entra:
• Garrafas PET e tampas.
• Frascos de produtos de limpeza e de higiene, vazios.
• Potes, bandejas, copos e baldes.
• Sacolas e embalagens plásticas limpas.

Depende do ponto de coleta (pergunte antes):
• Isopor.
• Embalagens metalizadas, como as de salgadinho.
• Canos e peças de plástico duro.

O que NÃO entra:
• Fraldas, absorventes e fitas adesivas.
• Embalagens de agrotóxico: devem ser devolvidas no local indicado pela loja onde foram compradas.
• Embalagens com resto de óleo de motor, tinta ou solvente.

Como preparar:
• Esvazie e enxágue para tirar restos de alimento.
• Deixe escorrer.
• Amasse as garrafas e feche com a tampa.

Antes de descartar:
• Prefira sacola retornável e garrafa reutilizável.
• Nunca queime plástico.
TXT,
                'risks' => <<<'TXT'
No meio ambiente:
• O plástico demora muito para se decompor e vai se partindo em pedaços muito pequenos, os microplásticos, que chegam ao solo e à água.
• Sacolas e embalagens entopem bueiros e agravam alagamentos.
• Animais podem engolir plástico ou ficar presos nele.

Na saúde:
• Queimar plástico solta fumaça tóxica, prejudicial principalmente a crianças, idosos e pessoas com problemas respiratórios.
• Embalagens jogadas ao ar livre acumulam água e favorecem o mosquito da dengue.
TXT,
            ],
            [
                'name' => 'Eletrônicos e recarregáveis', 'slug' => 'eletronicos-e-recarregaveis', 'color' => '#FF8A00', 'icon' => 'electronics', 'hazard' => 'high',
                'description' => 'Aparelhos eletrônicos, pilhas e baterias. Não vão no lixo comum nem com os outros recicláveis.',
                'guidance' => <<<'TXT'
O que entra:
• Celulares, carregadores, fones e cabos.
• Computadores, teclados, mouses, monitores e impressoras.
• Televisores, rádios e pequenos eletrodomésticos.
• Pilhas e baterias.

Antes de entregar um aparelho:
• Faça cópia do que quer guardar.
• Apague seus dados e saia das suas contas. Retire chip e cartão de memória. Depois da entrega, não há como recuperar os dados.
• Entregue o aparelho desligado.
• Retire pilhas e baterias que saem com facilidade e entregue separadamente.

Cuidados com pilhas e baterias:
• Guarde em local seco, longe do calor e de crianças, em um pote que não seja de metal.
• Não desmonte, não fure e não amasse.
• Bateria estufada ou vazando pode pegar fogo: não carregue, não manuseie sem proteção e leve logo a um ponto de coleta.

Onde entregar:
• Em pontos de coleta de eletrônicos.
• Lojas que vendem pilhas e baterias devem ter ponto de recolhimento (Resolução CONAMA 401/2008).

Lâmpadas fluorescentes:
• Têm coleta própria. Embale para não quebrar e não misture com vidro.

Antes de descartar:
• O aparelho funciona ou tem conserto? Consertar e doar é melhor do que descartar.
TXT,
                'risks' => <<<'TXT'
Na saúde:
• Pilhas, baterias e placas eletrônicas podem conter metais pesados, como chumbo, cádmio e mercúrio, que se acumulam no organismo e podem afetar rins, sistema nervoso e o desenvolvimento das crianças.
• O líquido que vaza de pilhas e baterias irrita a pele e os olhos.
• Queimar fios e placas para retirar metal solta fumaça muito tóxica.

No meio ambiente:
• No lixo comum ou em terrenos, essas substâncias podem contaminar o solo e a água.
• Baterias amassadas podem causar incêndios no caminhão ou no local de destino.

Você sabia?
• Aparelhos eletrônicos têm cobre, alumínio e outros materiais que podem ser recuperados.
• A lei proíbe lançar pilhas e baterias a céu aberto, em rios ou terrenos baldios, e queimá-las.
TXT,
            ],
            [
                'name' => 'Matéria orgânica', 'slug' => 'materia-organica', 'color' => '#5B2C00', 'icon' => 'organic', 'hazard' => 'low',
                'description' => 'Restos de alimentos e de plantas, que podem virar adubo. Na coleta seletiva, a cor dos orgânicos é o marrom.',
                'guidance' => <<<'TXT'
Pode ir para a compostagem:
• Cascas e restos de frutas, legumes e verduras.
• Cascas de ovo.
• Borra de café com o filtro, e saquinhos de chá sem grampo.
• Folhas secas, grama cortada e serragem de madeira sem tratamento.

Evite na compostagem doméstica:
• Carnes, ossos e peixes.
• Leite e derivados.
• Óleo e gordura.
• Comida muito temperada ou salgada.
• Fezes de cães e gatos.

Como fazer em casa:
• Use um balde ou caixa com furos para ventilar e escorrer.
• Alterne uma camada de restos de cozinha com uma camada mais grossa de material seco.
• Cubra sempre com material seco, para não atrair mosca.
• Revire de vez em quando e mantenha úmido, sem encharcar.
• Quando ficar escuro, solto e com cheiro de terra, o adubo está pronto.

Óleo de cozinha usado:
• Não jogue na pia nem no ralo. Guarde em garrafa PET fechada e entregue a um ponto que receba.

Antes de descartar:
• Planeje as compras e aproveite os alimentos para desperdiçar menos.
TXT,
                'risks' => <<<'TXT'
Na saúde:
• Restos de comida a céu aberto atraem ratos, baratas e moscas, que transmitem doenças.

No meio ambiente:
• Misturados ao lixo, os orgânicos produzem chorume, um líquido que pode contaminar o solo e a água, e metano, um gás que contribui para o aquecimento global.
• Sujam os recicláveis e impedem seu reaproveitamento.
• O óleo despejado na pia entope encanamentos e polui a água.

O lado bom:
• Com a compostagem, o que iria para o lixo vira adubo para hortas e jardins, inclusive os da escola.
TXT,
            ],
            [
                'name' => 'Madeira', 'slug' => 'madeira', 'color' => '#000000', 'icon' => 'wood', 'hazard' => 'low',
                'description' => 'Madeiras, móveis e caixotes. Na coleta seletiva, a cor da madeira é o preto.',
                'guidance' => <<<'TXT'
O que entra:
• Caixotes, paletes e sobras de madeira limpa.
• Galhos e podas, quando o ponto aceitar.
• Móveis desmontados, quando o ponto aceitar.

O que precisa de cuidado:
• Madeira pintada, envernizada ou tratada (como postes e dormentes) não deve ser queimada nem usada em fogão, churrasqueira ou compostagem.
• Móveis grandes costumam precisar de coleta combinada: consulte a prefeitura.

Como preparar:
• Retire ou entorte pregos e grampos.
• Separe vidros, espelhos e ferragens dos móveis.
• Não abandone móveis em calçadas e terrenos.

Antes de descartar:
• Móveis em bom estado podem ser consertados, vendidos ou doados.
• Paletes e caixotes viram canteiros, estantes e bancos.
TXT,
                'risks' => <<<'TXT'
Na saúde:
• Pregos e farpas causam ferimentos. Perfurações com prego enferrujado exigem atenção à vacina contra o tétano.
• A fumaça de madeira tratada ou pintada carrega substâncias tóxicas.
• Entulho de madeira acumulado abriga escorpiões, aranhas, ratos e cupins.

No meio ambiente:
• Móveis jogados em ruas e terrenos entopem a drenagem e atraem mais lixo.
• Reaproveitar madeira reduz a pressão sobre as árvores.
TXT,
            ],
            [
                'name' => 'Medicamentos vencidos e embalagens', 'slug' => 'medicamentos-vencidos', 'color' => '#C2185B', 'icon' => 'medicine', 'hazard' => 'high',
                'description' => 'Remédios de uso humano vencidos ou que sobraram em casa, e suas embalagens. Não vão no lixo, na pia nem no vaso sanitário.',
                'guidance' => <<<'TXT'
O que entra:
• Comprimidos, cápsulas, pomadas, xaropes e gotas de uso humano, vencidos ou sem uso.
• As embalagens que tiveram contato com o remédio: cartelas, frascos, bisnagas e ampolas.

Como preparar:
• Deixe o remédio na própria cartela, frasco ou bisnaga. Não esvazie o conteúdo.
• Feche bem os frascos para não vazar.
• Caixa de papelão e bula, sem sujeira de remédio, podem ir para o papel.

Onde entregar:
• Em farmácias e drogarias com coletor de medicamentos vencidos.
• Em unidades de saúde que façam esse recebimento.
• Nem toda farmácia é obrigada a ter coletor: pergunte antes de levar.

Agulhas, seringas e lancetas (atenção especial):
• Não coloque no coletor de remédios nem no lixo.
• Guarde em um recipiente rígido, com tampa, e pergunte na unidade de saúde onde entregar.

Não fazem parte desta categoria:
• Remédios de uso veterinário.
• Resíduos de hospitais, clínicas e atendimento domiciliar, que têm regras próprias.
• Cosméticos, perfumes e produtos de limpeza.

Para sobrar menos:
• Compre só a quantidade receitada.
• Revise a farmacinha de casa duas vezes por ano.
• Não use remédio vencido nem passe adiante remédio que sobrou sem orientação de um profissional de saúde.
TXT,
                'risks' => <<<'TXT'
Na saúde:
• Remédio guardado ou jogado no lixo pode ser ingerido por crianças e animais e causar intoxicação.
• Remédio vencido pode não fazer efeito ou fazer mal.
• Antibióticos descartados de forma errada contribuem para o surgimento de bactérias resistentes, mais difíceis de tratar.
• Agulhas soltas no lixo ferem e podem transmitir doenças a quem coleta.

No meio ambiente:
• Na pia ou no vaso, muitas substâncias passam pelo tratamento de esgoto e chegam a rios e açudes.
• No solo, podem contaminar a água e afetar peixes e outros seres vivos.

Em caso de ingestão acidental:
• Ligue para o SAMU (192) ou para o Disque-Intoxicação (0800 722 6001) e leve a embalagem ao serviço de saúde.
TXT,
            ],
            [
                'name' => 'Óleo de cozinha usado', 'slug' => 'oleo-de-cozinha', 'color' => '#00897B', 'icon' => 'oil', 'hazard' => 'medium',
                'description' => 'Óleo e gordura de fritura que sobram na cozinha. Não vão na pia, no ralo, no vaso sanitário nem no solo.',
                'guidance' => <<<'TXT'
O que entra:
• Óleo de fritura usado (soja, girassol, milho, canola e outros).
• A gordura que sobra de frituras, já fria.

Como preparar:
• Espere o óleo esfriar por completo antes de manusear.
• Coe para tirar os restos de comida.
• Guarde em uma garrafa plástica (PET) limpa e seca, bem fechada. Não use vidro.
• Não misture com água, detergente, álcool ou outros líquidos.

Onde entregar:
• Em pontos de coleta de óleo de cozinha, como supermercados, associações de moradores, cooperativas e ecopontos, quando o ponto aceitar.
• Pergunte antes se o local recebe e em que dias.

Não fazem parte desta categoria:
• Óleo de motor e óleo lubrificante: levar a postos e oficinas que recebam, pois têm regras próprias.
• Óleos de cosméticos e de uso medicinal.

Para sobrar menos:
• Prefira assar, grelhar ou usar fritadeira elétrica.
• Reaproveite o óleo poucas vezes e só quando estiver limpo e sem cheiro forte.
• Em pequena quantidade, uma sobra pode ser absorvida com papel toalha e descartada no lixo comum.

Para que serve depois:
• O óleo coletado pode virar sabão e biodiesel.
TXT,
                'risks' => <<<'TXT'
Na saúde:
• Óleo quente causa queimaduras graves. Nunca o guarde nem o transporte quente.
• Óleo derramado no chão deixa o piso escorregadio e causa quedas.
• Óleo no ralo entope as tubulações, causa mau cheiro e atrai baratas e ratos.

No meio ambiente:
• Uma pequena quantidade de óleo pode poluir muita água.
• Em rios e açudes, forma uma camada na superfície que reduz o oxigênio e prejudica peixes e outros seres vivos.
• Nas tubulações de esgoto, aumenta o entupimento e encarece o tratamento.
• No solo, dificulta a absorção de água e pode contaminar o terreno.
TXT,
            ],
        ];
    }

    private static function contents(): array
    {
        return [
            [
                'category' => 'descarte-correto', 'slug' => 'como-separar-o-lixo-em-casa',
                'title' => 'Como separar o lixo em casa',
                'summary' => 'Três recipientes já resolvem: recicláveis, orgânicos e rejeitos, com os perigosos à parte.',
                'source' => 'Resolução CONAMA nº 275/2001; Lei nº 12.305/2010 (Política Nacional de Resíduos Sólidos).',
                'body' => <<<'MD'
Separar o lixo em casa é simples e não exige muitas lixeiras. Comece com **três grupos** e deixe os materiais perigosos à parte.

## 1. Recicláveis
Papel, papelão, plástico, metal e vidro, **limpos e secos**. Podem ficar juntos no mesmo saco, com o vidro bem protegido.

## 2. Orgânicos
Restos de frutas, verduras, cascas de ovo e borra de café. Podem virar adubo.

## 3. Rejeitos
O que não tem como reaproveitar: papel higiênico, fraldas, absorventes, fitas adesivas e restos de varrição.

## À parte: os perigosos
- Pilhas, baterias e eletrônicos
- Lâmpadas fluorescentes
- Remédios vencidos
- Restos de tinta, solvente e veneno

Esses **não vão** em nenhum dos três grupos.

## Dicas para dar certo
- Enxágue as embalagens com a água que sobrou da louça.
- Escolha um lugar fixo em casa para os recicláveis.
- Combine a regra com toda a família.
- Antes de comprar, pense: dá para reduzir ou reutilizar?

## As cores da coleta seletiva
Azul para papel, vermelho para plástico, verde para vidro, amarelo para metal, preto para madeira, laranja para resíduos perigosos, branco para resíduos de saúde, marrom para orgânicos e cinza para o que não é reciclável.

## E se não houver coleta seletiva?
Entregue os materiais em pontos de coleta, a catadores ou a associações. No EcoMap, você vê os locais cadastrados e pode sugerir novos.
MD,
            ],
            [
                'category' => 'saude-e-meio-ambiente', 'slug' => 'lixo-eletronico-o-que-fazer',
                'title' => 'Lixo eletrônico: por que ele não vai no lixo comum',
                'summary' => 'Celulares, computadores e cabos têm materiais valiosos e substâncias perigosas.',
                'source' => 'Decreto nº 10.240/2020 (logística reversa de eletroeletrônicos de uso doméstico).',
                'body' => <<<'MD'
Aparelhos parados na gaveta ou jogados fora formam o chamado **lixo eletrônico**. Dentro deles há cobre, alumínio e outros materiais que podem ser recuperados, mas também substâncias que fazem mal.

## O risco
Descartados no lixo comum, em terrenos ou queimados, esses aparelhos podem liberar metais pesados no solo, na água e no ar.

## O que diz a lei
O Decreto nº 10.240/2020 organiza a **logística reversa** dos eletroeletrônicos de uso doméstico: o produto volta do consumidor para o setor que o fabricou e vendeu, para ter destino adequado. Cabe ao consumidor:

1. Separar os eletrônicos dos outros resíduos.
2. Apagar seus dados antes de entregar.
3. Entregar o aparelho desligado em um ponto de recebimento.

## Antes de entregar o celular ou o computador
- Salve fotos e documentos.
- Saia das contas e redefina o aparelho.
- Retire chip e cartão de memória.

## Consertar também é descartar menos
Um computador com defeito pode voltar a funcionar e servir a uma escola ou família. Quando não há conserto, as peças ainda podem ser aproveitadas na reciclagem.
MD,
            ],
            [
                'category' => 'saude-e-meio-ambiente', 'slug' => 'pilhas-e-baterias-descarte-seguro',
                'title' => 'Pilhas e baterias: como guardar e onde entregar',
                'summary' => 'Pequenas, mas perigosas no lugar errado.',
                'source' => 'Resolução CONAMA nº 401/2008, arts. 19 e 22.',
                'body' => <<<'MD'
Pilhas e baterias usadas podem vazar e liberar substâncias que contaminam o solo e a água.

## O que é proibido
A Resolução CONAMA nº 401/2008 não permite, entre outras coisas:

- jogar pilhas e baterias a céu aberto ou em aterro não licenciado;
- queimá-las;
- lançá-las em rios, terrenos baldios, poços, bueiros ou esgoto.

## Onde entregar
A mesma resolução determina que os estabelecimentos que vendem as pilhas e baterias abrangidas por ela tenham **pontos de recolhimento**. Pergunte na loja.

## Como guardar até lá
- Em pote plástico ou caixa, em lugar seco e longe do sol.
- Fora do alcance de crianças: pilhas pequenas, tipo botão, são um perigo se engolidas. Se acontecer, procure atendimento **imediatamente**.
- Nas baterias soltas, cubra os contatos com fita para evitar curto.

## Sinais de perigo
Bateria estufada, quente ou vazando não deve ser carregada, furada nem amassada.

## Para gerar menos
Prefira pilhas recarregáveis e use carregadores adequados.
MD,
            ],
            [
                'category' => 'descarte-correto', 'slug' => 'medicamentos-vencidos-como-descartar',
                'title' => 'Remédio vencido: não jogue no lixo nem no vaso',
                'summary' => 'Como revisar a farmacinha de casa e entregar o que sobrou.',
                'source' => 'Decreto nº 10.388/2020 (logística reversa de medicamentos domiciliares vencidos ou em desuso).',
                'body' => <<<'MD'
Quase toda casa tem uma caixa de remédios antigos. Guardá-los traz risco de intoxicação, e jogá-los fora do jeito errado pode contaminar a água.

## O que a lei organiza
O Decreto nº 10.388/2020 criou a **logística reversa** dos medicamentos de uso humano vencidos ou em desuso e de suas embalagens. Farmácias que funcionam como ponto de recebimento têm um coletor com a frase *"Descarte aqui os medicamentos domiciliares vencidos ou em desuso"*.

A obrigação mínima de coletores, um para cada dez mil habitantes, vale para municípios com mais de cem mil habitantes. Onde ela não se aplica, pergunte na farmácia ou na unidade de saúde.

## Faça a revisão em casa
1. Junte todos os remédios.
2. Olhe a validade e o aspecto.
3. Separe os vencidos e os que não serão mais usados.
4. Mantenha cada um na própria cartela ou frasco.
5. Leve a um ponto de recebimento.

## Fora dessa regra
Remédios de animais, resíduos de hospitais e clínicas, cosméticos e produtos de limpeza. Agulhas e seringas devem ir em recipiente rígido e fechado: pergunte na unidade de saúde.

## Em caso de ingestão acidental
Ligue para o SAMU (**192**) ou para o Disque-Intoxicação (**0800 722 6001**) e leve a embalagem ao serviço de saúde.
MD,
            ],
            [
                'category' => 'reciclagem', 'slug' => 'compostagem-na-escola-e-em-casa',
                'title' => 'Compostagem: transformando restos em adubo',
                'summary' => 'Um balde, material seco e um pouco de paciência.',
                'source' => 'Ministério do Meio Ambiente. Compostagem doméstica, comunitária e institucional de resíduos orgânicos: manual de orientação. Brasília, 2017.',
                'body' => <<<'MD'
A compostagem é o processo em que microrganismos transformam restos de alimentos e plantas em **adubo**.

## O que você precisa
- Um balde ou caixa com furos.
- Restos de frutas e verduras, cascas de ovo, borra de café.
- Material seco: folhas, serragem sem tratamento ou grama seca.

## Passo a passo
1. Faça uma camada de material seco no fundo.
2. Coloque os restos de cozinha.
3. Cubra com material seco. A proporção recomendada é de duas partes de material seco para uma de restos, em volume.
4. Repita as camadas.
5. Revire de vez em quando.

## Como saber se vai bem
- **Cheiro ruim:** falta ar ou material seco. Revire e acrescente folhas.
- **Muito seco:** borrife um pouco de água.
- **Moscas:** cubra melhor os restos.

O adubo está pronto quando fica escuro, solto e com cheiro de terra. Leva alguns meses.

## Na escola
Uma composteira ligada à horta mostra, na prática, o ciclo dos alimentos.
MD,
            ],
            [
                'category' => 'reciclagem', 'slug' => 'para-onde-vai-o-nosso-lixo',
                'title' => 'Para onde vai o nosso lixo?',
                'summary' => 'Lixão, aterro sanitário, reciclagem e o papel de cada pessoa.',
                'source' => 'Lei nº 12.305/2010; Jornal A Praça, "Sete escolas de Iguatu arrecadam 14,7 toneladas de materiais recicláveis em 2026".',
                'body' => <<<'MD'
Depois que o caminhão passa, o lixo continua existindo.

## Lixão e aterro não são a mesma coisa
- **Lixão:** o lixo é despejado no chão, a céu aberto, sem proteção. Contamina solo e água, atrai animais e prejudica a saúde de quem vive ou trabalha perto.
- **Aterro sanitário:** obra planejada, com impermeabilização e controle do chorume e dos gases.

A Política Nacional de Resíduos Sólidos (Lei nº 12.305/2010) proíbe o lançamento de resíduos a céu aberto e dá prioridade, nesta ordem, a **não gerar, reduzir, reutilizar, reciclar, tratar** e só então dispor o que sobrou.

## Quem trabalha com isso
Catadores e suas associações separam e vendem materiais que, de outra forma, seriam enterrados. Entregar o material limpo ajuda no trabalho e na renda deles.

## Um exemplo em Iguatu
Segundo o Jornal A Praça, em 2026 o projeto **Escola Sustentável**, com sete escolas do município, arrecadou cerca de 14,7 toneladas de recicláveis, comercializados com a Associação de Catadores de Iguatu.

## E você?
- Leve sacola para as compras.
- Separe os recicláveis.
- Não queime lixo.
- Compartilhe o que aprendeu.
MD,
            ],
            [
                'category' => 'mitos-e-verdades', 'slug' => 'mitos-e-verdades-da-reciclagem',
                'title' => 'Mitos e verdades da reciclagem',
                'summary' => 'Precisa lavar com sabão? Todo papel recicla? Separar adianta? Veja o que é mito e o que é verdade.',
                'source' => 'Prefeitura de São Paulo e USP (guias de coleta seletiva); Instituto Nacional de Tecnologia (lista de materiais não recicláveis); DECO PROteste; Lei nº 12.305/2010; Recicla Latas, Abal e Abralatas (índice de 2024).',
                'body' => <<<'MD'
Muita gente deixa de separar o lixo por causa de informações erradas. Confira.

## ❌ Mito: "Precisa lavar as embalagens com água e sabão"
**✅ Verdade:** basta **esvaziar** e tirar os restos de comida. Um enxágue rápido, de preferência com a água que sobrou da louça, já resolve. As recicladoras têm lavagem própria. O que atrapalha é comida e gordura grudadas, porque contaminam o material e atraem insetos.

## ❌ Mito: "Todo papel é reciclável"
**✅ Verdade:** papel **engordurado ou sujo** (como caixa de pizza com gordura e guardanapo usado), **papel higiênico** e **papel térmico** (comprovantes de cartão e de banco) não são reciclados. Vão para o lixo comum.

## ❌ Mito: "Todo vidro vai junto na reciclagem"
**✅ Verdade:** garrafas e potes sim. Mas **espelho**, **vidro temperado** (travessas de forno), **cerâmica**, **porcelana** e **lâmpadas** têm composição diferente e não entram junto com o vidro comum.

## ❌ Mito: "Isopor não é reciclável"
**✅ Verdade:** o isopor (EPS) **é reciclável**. O problema é que ele é feito de cerca de **98% de ar**: ocupa muito espaço e pesa pouco, então poucos lugares compram. Antes de levar, confira se o ponto de coleta aceita.

## ❌ Mito: "Jogar óleo na pia com água quente não faz mal"
**✅ Verdade:** o óleo **não se mistura com a água**. Ele esfria, gruda nos canos, causa entupimentos e, quando chega aos rios, prejudica peixes e plantas. Guarde o óleo frio numa garrafa PET fechada e leve a um ponto de coleta.

## ❌ Mito: "Pilha e celular velho podem ir no lixo comum"
**✅ Verdade:** pilhas, baterias e eletrônicos têm metais pesados. Pela **Política Nacional de Resíduos Sólidos** (Lei nº 12.305/2010), eles têm **logística reversa obrigatória**: quem fabrica e quem vende precisa recebê-los de volta.

## ❌ Mito: "Não adianta separar, o caminhão mistura tudo"
**✅ Verdade:** mesmo onde não há coleta seletiva, o material separado pode ir a um **ponto de coleta**, a um **catador** ou a uma **associação de reciclagem**. Separado e limpo, ele vale mais e chega de verdade à reciclagem. No EcoMap você encontra os locais.

## ❌ Mito: "O Brasil não recicla nada"
**✅ Verdade:** o Brasil é referência mundial em **latas de alumínio**: em 2024, **97,3%** das latinhas de bebida foram recicladas. O desafio está em outros materiais, e é aí que a separação em casa faz diferença.

## ❌ Mito: "Remédio vencido pode ir no vaso sanitário"
**✅ Verdade:** remédios contaminam a água e o tratamento de esgoto não consegue retirá-los. Leve-os, na embalagem, a farmácias com coletor.
MD,
            ],
            [
                'category' => 'descarte-correto', 'slug' => 'oleo-de-cozinha-como-descartar',
                'title' => 'Óleo de cozinha usado: da panela ao ponto de coleta',
                'summary' => 'Nunca na pia nem no ralo. Guarde frio numa garrafa PET e entregue num ponto de coleta: ele vira sabão e biodiesel.',
                'source' => 'Sabesp (estimativa de 25 mil litros de água por litro de óleo, citada em trabalhos acadêmicos e reportagens); National Geographic Brasil (2024).',
                'body' => <<<'MD'
O óleo que sobra da fritura é um dos resíduos que mais poluem quando vai para o lugar errado.

## Por que não jogar na pia
- O óleo **não se dissolve na água**. Ao esfriar, ele **gruda nas paredes dos canos** e junta outras sujeiras, formando entupimentos.
- Na rede de esgoto e nos rios, forma uma camada que **dificulta a passagem de oxigênio** e prejudica peixes e plantas.
- A Sabesp estima que **1 litro de óleo pode contaminar cerca de 25 mil litros de água**. O número exato varia conforme o estudo, mas todos concordam que o estrago é grande.

Jogar no **lixo comum** ou **na terra** também não é indicado: ele vaza e contamina o solo.

## Como descartar, passo a passo
1. **Espere o óleo esfriar** completamente.
2. Com um funil, **despeje numa garrafa PET** limpa e seca.
3. **Feche bem** a tampa. Pode ir juntando até encher.
4. **Leve a um ponto de coleta de óleo.** No EcoMap, filtre por "Óleo de cozinha usado".

Não misture o óleo com água, restos de comida ou outros produtos.

## No que ele se transforma
O óleo recolhido é reaproveitado para fazer **sabão** e **biodiesel**.

## Dica para gastar menos óleo
Prefira assar, cozinhar no vapor ou usar a airfryer. Menos fritura é menos óleo para descartar.
MD,
            ],
            [
                'category' => 'reciclagem', 'slug' => 'plastico-o-numero-no-triangulo',
                'title' => 'Plástico: o que significa o número no triângulo',
                'summary' => 'Os números de 1 a 7 dizem de qual plástico a embalagem é feita. Aprenda a ler e a separar.',
                'source' => 'ABNT NBR 13230 (símbolos de identificação de plásticos recicláveis); Abiplast (cartilha de reciclabilidade).',
                'body' => <<<'MD'
Muitas embalagens de plástico têm um **triângulo de setas com um número dentro**. Ele segue a norma brasileira **ABNT NBR 13230** e indica **o tipo de plástico**. O número **não garante** que a embalagem será reciclada na sua cidade; ele ajuda a separar.

| Número | Sigla | Onde aparece |
|---|---|---|
| **1** | PET | Garrafas de refrigerante, de água e de óleo |
| **2** | PEAD | Frascos de xampu e de produtos de limpeza, bombonas |
| **3** | PVC | Canos de água e toalhas de mesa plásticas |
| **4** | PEBD | Sacos, sacolas e filmes plásticos |
| **5** | PP | Potes de margarina e de iogurte, tampas de garrafa |
| **6** | PS | Copos descartáveis, bandejas e isopor |
| **7** | Outros | Misturas e outros plásticos, como policarbonato e acrílico |

## O que isso muda na prática
- **1, 2, 4 e 5** são os mais aceitos por recicladores e catadores.
- **6 (PS)**, como **copos descartáveis** e isopor, nem sempre é aceito, porque vale pouco. Antes de levar, confira no EcoMap as **condições** do ponto.
- **7** é o mais difícil de reciclar, porque mistura materiais.

## Antes de entregar
- Esvazie e tire os restos de comida.
- **Amasse** as garrafas para ocupar menos espaço.
- Tampas podem ir junto, separadas da garrafa.
- Sacolas plásticas limpas também são recicláveis: junte várias dentro de uma só.
MD,
            ],
            [
                'category' => 'descarte-correto', 'slug' => 'vidro-e-papel-o-que-vai-e-o-que-nao-vai',
                'title' => 'Vidro e papel: o que vai e o que não vai para a reciclagem',
                'summary' => 'Garrafa sim, espelho não. Caderno sim, guardanapo usado não. Um guia rápido.',
                'source' => 'Instituto Nacional de Tecnologia (listas de materiais recicláveis e não recicláveis); USP (guia de descarte de recicláveis); Secretaria de Meio Ambiente de São Paulo (coleta seletiva).',
                'body' => <<<'MD'
## Vidro

**✅ Vai para a reciclagem:**
- Garrafas de bebidas, sucos e molhos
- Potes de conserva, de geleia e de alimentos
- Frascos de perfume e de remédio (vazios)

**❌ Não vai (é outro tipo de vidro ou de material):**
- Espelhos e vidros de janela
- Vidro temperado, como travessas de forno
- Cerâmica, porcelana, pratos e xícaras
- Lâmpadas (veja o guia de lâmpadas)

**Como entregar com segurança:** tire as tampas e os restos. Se quebrar, **embrulhe os cacos** em jornal ou coloque numa caixa ou garrafa e escreva "vidro quebrado". Isso protege quem coleta.

## Papel

**✅ Vai para a reciclagem:**
- Jornais, revistas, folhas de caderno e de impressão
- Caixas de papelão (desmontadas)
- Envelopes, folhetos e embalagens de papel limpas

**❌ Não vai:**
- Papel **engordurado** ou sujo de comida, como a parte de baixo da caixa de pizza
- Guardanapo e papel-toalha usados
- Papel higiênico e lenço de papel
- **Papel térmico:** comprovantes de cartão, de banco e alguns cupons
- Papel plastificado, adesivos e fotografias

**Como entregar:** seco, limpo e sem dobrar demais. Papel molhado perde a fibra e vale menos. Desmonte as caixas para ocupar menos espaço.
MD,
            ],
            [
                'category' => 'saude-e-meio-ambiente', 'slug' => 'lampadas-fluorescentes-mercurio',
                'title' => 'Lâmpadas fluorescentes: cuidado com o mercúrio',
                'summary' => 'Lâmpada fluorescente tem mercúrio e não vai no lixo comum nem na coleta seletiva. Entregue inteira num ponto de coleta.',
                'source' => 'Lei nº 12.305/2010, art. 33 (logística reversa de lâmpadas fluorescentes, de vapor de sódio e mercúrio e de luz mista); Reciclus (entidade gestora da logística reversa de lâmpadas); USP (guia de descarte).',
                'body' => <<<'MD'
As lâmpadas **fluorescentes** (tubulares e compactas, as "econômicas" antigas) têm **mercúrio**, um metal tóxico. Quando a lâmpada quebra, o mercúrio é liberado no ar como vapor, e ele faz mal ao sistema nervoso.

## O que diz a lei
A **Política Nacional de Resíduos Sólidos** (Lei nº 12.305/2010) obriga fabricantes, importadores e lojas a **receber de volta** as lâmpadas fluorescentes. No Brasil, quem organiza essa coleta é a **Reciclus**, que mantém pontos de entrega em lojas e prefeituras. Para achar o mais próximo, use o site da Reciclus e busque pelo CEP.

## Como descartar
1. **Não quebre** a lâmpada.
2. Guarde-a **inteira**, de preferência na caixa em que veio ou embrulhada em jornal.
3. **Não coloque** no lixo comum nem na coleta seletiva de vidro.
4. Leve a um **ponto de coleta de lâmpadas** ou a uma loja que venda lâmpadas e tenha coletor.

## E se quebrar?
- Afaste crianças e animais e **abra as janelas** por alguns minutos.
- **Não use aspirador de pó**, que espalha o pó.
- Recolha os cacos com papelão e luvas, coloque num pote fechado e leve ao ponto de coleta.

## E as outras lâmpadas?
- **Incandescentes** não têm mercúrio e podem ir no lixo comum, bem embrulhadas.
- **LED** tem componentes eletrônicos: prefira entregá-la num ponto de lixo eletrônico.

**Dica:** ao trocar, prefira lâmpadas de LED. Elas gastam menos energia e não têm mercúrio.
MD,
            ],
            [
                'category' => 'reciclagem', 'slug' => 'caixinha-longa-vida-e-latinhas',
                'title' => 'Caixinha de leite e latinha: as duas são recicláveis',
                'summary' => 'A caixinha longa vida tem papel, plástico e alumínio e é reciclada. A latinha é campeã: o Brasil reciclou 97,3% em 2024.',
                'source' => 'Tetra Pak (reciclagem no Brasil); FAPESP (separação de alumínio e plástico das embalagens longa vida); Recicla Latas, Abal e Abralatas (índice de reciclagem de latas de 2024).',
                'body' => <<<'MD'
## Caixinha longa vida (leite, suco, creme de leite)
Ela parece difícil de reciclar porque junta **três materiais**: **papel** (a maior parte), **plástico** e uma camada fina de **alumínio**. Mas existe tecnologia para separar tudo:

1. Na fábrica de papel, as caixinhas são batidas com água e as **fibras de papel** se soltam.
2. O que sobra, **plástico e alumínio**, segue para outras recicladoras e vira telhas, placas e peças.

**Como separar em casa:**
- Esvazie e dê um **enxágue rápido**, para não azedar.
- **Abra as abas e amasse** a caixinha.
- Junte com os outros recicláveis secos. Nem todo reciclador aceita; confira no ponto de coleta.

## Latinha de alumínio
A latinha é a **campeã da reciclagem no Brasil**:
- Em **2024**, o país reciclou **97,3%** das latas de alumínio para bebidas, segundo o balanço da Recicla Latas, da Abal e da Abralatas. É o 16º ano seguido acima de 96%.
- Reciclar alumínio gasta **muito menos energia** do que produzir alumínio novo.
- O alumínio pode ser **reciclado muitas vezes** e voltar como lata nova.

**Como separar:** esvazie e **amasse**. Ferros-velhos e catadores costumam comprar latinhas, então elas ajudam a gerar renda.
MD,
            ],
            [
                'category' => 'saude-e-meio-ambiente', 'slug' => 'quem-e-responsavel-pelo-lixo',
                'title' => 'Quem é responsável pelo lixo? A lei explica',
                'summary' => 'A Política Nacional de Resíduos Sólidos divide a responsabilidade entre você, as empresas e o poder público. E os catadores são peça-chave.',
                'source' => 'Lei nº 12.305/2010 (Política Nacional de Resíduos Sólidos); Decreto nº 10.240/2020; Ipea, citado pela Agência Gov (2024).',
                'body' => <<<'MD'
Em 2010, o Brasil criou a **Política Nacional de Resíduos Sólidos** (Lei nº 12.305/2010). Ela organiza o que cada um precisa fazer com o lixo.

## Responsabilidade compartilhada
O cuidado com um produto **não termina na compra**. Cada um tem sua parte:
- **Você:** separar o lixo e entregar cada material no lugar certo.
- **Fabricantes, importadores e lojas:** receber de volta certos produtos e dar o destino correto.
- **Prefeitura:** organizar a coleta e a limpeza urbana.

## A ordem de prioridade
A lei define uma ordem para lidar com os resíduos:
1. **Não gerar**
2. **Reduzir**
3. **Reutilizar**
4. **Reciclar**
5. **Tratar**
6. Só no fim, levar o que sobrou (os rejeitos) a um **aterro sanitário**

Ou seja: reciclar é ótimo, mas **evitar o lixo** vem antes.

## Logística reversa: o produto volta para quem fez
Para alguns produtos, a volta ao fabricante é **obrigatória**:
- Pilhas e baterias
- Pneus
- Óleos lubrificantes e suas embalagens
- Lâmpadas fluorescentes, de vapor de sódio e mercúrio e de luz mista
- Eletroeletrônicos e seus componentes (regras detalhadas no Decreto nº 10.240/2020)
- Agrotóxicos e suas embalagens

Por isso, lojas que vendem esses produtos costumam ter **coletores**.

## Os catadores
Os catadores de materiais recicláveis são peça-chave. Segundo o **Ipea**, eles respondem por cerca de **90% de tudo o que é reciclado no Brasil**. A lei incentiva a contratação de cooperativas e associações de catadores. Separar o lixo limpo e seco **facilita o trabalho deles e aumenta a renda** de quem vive da reciclagem.
MD,
            ],
            [
                'category' => 'mitos-e-verdades', 'slug' => 'queimar-lixo-nao-resolve',
                'title' => 'Queimar lixo no quintal resolve? Não, e é proibido',
                'summary' => 'Queimar lixo, folhas ou galhos parece prático, mas solta fumaça tóxica, faz mal aos pulmões e é proibido pela lei. Veja o que fazer no lugar.',
                'source' => 'Lei nº 12.305/2010, art. 47, III (proíbe a queima de resíduos a céu aberto); Decreto nº 6.514/2008, art. 62, XI (infração ambiental); Organização Mundial da Saúde (ficha sobre dioxinas e a queima descontrolada de resíduos).',
                'body' => <<<'MD'
Em muitas cidades do interior ainda é comum juntar o lixo ou as folhas do quintal e tocar fogo. Parece que o problema some, mas ele só muda de lugar: vai para o ar que a gente respira.

## ❌ Mito: "Queimando, o lixo desaparece"
**✅ Verdade:** o fogo transforma o lixo em **fumaça, fuligem e cinzas**. A fumaça leva partículas finas que entram fundo nos pulmões, e as cinzas ficam no solo.

## ❌ Mito: "Fumaça de lixo é igual fumaça de lenha"
**✅ Verdade:** o lixo de casa tem **plástico, borracha, tinta e embalagens**. Queimados em fogo baixo, sem controle, eles liberam substâncias tóxicas, como as **dioxinas**. A Organização Mundial da Saúde aponta a queima descontrolada de resíduos como uma das principais fontes dessas substâncias, que se acumulam no corpo e na cadeia alimentar.

## ❌ Mito: "No meu terreno eu posso queimar"
**✅ Verdade:** a **Política Nacional de Resíduos Sólidos** (Lei nº 12.305/2010, art. 47) **proíbe a queima de resíduos a céu aberto**, inclusive em quintal e terreno particular. O Decreto nº 6.514/2008 trata isso como **infração ambiental, sujeita a multa**. A única exceção é em emergência sanitária decretada, com autorização dos órgãos de saúde e de meio ambiente.

## ❌ Mito: "Folha seca e galho podem queimar, são naturais"
**✅ Verdade:** a fumaça de folhas também irrita olhos e pulmões, piora asma e bronquite e, no período seco, pode virar **incêndio**. Folhas e galhos finos são ótimos para a **compostagem** ou podem ficar no chão como cobertura do solo.

## Quem sofre mais com a fumaça
- **Crianças**, porque respiram mais rápido e seus pulmões ainda estão se formando.
- **Idosos e gestantes**.
- Pessoas com **asma, bronquite** ou problemas no coração.

## O que fazer no lugar
1. **Separe** o reciclável (plástico, papel, metal, vidro) e leve a um ponto de coleta ou entregue a um catador. No EcoMap você encontra os locais.
2. **Restos de comida, folhas e galhos finos:** compostagem.
3. **O resto (rejeito):** coloque para a coleta da prefeitura, bem fechado, no dia certo.
4. **Galhos grossos e entulho:** procure o serviço da prefeitura para esse tipo de resíduo.

Se o vizinho queima lixo com frequência, converse com ele. Se não resolver, a denúncia pode ser feita à prefeitura ou ao órgão ambiental.
MD,
            ],
            [
                'category' => 'saude-e-meio-ambiente', 'slug' => 'pneu-velho-e-dengue',
                'title' => 'Pneu velho: criadouro de dengue e lixo com destino certo',
                'summary' => 'Pneu largado no quintal junta água e vira berçário do mosquito da dengue. Os fabricantes são obrigados a recolher e dar destino aos pneus velhos.',
                'source' => 'Resolução CONAMA nº 416/2009 (destinação de pneus inservíveis); Lei nº 12.305/2010, art. 33 (logística reversa de pneus); Ibama (relatórios anuais de pneumáticos); Reciclanip (entidade dos fabricantes de pneus).',
                'body' => <<<'MD'
Pneu parece um lixo "inofensivo": não apodrece, não cheira e fica ali no canto do quintal. Esse é justamente o problema.

## Por que o pneu é perigoso
- **Junta água da chuva** e não seca fácil, porque o formato curvo protege a água do sol.
- Essa água parada é o lugar preferido do mosquito **Aedes aegypti**, que transmite **dengue, zika e chikungunya**. Um único pneu pode virar um criadouro.
- Pneus **não apodrecem**: duram muitos anos no ambiente.
- Se pegar fogo, a borracha queima por muito tempo e solta uma **fumaça preta e tóxica**, difícil de apagar.

## ❌ Mito: "Pneu velho pode ir no lixo comum"
**✅ Verdade:** pneu tem **logística reversa obrigatória** (Lei nº 12.305/2010, art. 33). Pela **Resolução CONAMA nº 416/2009**, fabricantes e importadores são responsáveis por recolher e dar destino adequado aos pneus que não servem mais. A lei também obriga a ter **pontos de coleta** nos municípios com mais de 100 mil habitantes.

## ❌ Mito: "Furar o pneu ou virar de lado resolve a dengue"
**✅ Verdade:** ajuda pouco. O certo é **entregar o pneu**. Enquanto ele precisar ficar em casa, guarde **em local coberto e seco**, sem acumular água.

## Para onde levar
1. **Na loja ou borracharia**, quando trocar os pneus: deixe os velhos lá. Elas costumam encaminhá-los aos pontos de coleta.
2. **Pontos de coleta de pneus** da prefeitura ou da **Reciclanip** (entidade dos fabricantes).
3. Pergunte na prefeitura ou na vigilância em saúde: em muitas cidades, a coleta de pneus faz parte do combate à dengue.

## Em que o pneu se transforma
Pneus recolhidos viram **combustível para fornos de cimento**, **borracha moída** para pisos de quadras e parquinhos, tapetes, solados e até **asfalto-borracha**.

**Dica:** reaproveitar pneu como vaso ou balanço é uma boa ideia só se ele ficar **sem acumular água** (com furos embaixo ou cheio de terra).
MD,
            ],
            [
                'category' => 'saude-e-meio-ambiente', 'slug' => 'seringas-e-agulhas-em-casa',
                'title' => 'Seringas, agulhas e canetas de insulina: como descartar em casa',
                'summary' => 'Agulha no lixo comum fere quem recolhe o lixo. Guarde num recipiente rígido e fechado e leve ao posto de saúde.',
                'source' => 'Secretaria de Meio Ambiente, Infraestrutura e Logística de São Paulo (orientação de descarte de perfurocortantes); Prefeitura de Belo Horizonte, SLU (campanha Proteja os garis); orientações de farmácias e da Anvisa para canetas injetáveis.',
                'body' => <<<'MD'
Quem usa **insulina**, **canetas injetáveis** ou faz algum tratamento em casa acaba juntando agulhas, seringas e lancetas. Esse material é chamado de **perfurocortante**, porque fura e corta.

## Por que não pode ir no lixo comum
O saco de lixo não protege contra agulhas. **Garis, catadores** e quem trabalha na triagem se machucam com elas e correm o risco de pegar doenças transmitidas pelo sangue. O lixo reciclável também **não** é lugar de agulha.

## Passo a passo
1. **Não tire a agulha da seringa** e **não coloque a tampinha de volta** (reencapar é quando mais acontecem os furos nos dedos).
2. Coloque tudo num **recipiente rígido, com tampa**: o coletor próprio (caixa amarela), se você tiver, ou uma **garrafa PET grossa** ou pote plástico duro.
3. Encha só até cerca de **dois terços**. Depois, **feche bem** e passe fita na tampa.
4. Escreva no recipiente: **"Cuidado: material perfurocortante"**.
5. **Leve ao posto de saúde (UBS)** ou à farmácia que recebe esse material. Pergunte na sua UBS como ela faz o recebimento.

## ❌ Mito: "Se eu dobrar a agulha, posso jogar no lixo"
**✅ Verdade:** dobrar ou quebrar a agulha **aumenta** o risco de se furar e não torna o descarte seguro. A agulha deve ir inteira, dentro do recipiente rígido.

## ❌ Mito: "Vaso sanitário resolve"
**✅ Verdade:** agulhas e lancetas no vaso entopem o encanamento e chegam às estações de tratamento, onde ferem trabalhadores.

## E as canetas injetáveis?
Canetas de insulina e de outros remédios também têm **agulha e restos de medicamento**. Descarte a agulha como mostrado acima e leve a caneta à **farmácia ou unidade de saúde** que receba, sem jogar no lixo comum.

**Remédios vencidos** seguem outro caminho: farmácias com coletor de medicamentos. Veja o conteúdo sobre medicamentos aqui no Aprenda.
MD,
            ],
            [
                'category' => 'descarte-correto', 'slug' => 'embalagens-de-agrotoxicos',
                'title' => 'Embalagens de agrotóxico: lavar três vezes e devolver',
                'summary' => 'No campo, embalagem de veneno nunca deve ser queimada, enterrada ou reaproveitada. Faça a tríplice lavagem e devolva onde comprou.',
                'source' => 'Lei nº 14.785/2023, art. 41 (devolução das embalagens vazias pelo usuário e responsabilidade das empresas); Sistema Campo Limpo, inpEV (orientações de tríplice lavagem e prazos de devolução); Lei nº 12.305/2010, art. 33.',
                'body' => <<<'MD'
Em regiões agrícolas como o Centro-Sul do Ceará, o uso de agrotóxicos na roça é comum. A embalagem vazia ainda guarda restos do produto e é um **resíduo perigoso**.

## O que NUNCA fazer
- **Queimar** (solta fumaça tóxica).
- **Enterrar** ou largar no mato (contamina solo, poço e açude).
- **Reaproveitar** para guardar água, comida, ração ou outro produto. Mesmo lavada, a embalagem não fica segura para isso.
- Jogar no **lixo comum** ou no reciclável da cidade.

## Tríplice lavagem: o que é
Vale para embalagens **rígidas** (plástico ou metal) de produtos que são **misturados com água**. Deve ser feita **na hora de preparar a calda**, para a água de lavagem ir junto para o pulverizador:
1. Esvazie bem a embalagem dentro do tanque do pulverizador.
2. Coloque **água limpa** até cerca de **um quarto** da embalagem.
3. Tampe e **agite por uns 30 segundos**.
4. Despeje essa água **no tanque do pulverizador**.
5. Repita **mais duas vezes** (por isso "tríplice").
6. **Fure o fundo** da embalagem para ninguém reaproveitar.

Use luvas e o equipamento de proteção indicado no rótulo.

## Devolver: a lei obriga
Pela **Lei nº 14.785/2023**, quem usa agrotóxico deve **devolver as embalagens vazias e as tampas** no estabelecimento onde comprou (ou no posto indicado na nota fiscal). As empresas que fabricam e vendem são responsáveis pelo destino final.

O **Sistema Campo Limpo**, do inpEV, orienta devolver as embalagens **em até um ano depois da compra**. **Guarde o comprovante** de devolução.

Até a devolução, guarde as embalagens **tampadas, em local coberto**, longe de casa, de crianças, de animais e de fontes de água.

## Por que vale a pena
Embalagens lavadas corretamente são **recicladas** em produtos industriais (como conduítes e novas embalagens para o próprio setor). As que não foram lavadas vão para incineração em local licenciado.
MD,
            ],
            [
                'category' => 'descarte-correto', 'slug' => 'entulho-e-restos-de-obra',
                'title' => 'Entulho e restos de obra: não é lixo de calçada',
                'summary' => 'Tijolo, telha, cimento e restos de reforma não vão para o lixo comum nem para terreno baldio. Entenda as classes de entulho e o destino certo.',
                'source' => 'Resolução CONAMA nº 307/2002, com alterações das Resoluções nº 348/2004, 431/2011 e 448/2012 (gestão dos resíduos da construção civil); CETESB (orientações sobre reutilização e reciclagem de resíduos da construção).',
                'body' => <<<'MD'
Uma pequena reforma já gera muitos sacos de entulho. Largado em terreno baldio ou na beira da estrada, ele **junta água e mosquitos**, abriga **escorpiões e ratos** e entope bueiros e canais.

## As classes do entulho
A **Resolução CONAMA nº 307/2002** divide os resíduos de obra em quatro classes:

- **Classe A:** tijolo, bloco, telha, concreto, argamassa, reboco e pedaços de piso. **Podem virar agregado reciclado**, usado em base de calçadas, estradas e novos blocos.
- **Classe B:** plástico, papel e papelão, metal, vidro, madeira e **gesso**. São **recicláveis** em outras cadeias.
- **Classe C:** materiais que ainda **não têm** reciclagem viável.
- **Classe D:** **perigosos**, como restos de tinta, solventes, óleos e telhas com amianto. Precisam de destino especial.

## ❌ Mito: "Entulho pode ir junto com o lixo de casa"
**✅ Verdade:** a resolução **proíbe** colocar resíduos de obra em aterros de lixo comum, **terrenos baldios**, encostas, rios e áreas protegidas. O caminhão de lixo da prefeitura normalmente não leva entulho.

## ❌ Mito: "Entulho é só pedra, não faz mal"
**✅ Verdade:** misturado, o entulho tem gesso, tinta, madeira com prego e plástico. O gesso, por exemplo, em contato com umidade e matéria orgânica pode formar gás com cheiro de ovo podre e contaminar o solo.

## Como fazer certo
1. **Separe na obra:** classe A num lado, madeira, metal e plástico em outro, tintas e solventes à parte.
2. **Reaproveite:** sobras de tijolo e telha servem para outra obra; restos de cerâmica viram base de canteiro.
3. **Pequenos volumes:** procure o **ecoponto** ou o serviço de recolhimento da prefeitura.
4. **Grandes volumes:** contrate **caçamba de empresa licenciada**, que leva o material a uma área de triagem ou usina de reciclagem.

Telhas e caixas d'água **de amianto** exigem cuidado: não quebre nem lixe, porque a poeira faz mal aos pulmões. Pergunte à prefeitura o destino correto.
MD,
            ],
            [
                'category' => 'descarte-correto', 'slug' => 'tintas-e-latas-de-tinta',
                'title' => 'Sobras de tinta e latas: o jeito certo de descartar',
                'summary' => 'Tinta não vai no ralo nem no bueiro. A lata vazia, com a tinta seca, é reciclável como metal ou plástico.',
                'source' => 'Abrafati (Cartilha de Logística Reversa de embalagens de tintas e programa RetornaTinta); Resolução CONAMA nº 307/2002 (restos de tinta da construção civil como resíduo perigoso).',
                'body' => <<<'MD'
Depois de pintar a casa sempre sobra alguma coisa: tinta no fundo da lata, pincel sujo, rolo, aguarrás. Cada um tem um caminho certo.

## ❌ Mito: "Posso lavar o pincel e jogar a sobra de tinta na pia"
**✅ Verdade:** tinta e solventes **contaminam a água** e prejudicam o tratamento de esgoto. Nunca jogue tinta líquida em **pia, ralo, vaso, bueiro ou no chão**.

## ❌ Mito: "Lata de tinta não é reciclável"
**✅ Verdade:** a lata **vazia**, mesmo com um pouco de **tinta seca** grudada, **é reciclável**. Latas de aço e baldes plásticos podem ir para a **coleta seletiva**, ponto de entrega, cooperativa de catadores ou sucateiro legalizado, segundo a Abrafati.

## Passo a passo
1. **Sobrou tinta boa?** Feche bem a lata e guarde para retoques, ou **doe** para uma escola, igreja ou vizinho.
2. **Sobrou pouco?** Deixe a lata **aberta em local ventilado**, longe de crianças e animais, até a tinta **secar por completo**.
3. **Lata vazia e seca:** leve para a **reciclagem** (metal ou plástico).
4. **Tinta que não dá mais para usar:** procure uma loja participante do programa **RetornaTinta**, da Abrafati, ou pergunte à prefeitura.
5. **Pincel e rolo:** com tinta à base de água, tire o excesso no papel e lave num balde, não direto na pia. Deixe a água descansar: a tinta assenta no fundo, seca e vai para o lixo comum.

## Solventes (aguarrás, thinner)
São **inflamáveis e tóxicos**. Reaproveite: depois de limpar o pincel, deixe o solvente descansar num pote fechado; a sujeira assenta e a parte de cima pode ser usada de novo. O que não servir mais precisa de **destino especial**: pergunte na loja ou na prefeitura.
MD,
            ],
            [
                'category' => 'reciclagem', 'slug' => 'roupas-e-tecidos',
                'title' => 'Roupas velhas e tecidos: doar, reaproveitar ou reciclar',
                'summary' => 'Tecido não vai na coleta seletiva comum. Roupa boa se doa; a rasgada pode virar pano, enchimento ou ir para pontos de reciclagem têxtil.',
                'source' => 'Instituto de Defesa de Consumidores (Idec), reaproveitamento e reciclagem de roupas; Portal da Indústria (CNI), descarte de roupas que não podem ser doadas; Câmara Municipal de São Paulo (ecoponto de tecidos).',
                'body' => <<<'MD'
O Brasil descarta **milhões de toneladas** de tecidos por ano, e a maior parte vai para lixões e aterros. Mas roupa tem muitos caminhos antes do lixo.

## ❌ Mito: "Roupa velha vai no saco de reciclável"
**✅ Verdade:** tecido **não** é reciclado junto com papel, plástico, metal e vidro. Na triagem, ele vira rejeito ou atrapalha as máquinas. Ele tem uma **cadeia própria** de reciclagem.

## O caminho certo, em ordem
1. **Conserte:** botão, bainha e costura simples prolongam muito a vida da roupa.
2. **Doe:** peças **limpas e em bom estado** vão para instituições, igrejas, campanhas do agasalho ou para quem precisa. Lave e seque antes, para não mofar.
3. **Troque ou venda:** bazares e brechós dão nova vida às peças.
4. **Reaproveite em casa:** camiseta velha vira **pano de chão e de limpeza**, sacola, enchimento de almofada ou retalho para artesanato.
5. **Recicle:** peças rasgadas, manchadas ou muito gastas podem ir para **pontos de coleta de tecidos**. Algumas lojas de roupas e grandes redes de varejo têm caixas de coleta. Lá, o tecido é desfiado e vira fio, estopa, manta ou enchimento.

## ❌ Mito: "Doar roupa rasgada ajuda do mesmo jeito"
**✅ Verdade:** roupa rasgada ou suja **dá trabalho** a quem recebe e acaba no lixo. Doe só o que você mesmo usaria. O resto vai para o reaproveitamento ou a reciclagem têxtil.

## Sapatos, bolsas e cintos
Em bom estado: **doação** ou conserto no sapateiro. Estragados: misturam borracha, couro, cola e metal e dificilmente são reciclados; vão para o lixo comum, a não ser que você encontre um ponto de coleta específico.

**Dica para a escola:** um bazar de trocas de roupas é uma ótima atividade de educação ambiental.
MD,
            ],
            [
                'category' => 'mitos-e-verdades', 'slug' => 'bituca-de-cigarro',
                'title' => 'Bituca de cigarro: pequena, mas um dos lixos mais comuns do planeta',
                'summary' => 'O filtro do cigarro é de plástico, não some na natureza e solta substâncias tóxicas na água e no solo. Bituca vai no lixo comum, nunca no chão.',
                'source' => 'Agência FAPESP (bitucas são o lixo mais comum do planeta, com 4,5 trilhões de unidades descartadas por ano); estudo de dez anos sobre degradação de filtros publicado na Environmental Pollution, divulgado pelo Olhar Digital (2026); National Geographic Brasil (2023).',
                'body' => <<<'MD'
Estima-se que **4,5 trilhões** de bitucas sejam jogadas fora por ano no mundo. Elas são o lixo **mais encontrado** em praias, calçadas e bueiros.

## ❌ Mito: "O filtro é de algodão, ele se desfaz"
**✅ Verdade:** o filtro é feito de **acetato de celulose**, um tipo de **plástico**. Ele se quebra em pedacinhos cada vez menores, os **microplásticos**, mas não some. Um estudo de dez anos mostrou que, mesmo em boas condições, quase nada do filtro desaparece de verdade.

## ❌ Mito: "É só uma bituquinha, não faz diferença"
**✅ Verdade:** o filtro existe justamente para **segurar substâncias do cigarro**: nicotina, metais e outros compostos tóxicos. Na chuva, isso escorre para a **água e o solo** e prejudica peixes e outros animais. Bitucas no chão também vão para os **bueiros**, ajudando a entupi-los.

## ❌ Mito: "Bituca é reciclável"
**✅ Verdade:** na coleta seletiva, **não**. Existem pesquisas e programas específicos, mas no dia a dia a bituca é **rejeito**: vai no **lixo comum**.

## ❌ Mito: "Jogar no mato é seguro"
**✅ Verdade:** bituca acesa no mato seco pode causar **incêndio**, principalmente no período sem chuva.

## Como fazer certo
1. **Apague bem** a bituca.
2. Jogue no **lixo comum** ou numa **bituqueira** (cinzeiro de rua).
3. Sem lixeira por perto? Guarde a bituca apagada no próprio maço até achar uma.

O melhor para a saúde e para o ambiente, claro, é **não fumar**. O SUS oferece tratamento gratuito para quem quer parar: procure a unidade de saúde mais próxima.
MD,
            ],
        ];
    }
}
