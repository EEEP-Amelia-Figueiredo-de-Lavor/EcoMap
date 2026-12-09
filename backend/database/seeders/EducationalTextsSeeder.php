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
        $names = ['descarte-correto' => 'Descarte correto', 'saude-e-meio-ambiente' => 'Saúde e meio ambiente', 'reciclagem' => 'Reciclagem'];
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
        ];
    }
}
