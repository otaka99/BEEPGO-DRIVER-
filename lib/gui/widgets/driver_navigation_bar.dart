import 'package:flutter/material.dart';
import '../languages/l10n/app_localizations.dart';
import '../../utils/app_theme.dart';

class DriverNavigationBar extends StatelessWidget {
  const DriverNavigationBar({
    super.key,
    required this.currentIndex,
    required this.onSelected,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final tabs = [
      (loc.homeNavTab, Icons.home_outlined, Icons.home),
      (loc.weeklySchedule, Icons.calendar_month_outlined, Icons.calendar_month),
      (loc.servicesNavTab, Icons.grid_view_outlined, Icons.grid_view),
      (loc.accountNavTab, Icons.person_outline, Icons.person),
    ];
    return Material(
      color: Colors.white,
      elevation: 8,
      shadowColor: Colors.black26,
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact =
                constraints.maxWidth / tabs.length <
                MediaQuery.textScalerOf(context).scale(96);
            return Row(
              children: List.generate(tabs.length, (index) {
                final selected = index == currentIndex;
                final (label, icon, activeIcon) = tabs[index];
                final color = selected ? AppTheme.primary : AppTheme.normalGrey;
                final shortSchedule =
                    Localizations.localeOf(context).languageCode == 'ar'
                    ? 'الجدول'
                    : Localizations.localeOf(context).languageCode == 'en'
                    ? 'Schedule'
                    : label;
                return Expanded(
                  child: Semantics(
                    button: true,
                    selected: selected,
                    label: label,
                    child: InkWell(
                      onTap: () => onSelected(index),
                      child: ExcludeSemantics(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 64),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 6,
                              horizontal: 2,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? const Color(0xFFEEF1F6)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Icon(
                                    selected ? activeIcon : icon,
                                    color: color,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  index == 1 && compact ? shortSchedule : label,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 11,
                                    fontWeight: selected
                                        ? FontWeight.bold
                                        : FontWeight.w500,
                                    color: color,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            );
          },
        ),
      ),
    );
  }
}
