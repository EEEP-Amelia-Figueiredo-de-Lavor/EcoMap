import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';

import '../../core/theme/eco_icons.dart';

import '../theme/app_dimens.dart';
import '../theme/app_text.dart';
import '../theme/palette.dart';

/// Logo oficial (cabeçalho das telas).
class EcoLogo extends StatelessWidget {
  const EcoLogo({super.key, this.size = 52});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'EcoMap',
    image: true,
    child: Image.asset(
      'assets/images/logo.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
    ),
  );
}

/// Cabeçalho: [leading] opcional (voltar ou logo), título em Lilita One e,
/// opcionalmente, uma ação à direita. Versão A: a logo aparece só no Início
/// e no login; nas demais telas, voltar + título.
class EcoHeader extends StatelessWidget {
  const EcoHeader({
    super.key,
    required this.title,
    this.titleStyle = AppText.screenTitle,
    this.trailing,
    this.leading,
    this.background,
  });

  final String title;
  final TextStyle titleStyle;
  final Widget? trailing;
  final Widget? leading;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: background,
      padding: EdgeInsets.fromLTRB(leading == null ? 20 : 8, 10, 12, 10),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 8)],
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: titleStyle.copyWith(color: context.eco.ink),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

/// Botão "voltar" discreto, usado no lugar da logo em telas internas.
class BackCircle extends StatelessWidget {
  const BackCircle({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Voltar',
      // Sem tela anterior (aberta pela barra de navegação ou por link),
      // volta para o Início em vez de não fazer nada.
      onPressed:
          onPressed ??
          () => context.canPop() ? context.pop() : context.go(Routes.home),
      style: IconButton.styleFrom(
        minimumSize: const Size(AppDimens.minTouch, AppDimens.minTouch),
      ),
      icon: Icon(PhosphorIconsBold.arrowLeft, color: context.eco.ink),
    );
  }
}

/// Botão fechar: círculo neutro com X. O vermelho fica reservado para
/// ações destrutivas.
class CloseCircleButton extends StatelessWidget {
  const CloseCircleButton({super.key, required this.onPressed, this.size});

  final VoidCallback onPressed;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final p = context.eco;
    return IconButton(
      tooltip: 'Fechar',
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: p.card,
        side: BorderSide(color: p.line),
        minimumSize: Size.square(size ?? AppDimens.minTouch),
      ),
      icon: Icon(PhosphorIconsBold.x, color: p.ink, size: 20),
    );
  }
}

/// Moldura arredondada do mapa (raio ~32 dp, borda `primary`).
class MapFrame extends StatelessWidget {
  const MapFrame({super.key, required this.child, this.radius});

  final Widget child;
  final BorderRadius? radius;

  @override
  Widget build(BuildContext context) {
    final r = radius ?? BorderRadius.circular(28);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: r,
        border: Border.all(color: context.eco.line),
      ),
      child: ClipRRect(borderRadius: r, child: child),
    );
  }
}

/// Fundo com a ilustração de folhas (login, cadastro e confirmações), como no
/// design original: folhas verde-claras sobre o fundo.
///
/// O PNG tem as folhas claras sobre preto opaco. A matriz usa o brilho de
/// cada pixel como transparência: o preto some e as folhas ficam com um tom
/// de verde fixo, suave no tema claro e discreto no escuro.
class LeavesBackground extends StatelessWidget {
  const LeavesBackground({super.key, required this.child});

  final Widget child;

  static ColorFilter _tint(Color c, double strength) {
    final k = strength * 255 / 230; // folha mais clara (≈230) → strength
    return ColorFilter.matrix([
      0, 0, 0, 0, (c.r * 255), //
      0, 0, 0, 0, (c.g * 255), //
      0, 0, 0, 0, (c.b * 255), //
      0.299 * k, 0.587 * k, 0.114 * k, 0, 0, //
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.eco;
    final filter = p.isDark
        ? _tint(const Color(0xFF8FD694), 0.14)
        : _tint(const Color(0xFF6FA85A), 0.42);
    return Stack(
      fit: StackFit.expand,
      children: [
        // Tema claro: o verde-limão do design original.
        ColoredBox(color: p.isDark ? p.bg : const Color(0xFFE1FFC9)),
        ColorFiltered(
          colorFilter: filter,
          child: Image.asset(
            'assets/images/fundo-folhas.png',
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            excludeFromSemantics: true,
          ),
        ),
        child,
      ],
    );
  }
}

/// Em janelas largas (> 600 dp), centraliza o conteúdo com até 560 dp.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child, this.maxWidth});

  final Widget child;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth ?? AppDimens.contentMaxWidth,
        ),
        child: child,
      ),
    );
  }
}

/// Estrutura das telas de formulário e lista: cabeçalho + corpo rolável
/// centralizado em telas largas.
class EcoPage extends StatelessWidget {
  const EcoPage({
    super.key,
    required this.title,
    required this.children,
    this.trailing,
    this.showBack = true,
    this.leaves = false,
    this.bottom,
    this.padding = const EdgeInsets.fromLTRB(
      AppDimens.screenPadding,
      8,
      AppDimens.screenPadding,
      32,
    ),
    this.titleStyle = AppText.screenTitle,
    this.onBack,
    this.scrollController,
    this.maxWidth,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;
  final bool showBack;
  final bool leaves;
  final Widget? bottom;
  final EdgeInsets padding;
  final TextStyle titleStyle;
  final VoidCallback? onBack;
  final ScrollController? scrollController;

  /// Largura máxima do conteúdo em telas largas (padrão 560 dp).
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    final body = SafeArea(
      child: Column(
        children: [
          ContentWidth(
            maxWidth: maxWidth,
            child: EcoHeader(
              title: title,
              titleStyle: titleStyle,
              trailing: trailing,
              leading: showBack ? BackCircle(onPressed: onBack) : null,
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: scrollController,
              child: ContentWidth(
                maxWidth: maxWidth,
                child: Padding(
                  padding: padding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                ),
              ),
            ),
          ),
          if (bottom != null) ContentWidth(maxWidth: maxWidth, child: bottom!),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: context.eco.bg,
      body: leaves ? LeavesBackground(child: body) : body,
    );
  }
}

/// Linha de menu: ícone de traço, texto e seta (Perfil, Administração).
class MenuRow extends StatelessWidget {
  const MenuRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.trailing,
    this.subtitle,
    this.showChevron = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final Widget? trailing;
  final String? subtitle;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.eco.ink;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Row(
            children: [
              Icon(icon, color: color ?? context.eco.primary, size: 26),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: AppText.label.copyWith(color: c)),
                    if (subtitle != null)
                      Text(subtitle!, style: context.mutedText),
                  ],
                ),
              ),
              ?trailing,
              if (showChevron)
                Icon(PhosphorIconsRegular.caretRight, color: c, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

/// Avatar com a inicial do nome.
class InitialAvatar extends StatelessWidget {
  const InitialAvatar({super.key, required this.name, this.size = 56});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty
        ? '?'
        : name.trim().characters.first.toUpperCase();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.eco.primary,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: AppText.button.copyWith(
          fontSize: size * 0.45,
          color: context.eco.onPrimary,
        ),
      ),
    );
  }
}

/// Título de seção dentro de uma tela.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.top = 24});

  final String text;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top, bottom: 8),
    child: Semantics(header: true, child: Text(text, style: AppText.listTitle)),
  );
}

/// Divisória fina entre itens.
class ThinDivider extends StatelessWidget {
  const ThinDivider({super.key, this.height = 1});

  final double height;

  @override
  Widget build(BuildContext context) =>
      Divider(height: height, thickness: 1, color: context.eco.line);
}

/// Caixa de aviso com ícone + texto (nunca só cor).
class NoticeBox extends StatelessWidget {
  const NoticeBox({
    super.key,
    required this.icon,
    required this.text,
    this.color,
    this.action,
  });

  final IconData icon;
  final String text;
  final Color? color;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = context.eco;
    final color = this.color ?? p.primary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Color.alphaBlend(color.withValues(alpha: 0.08), p.card),
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: color, width: 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  style: AppText.bodyText.copyWith(color: p.ink),
                ),
              ),
            ],
          ),
          if (action != null) ...[const SizedBox(height: 10), action!],
        ],
      ),
    );
  }
}
