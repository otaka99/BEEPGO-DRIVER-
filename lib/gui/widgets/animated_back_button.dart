import 'package:beepgo_driver/gui/design/bg_design.dart';
import 'package:flutter/material.dart';

class AnimatedBackButton extends StatelessWidget {
  const AnimatedBackButton({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsetsDirectional.only(start: 12),
      child: Center(child: BgBackButton()),
    );
  }
}
