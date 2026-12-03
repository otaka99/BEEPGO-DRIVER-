
import 'package:flutter/material.dart';

import '../widgets/sign_up_with_email_password_form.dart';

class SignUpScreen extends StatefulWidget {
  static String routeName = "/sign_up";

  final Widget? nextScreen;

  const SignUpScreen(this.nextScreen, {super.key});

  @override
  SignUpScreenState createState() => SignUpScreenState();
}

class SignUpScreenState extends State<SignUpScreen> {
  SignUpScreenState();

  @override
  Widget build(BuildContext context) {
    return SignUpWithEmailPasswordForm(widget.nextScreen);
  }
}