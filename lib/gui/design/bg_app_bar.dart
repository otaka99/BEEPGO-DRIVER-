import 'package:flutter/material.dart';
import 'bg_back_button.dart';
import 'bg_tokens.dart';

/// Standardized white flat AppBar with 1px bottom border and centered navy title.
class BgAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool showBack;
  final Widget? trailing;
  final VoidCallback? onBack;

  const BgAppBar({
    super.key,
    required this.title,
    this.showBack = true,
    this.trailing,
    this.onBack,
  });

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: BgColors.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      automaticallyImplyLeading: false,
      leadingWidth: showBack ? 56 : 0,
      leading: showBack
          ? Padding(
              padding: const EdgeInsetsDirectional.only(start: 12),
              child: Center(child: BgBackButton(onPressed: onBack)),
            )
          : null,
      title: Text(
        title,
        style: BgText.title18Bold,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      actions: trailing != null
          ? [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: Center(child: trailing),
              ),
            ]
          : null,
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(
          height: 1,
          thickness: 1,
          color: BgColors.border,
        ),
      ),
    );
  }
}
