import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_driver/gui/design/bg_design.dart';

/// Navy gradient header shared by the main tabs, the same look as the customer
/// app's home header: rounded bottom, white logo, light status bar icons.
class DriverNavyHeader extends StatelessWidget {
  final Widget child;
  final double bottomPadding;

  const DriverNavyHeader({
    super.key,
    required this.child,
    this.bottomPadding = 18,
  });

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [BgColors.navy, BgColors.navyDark],
          ),
          borderRadius: BorderRadius.only(
            bottomLeft: Radius.circular(28.r),
            bottomRight: Radius.circular(28.r),
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          16.w,
          MediaQuery.of(context).padding.top + 8.h,
          16.w,
          bottomPadding.h,
        ),
        child: child,
      ),
    );
  }
}

/// Top row of the navy header: white BeepGo logo at the start, then [actions].
class DriverHeaderTopBar extends StatelessWidget {
  final List<Widget> actions;

  const DriverHeaderTopBar({super.key, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Image.asset(
          'assets/images/beepgo_logo.png',
          height: 46.h,
          fit: BoxFit.contain,
          color: Colors.white,
          colorBlendMode: BlendMode.srcIn,
        ),
        const Spacer(),
        for (int i = 0; i < actions.length; i++) ...[
          if (i > 0) SizedBox(width: 8.w),
          actions[i],
        ],
      ],
    );
  }
}

/// White page title and optional subtitle for the navy header.
class DriverHeaderTitle extends StatelessWidget {
  final String title;
  final String? subtitle;

  const DriverHeaderTitle({super.key, required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: TextStyle(
            color: Colors.white,
            fontSize: 22.sp,
            fontWeight: FontWeight.bold,
            fontFamily: BgText.fontFamily,
          ),
        ),
        if (subtitle != null) ...[
          SizedBox(height: 2.h),
          Text(
            subtitle!,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 13.sp,
              fontFamily: BgText.fontFamily,
            ),
          ),
        ],
      ],
    );
  }
}
