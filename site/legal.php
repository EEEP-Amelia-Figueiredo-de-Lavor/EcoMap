<?php
// Exibe os textos legais direto da API, a mesma fonte usada pelo aplicativo.

function texto_legal(string $documento): ?array
{
    $contexto = stream_context_create(['http' => ['timeout' => 8]]);
    $json = @file_get_contents('https://api-ecomap.educational-labs.com/api/v1/legal/'.$documento, false, $contexto);

    return $json === false ? null : (json_decode($json, true)['data'] ?? null);
}

// Markdown simples (títulos, listas e negrito). Todo o texto é escapado antes.
function markdown_simples(string $texto): string
{
    $html = '';
    $lista = null;
    $titulo_visto = false;
    foreach (preg_split('/\R/', $texto) as $linha) {
        $linha = htmlspecialchars(trim($linha), ENT_QUOTES, 'UTF-8');
        $linha = preg_replace('/\*\*(.+?)\*\*/', '<strong>$1</strong>', $linha);
        $tipo = str_starts_with($linha, '- ') ? 'ul' : (preg_match('/^\d+\. /', $linha) ? 'ol' : null);
        if ($lista !== null && $lista !== $tipo) {
            $html .= "</$lista>";
            $lista = null;
        }
        if ($tipo !== null) {
            if ($lista === null) {
                $html .= "<$tipo>";
                $lista = $tipo;
            }
            $html .= '<li>'.preg_replace('/^(- |\d+\. )/', '', $linha).'</li>';
        } elseif (str_starts_with($linha, '## ')) {
            $html .= '<h2>'.substr($linha, 3).'</h2>';
        } elseif (str_starts_with($linha, '# ')) {
            // o primeiro título já está no topo da página
            $html .= $titulo_visto ? '<h2>'.substr($linha, 2).'</h2>' : '';
            $titulo_visto = true;
        } elseif ($linha !== '') {
            $html .= str_contains($linha, 'PROVISÓRIO') ? "<p class=\"aviso\">$linha</p>" : "<p>$linha</p>";
        }
    }

    return $html.($lista !== null ? "</$lista>" : '');
}

function pagina_legal(string $documento, string $titulo): void
{
    $dados = texto_legal($documento);
    if ($dados === null) {
        http_response_code(503);
    }
    $titulo = htmlspecialchars($titulo, ENT_QUOTES, 'UTF-8');
    ?>
<!doctype html>
<html lang="pt-BR">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title><?= $titulo ?> — EcoMap</title>
  <link rel="icon" href="img/icone.png">
  <link rel="stylesheet" href="estilo.css">
</head>
<body>
  <header class="topo"><a class="marca" href="./"><img src="img/icone.png" alt="" width="40" height="40"> EcoMap</a></header>
  <main class="documento">
    <h1><?= $titulo ?></h1>
<?php if ($dados === null) { ?>
    <p>Não foi possível carregar o texto agora. Tente novamente em alguns minutos.</p>
<?php } else { ?>
    <p>Versão <?= htmlspecialchars((string) $dados['version'], ENT_QUOTES, 'UTF-8') ?></p>
    <?= markdown_simples((string) $dados['body']) ?>
<?php } ?>
  </main>
  <footer><p><a href="./">Voltar ao início</a> · <a href="mailto:ecomap@educational-labs.com">Contato</a></p></footer>
</body>
</html>
<?php
}
