import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../features/auth/presentation/session.dart';
import '../theme/app_text.dart';
import '../theme/eco_icons.dart';
import '../theme/palette.dart';

/// Destinos principais da versão B.
enum BDestination { map, learn, profile, admin }

/// Moldura de navegação da versão B: barra inferior no celular e trilho
/// lateral a partir de 1024 dp. O item "Admin" só aparece para administradores.
class BShell extends ConsumerWidget {
  const BShell({super.key, required this.current, required this.child});

  final BDestination current;
  final Widget child;

  static const wideBreakpoint = 1024.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.eco;
    final user = ref.watch(sessionProvider).user;
    final items = <(BDestination, String, IconData, IconData, String)>[
      (
        BDestination.map,
        'Mapa',
        PhosphorIconsRegular.mapTrifold,
        PhosphorIconsFill.mapTrifold,
        Routes.home,
      ),
      (
        BDestination.learn,
        'Aprenda',
        PhosphorIconsRegular.lightbulb,
        PhosphorIconsFill.lightbulb,
        Routes.learn,
      ),
      (
        BDestination.profile,
        'Perfil',
        PhosphorIconsRegular.user,
        PhosphorIconsFill.user,
        Routes.profile,
      ),
      if (user?.isAdmin ?? false)
        (
          BDestination.admin,
          'Admin',
          PhosphorIconsRegular.clipboardText,
          PhosphorIconsFill.clipboardText,
          Routes.admin,
        ),
    ];
    final index = items.indexWhere((e) => e.$1 == current).clamp(0, 99);
    void go(int i) {
      if (i != index) context.go(items[i].$5);
    }

    final wide = MediaQuery.sizeOf(context).width >= wideBreakpoint;
    if (wide) {
      return Scaffold(
        backgroundColor: p.bg,
        body: Row(
          children: [
            Container(
              width: 96,
              decoration: BoxDecoration(
                color: p.card,
                border: Border(right: BorderSide(color: p.line)),
              ),
              child: SafeArea(
                child: Column(
                  children: [
                    const SizedBox(height: 18),
                    Semantics(
                      label: 'EcoMap',
                      image: true,
                      child: Image.asset(
                        'assets/images/logo.png',
                        width: 44,
                        height: 44,
                        cacheWidth: 132,
                      ),
                    ),
                    const SizedBox(height: 24),
                    for (var i = 0; i < items.length; i++)
                      _RailItem(
                        label: items[i].$2,
                        icon: i == index ? items[i].$4 : items[i].$3,
                        selected: i == index,
                        onTap: () => go(i),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(child: child),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: p.bg,
      body: child,
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: p.card,
          indicatorColor: p.primarySoft,
          surfaceTintColor: p.card,
          height: 68,
          labelTextStyle: WidgetStateProperty.resolveWith(
            (s) => SignText.label.copyWith(
              fontSize: 12,
              color: s.contains(WidgetState.selected) ? p.ink : p.muted,
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith(
            (s) => IconThemeData(
              size: 24,
              color: s.contains(WidgetState.selected) ? p.primary : p.muted,
            ),
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: p.line)),
          ),
          child: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: go,
            destinations: [
              for (final it in items)
                NavigationDestination(
                  icon: Icon(it.$3),
                  selectedIcon: Icon(it.$4),
                  label: it.$2.toUpperCase(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.eco;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 76,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 56,
                height: 32,
                decoration: BoxDecoration(
                  color: selected ? p.primarySoft : null,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  size: 24,
                  color: selected ? p.primary : p.muted,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label.toUpperCase(),
                style: SignText.label.copyWith(
                  fontSize: 12,
                  color: selected ? p.ink : p.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
